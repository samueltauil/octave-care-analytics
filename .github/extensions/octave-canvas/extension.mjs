// Extension: octave-canvas
//
// A Copilot canvas that turns GNU Octave into a live, visual scratchpad:
// the agent (or the user, via sliders) sets parameters, Octave renders a
// themed SVG headlessly, and the panel displays the figure, a matching HTML
// legend, a metrics strip and a reproducible .m snippet.
//
// Wiring only -- Octave execution lives in octave.mjs, the panel in ui.mjs,
// and the scenario/parameter specs in scenarios.mjs.

import { createServer } from "node:http";
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { joinSession, createCanvas } from "@github/copilot-sdk/extension";

import { SCENARIOS, defaultParams, sanitizeParams } from "./scenarios.mjs";
import { findOctave, findRepoRoot, OctaveWorker, runOctave } from "./octave.mjs";
import { renderHtml } from "./ui.mjs";

/** instanceId -> { server, url, workdir, worker, scenario, params, theme, result, revision } */
const instances = new Map();

// ---------------------------------------------------------------- execution

async function execute(inst, { scenario, params, theme, formats } = {}) {
    if (scenario && SCENARIOS[scenario]) {
        if (scenario !== inst.scenario) inst.params = defaultParams(scenario);
        inst.scenario = scenario;
    }
    if (params) inst.params = sanitizeParams(inst.scenario, { ...inst.params, ...params });
    if (theme === "dark" || theme === "light") inst.theme = theme;

    // Serialize runs per instance: a slider drag can outpace Octave, and a
    // warm worker handles one request at a time.
    inst.running = true;
    const job = inst.queue.then(() =>
        inst.worker.run({
            scenario: inst.scenario,
            params: inst.params,
            outdir: inst.workdir,
            theme: inst.theme,
            formats: formats ?? "svg",
        }),
    );
    inst.queue = job.catch(() => {});
    const res = await job;
    inst.running = false;

    if (res.ok) {
        // Inline the SVG so the panel renders one payload with no second fetch
        // and no file:// access from the webview.
        const svgPath = (res.payload.figures || []).find((f) => f.endsWith(".svg"));
        try {
            res.svg = svgPath ? readFileSync(svgPath, "utf8").replace(/<\?xml[^>]*\?>/, "") : "";
        } catch {
            res.svg = "";
        }
    } else if (res.kind === "missing-octave") {
        res.hint = "Run scripts/setup.ps1 (Windows) or scripts/setup.sh (macOS/Linux).";
    }

    inst.result = res;
    inst.revision++;
    return res;
}

// ------------------------------------------------------------- http server

function readBody(req) {
    return new Promise((resolve) => {
        let data = "";
        req.on("data", (c) => (data += c));
        req.on("end", () => {
            try {
                resolve(JSON.parse(data || "{}"));
            } catch {
                resolve({});
            }
        });
    });
}

async function startServer(instanceId) {
    const inst = instances.get(instanceId);

    const server = createServer(async (req, res) => {
        const url = new URL(req.url, "http://127.0.0.1");
        const json = (obj, code = 200) => {
            res.writeHead(code, { "content-type": "application/json; charset=utf-8" });
            res.end(JSON.stringify(obj));
        };

        if (url.pathname === "/api/state") {
            json({
                scenario: inst.scenario,
                params: inst.params,
                theme: inst.theme,
                revision: inst.revision,
                running: !!inst.running,
                result: inst.result,
            });
            return;
        }

        if (url.pathname === "/api/run" && req.method === "POST") {
            const body = await readBody(req);
            json(await execute(inst, body));
            return;
        }

        res.writeHead(200, { "content-type": "text/html; charset=utf-8" });
        res.end(renderHtml());
    });

    await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
    const { port } = server.address();
    return { server, url: `http://127.0.0.1:${port}/` };
}

// ------------------------------------------------------------------ canvas

function ensureInstance(instanceId, input = {}) {
    let inst = instances.get(instanceId);
    if (inst) return inst;

    const scenario = SCENARIOS[input.scenario] ? input.scenario : "capacity";
    inst = {
        scenario,
        params: sanitizeParams(scenario, input.params),
        theme: input.theme === "light" ? "light" : "dark",
        workdir: mkdtempSync(path.join(tmpdir(), "octave-canvas-")),
        worker: new OctaveWorker(),
        queue: Promise.resolve(),
        result: null,
        revision: 0,
        server: null,
        url: null,
    };
    instances.set(instanceId, inst);
    return inst;
}

function requireInstance(ctx) {
    const inst = instances.get(ctx.instanceId);
    if (!inst) throw new Error(`Canvas instance '${ctx.instanceId}' is not open. Call open_canvas first.`);
    return inst;
}

/** Compact result the agent can actually reason about (no giant SVG blob). */
function modelView(inst) {
    const p = inst.result?.payload ?? {};
    return {
        scenario: inst.scenario,
        theme: inst.theme,
        params: inst.params,
        ok: inst.result?.ok ?? null,
        error: inst.result?.error,
        title: p.title,
        metrics: Object.fromEntries((p.metrics || []).map((m) => [m.label, `${m.text}${m.unit}`])),
        raw: p.raw,
        snippet: p.snippet,
        figures: p.figures,
        durationMs: inst.result?.durationMs,
    };
}

const canvas = createCanvas({
    id: "octave-canvas",
    displayName: "Octave Canvas",
    description:
        "Live GNU Octave figures in the side panel. Runs MATLAB-compatible .m code headlessly, " +
        "renders a themed SVG plus a metrics strip, and exposes parameters as sliders the user " +
        "can drag while the agent watches the numbers.",
    inputSchema: {
        type: "object",
        properties: {
            scenario: { type: "string", enum: Object.keys(SCENARIOS), description: "Which scenario to open." },
            params: { type: "object", description: "Initial parameter values." },
            theme: { type: "string", enum: ["dark", "light"] },
        },
    },
    actions: [
        {
            name: "run",
            description:
                "Run a scenario in Octave and display the result. Optionally switch scenario, set parameters " +
                "or change theme first. Returns the metrics -- not the figure bytes.",
            inputSchema: {
                type: "object",
                properties: {
                    scenario: { type: "string", enum: Object.keys(SCENARIOS) },
                    params: { type: "object" },
                    theme: { type: "string", enum: ["dark", "light"] },
                },
            },
            handler: async (ctx) => {
                const inst = requireInstance(ctx);
                await execute(inst, ctx.input ?? {});
                return modelView(inst);
            },
        },
        {
            name: "set_params",
            description:
                "Update one or more parameters (e.g. { alos: 4.3 } or { threshold: 5, persist: 3 }) and re-render. " +
                "Values are clamped to the slider ranges.",
            inputSchema: {
                type: "object",
                properties: { params: { type: "object" } },
                required: ["params"],
            },
            handler: async (ctx) => {
                const inst = requireInstance(ctx);
                await execute(inst, { params: ctx.input?.params ?? {} });
                return modelView(inst);
            },
        },
        {
            name: "get_model",
            description:
                "Read the canvas state without re-running: current scenario, parameters (including any the " +
                "user changed with the sliders) and the latest metrics.",
            handler: async (ctx) => modelView(requireInstance(ctx)),
        },
        {
            name: "render_figure",
            description:
                "Return the file paths of the currently rendered figure (SVG and PNG), rendering first if needed.",
            handler: async (ctx) => {
                const inst = requireInstance(ctx);
                if (!inst.result?.ok) await execute(inst, {});
                return { figures: inst.result?.payload?.figures ?? [], ok: !!inst.result?.ok };
            },
        },
        {
            name: "export",
            description:
                "Save the current figure (SVG + PNG) and a reproducible .m snippet into a directory, " +
                "for pasting into a report or committing to the repo.",
            inputSchema: {
                type: "object",
                properties: {
                    dir: { type: "string", description: "Target directory. Defaults to <repo>/assets." },
                    name: { type: "string", description: "Base filename. Defaults to the scenario name." },
                },
            },
            handler: async (ctx) => {
                const inst = requireInstance(ctx);
                // Exports want the raster fallback too, so re-render with both.
                await execute(inst, { formats: "svg,png" });
                if (!inst.result?.ok) return { ok: false, error: inst.result?.error };

                const dir = ctx.input?.dir || path.join(findRepoRoot() ?? process.cwd(), "assets");
                const base = ctx.input?.name || `${inst.scenario}_${inst.theme}`;
                mkdirSync(dir, { recursive: true });

                const written = [];
                for (const src of inst.result.payload.figures ?? []) {
                    const dest = path.join(dir, base + path.extname(src));
                    copyFileSync(src, dest);
                    written.push(dest);
                }
                const snippet = path.join(dir, `${base}.m`);
                writeFileSync(
                    snippet,
                    `% Generated by the Octave Canvas on ${new Date().toISOString()}\n` +
                        `% Parameters: ${JSON.stringify(inst.params)}\n\n` +
                        `addpath ('src');\n${inst.result.payload.snippet}\n`,
                );
                written.push(snippet);
                return { ok: true, files: written };
            },
        },
    ],

    open: async (ctx) => {
        const inst = ensureInstance(ctx.instanceId, ctx.input ?? {});
        if (!inst.server) {
            const { server, url } = await startServer(ctx.instanceId);
            inst.server = server;
            inst.url = url;
        }
        // Kick off the first render so the panel isn't empty on arrival.
        if (!inst.result) execute(inst, {}).catch(() => {});
        return { title: `Octave - ${SCENARIOS[inst.scenario].label}`, url: inst.url };
    },

    onClose: async (ctx) => {
        const inst = instances.get(ctx.instanceId);
        if (!inst) return;
        instances.delete(ctx.instanceId);
        inst.worker.stop();
        if (inst.server) await new Promise((r) => inst.server.close(() => r()));
        try {
            rmSync(inst.workdir, { recursive: true, force: true });
        } catch {
            /* best effort */
        }
    },
});

await joinSession({
    canvases: [canvas],
    tools: [
        {
            name: "octave_doctor",
            description:
                "Check whether the Octave canvas can run here: reports the detected Octave binary and scenario repo root.",
            inputSchema: { type: "object", properties: {} },
            handler: async () => {
                const bin = findOctave();
                const root = findRepoRoot();
                return {
                    octave: bin ?? "not found",
                    repoRoot: root ?? "not found",
                    ready: !!bin && !!root,
                    hint: bin
                        ? undefined
                        : "Install Octave: winget install GNU.Octave | brew install octave | apt install octave",
                };
            },
        },
    ],
});
