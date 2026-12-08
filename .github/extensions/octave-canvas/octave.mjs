// Locating and running GNU Octave headlessly.
//
// Design notes:
//  * The request is passed through environment variables, never interpolated
//    into an Octave command string, so user-supplied values can't inject code.
//  * Octave is run with `--no-gui --norc --quiet` and a hard timeout.
//  * stdout is framed by oc_main.m (<<<OC_JSON>>>...<<<END>>>) so we can pick
//    the payload out of gnuplot/toolkit warnings.

import { spawn } from "node:child_process";
import {
    existsSync,
    mkdirSync,
    mkdtempSync,
    readFileSync,
    readdirSync,
    renameSync,
    rmSync,
    writeFileSync,
} from "node:fs";
import { homedir, tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));

const RUN_TIMEOUT_MS = 60_000;
// Cold graphics initialization on Windows can take over a minute.
const START_TIMEOUT_MS = 120_000;
const MAX_OUTPUT_BYTES = 512 * 1024;

// Octave toolkit chatter we never want to show the user.
const NOISE = [
    /graphics toolkit is discouraged/i,
    /not actively maintained/i,
    /number\s*$/i,
    /of limitations that are unlikely to be fixed/i,
    /qt toolkit is recommended instead/i,
    /one-directional pipe/i,
    /changes made interactively/i,
    /plot window is closed with a mouse click/i,
    /Octave will not be notified/i,
    /internal list of open figure windows/i,
    /will not be reflected in the graphics properties/i,
    /^The FLTK graphics toolkit/i,
    /^The gnuplot graphics toolkit/i,
    /^example, if the plot window/i,
    /^uses a one-directional/i,
    /^Communication with gnuplot/i,
    /^be notified/i,
    /^limitations/i,
    /FC_WEIGHT didn't match/i,
];

export function cleanOutput(text) {
    return text
        .split(/\r?\n/)
        .filter((line) => line.trim() !== "" && !NOISE.some((re) => re.test(line.trim())))
        .join("\n")
        .trim();
}

/** Find the scenario repository root (the directory containing src/oc_main.m). */
export function findRepoRoot() {
    const candidates = [];

    if (process.env.OCTAVE_REPO_ROOT) candidates.push(process.env.OCTAVE_REPO_ROOT);

    // Walk up from the extension directory: works when installed at
    // <repo>/.github/extensions/octave-canvas/.
    let dir = HERE;
    for (let i = 0; i < 6; i++) {
        candidates.push(dir);
        dir = path.dirname(dir);
    }

    // Walk up from the working directory too, for session/user-scope installs.
    dir = process.cwd();
    for (let i = 0; i < 6; i++) {
        candidates.push(dir);
        dir = path.dirname(dir);
    }

    candidates.push(path.join(homedir(), "Development", "octave-care-analytics"));
    candidates.push(path.join(homedir(), "octave-care-analytics"));

    for (const c of candidates) {
        try {
            if (c && existsSync(path.join(c, "src", "oc_main.m"))) return c;
        } catch {
            /* ignore unreadable candidates */
        }
    }
    return null;
}

/** Find an octave-cli binary. Returns null when Octave isn't installed. */
export function findOctave() {
    if (process.env.OCTAVE_BIN && existsSync(process.env.OCTAVE_BIN)) {
        return process.env.OCTAVE_BIN;
    }

    const roots = [
        process.env.LOCALAPPDATA && path.join(process.env.LOCALAPPDATA, "Programs", "GNU Octave"),
        "C:\\Program Files\\GNU Octave",
        "C:\\Program Files (x86)\\GNU Octave",
    ].filter(Boolean);

    for (const root of roots) {
        try {
            for (const entry of readdirSync(root)) {
                const exe = path.join(root, entry, "mingw64", "bin", "octave-cli.exe");
                if (existsSync(exe)) return exe;
            }
        } catch {
            /* directory doesn't exist on this machine */
        }
    }

    // POSIX: rely on PATH resolution by the shell-less spawn.
    for (const name of ["octave-cli", "octave"]) {
        for (const dir of (process.env.PATH || "").split(path.delimiter)) {
            if (!dir) continue;
            for (const ext of process.platform === "win32" ? [".exe", ""] : [""]) {
                const p = path.join(dir, name + ext);
                if (existsSync(p)) return p;
            }
        }
    }
    return null;
}

/**
 * A long-lived Octave process driven over stdin/stdout by src/oc_serve.m.
 *
 * Keeping the interpreter warm is what makes slider dragging feel live: a
 * cold `octave-cli` run costs ~0.8 s of start-up plus a first-figure gnuplot
 * warm-up, while a warm request costs ~1 s end to end.
 */
/**
 * A long-lived Octave process driven through a file mailbox (src/oc_serve.m).
 *
 * Keeping the interpreter warm is what makes slider dragging feel live: a
 * cold `octave-cli` run costs ~0.8 s of start-up plus a first-figure gnuplot
 * warm-up, while a warm request costs ~1 s end to end.
 *
 * The mailbox is deliberately file-based. Octave's fgetl(stdin) does not see
 * data written to an anonymous pipe by a Node child process on Windows, so a
 * stdin protocol works from a shell but hangs under the extension host.
 */
export class OctaveWorker {
    constructor(mailbox) {
        this.mailbox = mailbox ?? mkdtempSync(path.join(tmpdir(), "octave-mailbox-"));
        this.reqdir = path.join(this.mailbox, "req");
        this.resdir = path.join(this.mailbox, "res");
        this.child = null;
        this.ready = null;
        this.nextId = 1;
        this.stderr = "";
    }

    /** Start (or reuse) the worker. Resolves to null on success, or an error object. */
    async start() {
        if (this.child && this.ready) return this.ready;

        const root = findRepoRoot();
        if (!root) {
            return {
                ok: false,
                kind: "missing-repo",
                error: "Could not locate the scenario repository (no src/oc_serve.m found). Set OCTAVE_REPO_ROOT to the repo path.",
            };
        }
        const bin = findOctave();
        if (!bin) {
            return {
                ok: false,
                kind: "missing-octave",
                error: "GNU Octave was not found. Install it (winget install GNU.Octave, brew install octave, or apt install octave) or set OCTAVE_BIN.",
            };
        }

        mkdirSync(this.reqdir, { recursive: true });
        mkdirSync(this.resdir, { recursive: true });
        const readyFile = path.join(this.mailbox, "ready");
        rmSync(readyFile, { force: true });

        const child = spawn(bin, ["--no-gui", "--norc", "--quiet", path.join(root, "src", "oc_serve.m")], {
            // Avoid GUI terminal startup delaying gnuplot's capability queries.
            // print selects SVG/PNG explicitly, so this only affects startup.
            env: { ...process.env, GNUTERM: "dumb", OC_MAILBOX: this.mailbox },
            stdio: ["ignore", "pipe", "pipe"],
            windowsHide: true,
        });
        this.child = child;
        this.stderr = "";

        child.stderr.setEncoding("utf8");
        child.stderr.on("data", (c) => {
            if (this.child !== child) return;
            this.stderr = (this.stderr + c).slice(-MAX_OUTPUT_BYTES);
        });
        child.stdout.resume();
        child.on("error", () => {
            if (this.child !== child) return;
            this.child = null;
            this.ready = null;
        });
        child.on("close", () => {
            if (this.child !== child) return;
            this.child = null;
            this.ready = null;
        });

        this.ready = waitForFile(readyFile, START_TIMEOUT_MS).then((found) => {
            if (found) return null;

            const failure = {
                ok: false,
                kind: "timeout",
                error: "Octave worker did not become ready in time.",
                console: cleanOutput(this.stderr),
            };
            // Discard the failed startup promise so the next run can retry.
            if (this.child === child) this.stop();
            return failure;
        });
        return this.ready;
    }

    /** Send one render request. Never throws; failures come back as ok:false. */
    async run({ scenario, params, outdir, theme, formats = "svg" }) {
        const failed = await this.start();
        if (failed) return failed;

        const id = `r${this.nextId++}`;
        const started = Date.now();
        const reqPath = path.join(this.reqdir, `${id}.json`);
        const resPath = path.join(this.resdir, `${id}.json`);

        // Write to a temp name and rename, so the worker never reads a
        // half-written request.
        const tmp = reqPath + ".part";
        writeFileSync(
            tmp,
            JSON.stringify({
                id,
                scenario: String(scenario ?? "capacity"),
                params: params ?? {},
                outdir,
                theme: theme === "light" ? "light" : "dark",
                formats,
            }),
        );
        renameSync(tmp, reqPath);

        const found = await waitForFile(resPath, RUN_TIMEOUT_MS);
        if (!found) {
            // A wedged interpreter can't be recovered in place; drop it so the
            // next request starts a fresh one.
            this.stop();
            return {
                ok: false,
                kind: "timeout",
                error: `Octave did not finish within ${RUN_TIMEOUT_MS / 1000}s.`,
            };
        }

        let payload;
        try {
            payload = JSON.parse(readFileSync(resPath, "utf8"));
        } catch (err) {
            return { ok: false, kind: "bad-json", error: err.message };
        } finally {
            rmSync(resPath, { force: true });
        }

        const console_ = cleanOutput(this.stderr);
        this.stderr = "";

        return {
            ok: payload.ok !== false,
            error: payload.ok === false ? payload.error : undefined,
            payload,
            console: console_,
            durationMs: Date.now() - started,
        };
    }

    stop() {
        const child = this.child;
        this.child = null;
        this.ready = null;
        try {
            child?.kill();
        } catch {
            /* already gone */
        }
        try {
            rmSync(this.mailbox, { recursive: true, force: true });
        } catch {
            /* best effort */
        }
    }
}

/** Poll for a file to appear. Resolves true when it does, false on timeout. */
function waitForFile(file, timeoutMs, intervalMs = 40) {
    return new Promise((resolve) => {
        const deadline = Date.now() + timeoutMs;
        const tick = () => {
            if (existsSync(file)) return resolve(true);
            if (Date.now() > deadline) return resolve(false);
            setTimeout(tick, intervalMs);
        };
        tick();
    });
}

/**
 * One-shot run through src/oc_main.m -- used where a warm worker isn't worth
 * it (CI, exports) and as the reference path the README documents.
 * Resolves with { ok, payload, console, durationMs } and never throws for
 * expected failure modes.
 */
export function runOctave({ scenario, params, outdir, theme, formats = "svg,png" }) {
    return new Promise((resolve) => {
        const root = findRepoRoot();
        if (!root) {
            resolve({
                ok: false,
                error: "Could not locate the scenario repository (no src/oc_main.m found). Set OCTAVE_REPO_ROOT to the repo path.",
                kind: "missing-repo",
            });
            return;
        }

        const bin = findOctave();
        if (!bin) {
            resolve({
                ok: false,
                kind: "missing-octave",
                error: "GNU Octave was not found. Install it (winget install GNU.Octave, brew install octave, or apt install octave) or set OCTAVE_BIN.",
            });
            return;
        }

        const script = path.join(root, "src", "oc_main.m");
        const started = Date.now();

        const child = spawn(bin, ["--no-gui", "--norc", "--quiet", script], {
            env: {
                ...process.env,
                GNUTERM: "dumb",
                OC_SCENARIO: String(scenario ?? "capacity"),
                OC_PARAMS: JSON.stringify(params ?? {}),
                OC_OUTDIR: outdir,
                OC_THEME: theme === "light" ? "light" : "dark",
                OC_FORMATS: formats,
            },
            windowsHide: true,
        });

        let stdout = "";
        let stderr = "";
        let killed = false;

        const timer = setTimeout(() => {
            killed = true;
            child.kill();
        }, RUN_TIMEOUT_MS);

        const cap = (buf, chunk) =>
            buf.length > MAX_OUTPUT_BYTES ? buf : buf + chunk.toString();
        child.stdout.on("data", (c) => (stdout = cap(stdout, c)));
        child.stderr.on("data", (c) => (stderr = cap(stderr, c)));

        child.on("error", (err) => {
            clearTimeout(timer);
            resolve({ ok: false, kind: "spawn-failed", error: err.message });
        });

        child.on("close", () => {
            clearTimeout(timer);
            const durationMs = Date.now() - started;

            if (killed) {
                resolve({
                    ok: false,
                    kind: "timeout",
                    error: `Octave did not finish within ${RUN_TIMEOUT_MS / 1000}s.`,
                    durationMs,
                });
                return;
            }

            const match = stdout.match(/<<<OC_JSON>>>([\s\S]*?)<<<END>>>/);
            if (!match) {
                resolve({
                    ok: false,
                    kind: "no-payload",
                    error: "Octave produced no result payload.",
                    stdout: cleanOutput(stdout),
                    stderr: cleanOutput(stderr),
                    durationMs,
                });
                return;
            }

            let payload;
            try {
                payload = JSON.parse(match[1]);
            } catch (err) {
                resolve({ ok: false, kind: "bad-json", error: err.message, durationMs });
                return;
            }

            const console_ = cleanOutput(
                stdout.replace(/<<<OC_JSON>>>[\s\S]*?<<<END>>>/, "") + "\n" + stderr,
            );

            resolve({
                ok: payload.ok !== false,
                error: payload.ok === false ? payload.error : undefined,
                payload,
                console: console_,
                durationMs,
            });
        });
    });
}
