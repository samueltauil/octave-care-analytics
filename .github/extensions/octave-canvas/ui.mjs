// The canvas panel: a single self-contained HTML document.
//
// Division of labour with Octave: Octave renders *data* into a themed SVG;
// this panel renders all the *chrome* -- title, legend chips, metrics strip,
// controls, console and export. That split exists partly by design (HTML text
// is sharper and themeable) and partly by necessity (the headless gnuplot
// toolkit silently drops Octave legends).

import { SCENARIOS } from "./scenarios.mjs";

export function renderHtml() {
    return `<!doctype html>
<html lang="en" data-theme="dark">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>Octave Canvas</title>
<style>
  :root {
    --bg: #0d0f14;
    --surface: #141821;
    --surface-2: #1b2030;
    --border: #262c3b;
    --fg: #e6eaf2;
    --muted: #8c96a8;
    --accent: #56b4e9;
    --ok: #00bd8a;
    --warn: #e69f00;
    --danger: #f06071;
    --radius: 12px;
    --shadow: 0 1px 2px rgba(0,0,0,.4), 0 8px 24px rgba(0,0,0,.28);
  }
  html[data-theme="light"] {
    --bg: #ffffff;
    --surface: #f7f8fa;
    --surface-2: #eef1f5;
    --border: #dde1e8;
    --fg: #1a1e26;
    --muted: #6b7280;
    --shadow: 0 1px 2px rgba(16,24,40,.06), 0 8px 24px rgba(16,24,40,.08);
  }

  * { box-sizing: border-box; }
  html, body { height: 100%; }
  body {
    margin: 0; background: var(--bg); color: var(--fg);
    font: 14px/1.5 ui-sans-serif, -apple-system, "Segoe UI", Roboto, sans-serif;
    -webkit-font-smoothing: antialiased;
    /* The panel owns its own scrolling (see .layout) so the header stays put
       and nothing can ever scroll sideways. */
    overflow: hidden;
    container-type: inline-size;
  }
  .wrap {
    height: 100%;
    padding: clamp(10px, 2cqi, 18px);
    max-width: 1180px; margin: 0 auto;
    display: grid; grid-template-rows: auto minmax(0, 1fr);
    gap: clamp(10px, 1.4cqi, 16px);
    min-width: 0;
  }
  .wrap > * { min-width: 0; }

  /* ---------------------------------------------------------------- header */
  /* Every link in the chain needs min-width:0. A grid/flex item defaults to a
     minimum of its min-content size, so one nowrap string (the blurb) is
     otherwise enough to force the whole column wider than the panel. */
  header { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; min-width: 0; }
  .brand { display: flex; align-items: baseline; gap: 10px; margin-right: auto; min-width: 0; }
  .brand h1 { font-size: 16px; font-weight: 650; margin: 0; letter-spacing: -.01em; white-space: nowrap; }
  .brand .sub { color: var(--muted); font-size: 12.5px; white-space: nowrap;
                overflow: hidden; text-overflow: ellipsis; min-width: 0; flex: 0 1 auto; }

  .tabs { display: flex; background: var(--surface-2); border: 1px solid var(--border);
          border-radius: 999px; padding: 3px; }
  .tabs button {
    border: 0; background: transparent; color: var(--muted); cursor: pointer;
    padding: 5px 14px; border-radius: 999px; font: inherit; font-size: 13px;
    transition: background .15s ease, color .15s ease;
  }
  .tabs button[aria-selected="true"] { background: var(--surface); color: var(--fg); box-shadow: var(--shadow); }

  .icon-btn {
    border: 1px solid var(--border); background: var(--surface); color: var(--muted);
    border-radius: 8px; height: 30px; padding: 0 11px; cursor: pointer; font: inherit; font-size: 13px;
    transition: color .15s ease, border-color .15s ease;
  }
  .icon-btn:hover { color: var(--fg); border-color: var(--muted); }

  .pill {
    display: inline-flex; align-items: center; gap: 7px; font-size: 12px;
    padding: 4px 11px; border-radius: 999px; border: 1px solid var(--border);
    background: var(--surface); color: var(--muted); white-space: nowrap;
  }
  .dot { width: 7px; height: 7px; border-radius: 50%; background: var(--ok); }
  .pill[data-state="running"] .dot { background: var(--warn); animation: pulse 1s ease-in-out infinite; }
  .pill[data-state="error"] .dot { background: var(--danger); }
  @keyframes pulse { 0%,100% { opacity: 1 } 50% { opacity: .25 } }

  /* ------------------------------------------------------------------ grid */
  /* Container queries, not viewport media queries: this panel is sized by the
     surrounding canvas, which has nothing to do with the window width. */
  .layout {
    display: grid; grid-template-columns: minmax(0, 1fr);
    gap: clamp(10px, 1.4cqi, 16px); align-items: start;
    min-width: 0; min-height: 0; overflow: auto; scrollbar-gutter: stable;
  }
  .layout > * { min-width: 0; }
  /* The one scroll surface in the panel -- keep it discreet. */
  .layout { scrollbar-width: thin; scrollbar-color: var(--border) transparent; }
  .layout::-webkit-scrollbar { width: 10px; }
  .layout::-webkit-scrollbar-track { background: transparent; }
  .layout::-webkit-scrollbar-thumb {
    background: var(--border); border-radius: 999px; border: 3px solid var(--bg);
  }
  .layout:hover::-webkit-scrollbar-thumb { background: var(--muted); }
  @container (min-width: 800px) {
    .layout { grid-template-columns: minmax(0, 1fr) 268px; }
    .layout > aside { position: sticky; top: 0; }
  }
  @container (max-width: 560px) { .brand .sub { display: none; } }

  .stack { display: grid; gap: clamp(10px, 1.4cqi, 16px); min-width: 0; }

  .card {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: var(--radius); box-shadow: var(--shadow); overflow: hidden;
    min-width: 0;
  }
  .card > h2 {
    margin: 0; padding: 12px 16px; font-size: 12px; font-weight: 600;
    letter-spacing: .06em; text-transform: uppercase; color: var(--muted);
    border-bottom: 1px solid var(--border);
  }
  .card .body { padding: 14px 16px; }

  /* ---------------------------------------------------------------- figure */
  /* The figure scales to whatever room the panel has: full width, capped by
     the available height so a short panel shrinks the plot instead of
     growing a scrollbar. The viewBox keeps the aspect ratio. */
  #figure { padding: 6px 8px 10px; min-height: 0; display: grid; place-items: center; }
  #figure svg {
    width: 100%; height: auto; max-width: 100%; max-height: min(46vh, 430px);
    display: block; border-radius: 8px;
  }
  #figure.loading { position: relative; }
  .skeleton {
    width: 100%; height: clamp(150px, 34vh, 340px); border-radius: 8px;
    background: linear-gradient(100deg, var(--surface-2) 30%, var(--border) 50%, var(--surface-2) 70%);
    background-size: 220% 100%; animation: shimmer 1.4s linear infinite;
  }
  @keyframes shimmer { to { background-position: -220% 0; } }
  .fade-in { animation: fade .35s ease both; }
  @keyframes fade { from { opacity: 0; transform: translateY(4px); } to { opacity: 1; transform: none; } }

  .legend { display: flex; flex-wrap: wrap; gap: 6px 14px; padding: 4px 10px 8px; }
  .legend span { display: inline-flex; align-items: center; gap: 7px; font-size: 12.5px; color: var(--muted); }
  .swatch { width: 16px; height: 0; border-top-width: 2.5px; border-radius: 2px; }

  /* --------------------------------------------------------------- metrics */
  .metrics { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 220px), 1fr)); gap: 1px;
             background: var(--border); border-top: 1px solid var(--border); }
  .metric { background: var(--surface); padding: 11px 14px; min-width: 0; }
  .metric .k { font-size: 11px; font-weight: 600; color: var(--muted); overflow-wrap: anywhere; }
  .metric .v { font-size: 19px; font-weight: 600; font-variant-numeric: tabular-nums; margin-top: 2px;
               font-feature-settings: "tnum"; overflow-wrap: anywhere; }
  .metric .v small { font-size: 11.5px; font-weight: 500; color: var(--muted); margin-left: 3px; }
  .help { margin: 8px 0 0; font-size: 12px; line-height: 1.45; color: var(--muted); }
  .scenario-explanation { margin: 0; padding: 12px 16px; font-size: 13px; line-height: 1.5; color: var(--muted); }
  .metric.changed .v { color: var(--accent); transition: color .6s ease; }

  /* -------------------------------------------------------------- controls */
  .ctrl { padding: 12px 16px; border-bottom: 1px solid var(--border); }
  .ctrl:last-child { border-bottom: 0; }
  .ctrl .row { display: flex; justify-content: space-between; align-items: baseline; gap: 8px; margin-bottom: 8px; }
  .ctrl label { font-size: 12.5px; color: var(--muted); }
  .ctrl output { flex-shrink: 0; font-size: 13px; font-weight: 600; font-variant-numeric: tabular-nums; }
  .ctrl output small { color: var(--muted); font-weight: 500; margin-left: 3px; }
  input[type=range] { -webkit-appearance: none; appearance: none; width: 100%; height: 4px;
                      background: var(--surface-2); border-radius: 999px; outline: none; }
  input[type=range]::-webkit-slider-thumb {
    -webkit-appearance: none; width: 15px; height: 15px; border-radius: 50%;
    background: var(--accent); cursor: pointer; border: 2px solid var(--surface);
    box-shadow: 0 0 0 1px var(--border);
  }
  select { width: 100%; background: var(--surface-2); color: var(--fg); border: 1px solid var(--border);
           border-radius: 7px; padding: 6px 8px; font: inherit; font-size: 13px; }

  /* --------------------------------------------------------- console/error */
  details { border-top: 1px solid var(--border); }
  details summary { padding: 10px 16px; cursor: pointer; font-size: 12.5px; color: var(--muted); list-style: none; }
  details summary::-webkit-details-marker { display: none; }
  details summary::before { content: "› "; display: inline-block; transition: transform .15s ease; }
  details[open] summary::before { transform: rotate(90deg); }
  pre { margin: 0; padding: 12px 16px; background: var(--bg); color: var(--muted);
        font: 12px/1.6 ui-monospace, "Cascadia Code", Menlo, monospace;
        white-space: pre-wrap; word-break: break-word; overflow-wrap: anywhere;
        max-height: min(30vh, 240px); overflow: auto; }
  .snippet { position: relative; }
  .snippet .copy { position: absolute; top: 8px; right: 10px; }
  .error {
    margin: 14px 16px; padding: 13px 15px; border-radius: 10px;
    border: 1px solid var(--danger); background: color-mix(in srgb, var(--danger) 10%, transparent);
  }
  .error b { display: block; margin-bottom: 5px; font-size: 13px; }
  .error code { font: 12px/1.6 ui-monospace, Menlo, monospace; color: var(--muted); }
  .hidden { display: none !important; }
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div class="brand">
      <h1>Octave Canvas</h1>
      <span class="sub" id="blurb"></span>
    </div>
    <div class="tabs" role="tablist" id="tabs"></div>
    <button class="icon-btn" id="theme-toggle" title="Toggle theme">◐ Theme</button>
    <span class="pill" id="status" data-state="idle"><span class="dot"></span><span id="status-text">ready</span></span>
  </header>

  <div class="layout">
    <div class="stack">
      <section class="card">
        <h2 id="fig-title">Simulation results</h2>
        <p class="scenario-explanation" id="scenario-explanation"></p>
        <div id="error-slot"></div>
        <div id="figure"><div class="skeleton"></div></div>
        <div class="legend" id="legend"></div>
        <div class="metrics" id="metrics"></div>
        <details id="console-wrap" class="hidden">
          <summary>Run details and errors</summary>
          <pre id="console"></pre>
        </details>
      </section>

      <section class="card snippet">
        <h2>Code to repeat this simulation</h2>
        <button class="icon-btn copy" id="copy">Copy</button>
        <pre id="snippet">-</pre>
      </section>
    </div>

    <aside class="card">
      <h2>Try different assumptions</h2>
      <div id="controls"></div>
      <div class="ctrl" style="display:flex; gap:8px;">
        <button class="icon-btn" id="reset" style="flex:1">Reset</button>
        <button class="icon-btn" id="rerun" style="flex:1">Run</button>
      </div>
    </aside>
  </div>
</div>

<script type="module">
const SCENARIOS = ${JSON.stringify(SCENARIOS)};

const el = (id) => document.getElementById(id);
let state = { scenario: "capacity", theme: "dark", params: {}, result: null };
let debounce = null;

/* ------------------------------------------------------------------ render */

function renderTabs() {
  el("tabs").innerHTML = Object.entries(SCENARIOS).map(([k, d]) =>
    \`<button role="tab" data-scenario="\${k}" aria-selected="\${k === state.scenario}">\${d.label}</button>\`).join("");
  el("tabs").querySelectorAll("button").forEach((b) =>
    b.onclick = () => { if (b.dataset.scenario !== state.scenario) switchDemo(b.dataset.scenario); });
  el("blurb").textContent = SCENARIOS[state.scenario].blurb;
  el("scenario-explanation").textContent = SCENARIOS[state.scenario].explanation;
}

function renderControls() {
  const spec = SCENARIOS[state.scenario];
  el("controls").innerHTML = spec.controls.map((c) => {
    const v = state.params[c.key] ?? c.value;
    const description = c.help ? \` aria-describedby="h-\${c.key}"\` : "";
    const help = c.help ? \`<p class="help" id="h-\${c.key}">\${escapeHtml(c.help)}</p>\` : "";
    if (c.type === "select") {
      return \`<div class="ctrl"><div class="row"><label for="c-\${c.key}">\${c.label}</label></div>
        <select id="c-\${c.key}" data-key="\${c.key}"\${description}>\${c.options.map((o) =>
          \`<option value="\${o}" \${o === v ? "selected" : ""}>\${o}</option>\`).join("")}</select>\${help}</div>\`;
    }
    return \`<div class="ctrl">
      <div class="row"><label for="c-\${c.key}">\${c.label}</label>
        <output id="o-\${c.key}">\${fmt(v, c.step)}<small>\${c.unit}</small></output></div>
      <input type="range" id="c-\${c.key}" data-key="\${c.key}"
             min="\${c.min}" max="\${c.max}" step="\${c.step}" value="\${v}"\${description} />
      \${help}
    </div>\`;
  }).join("");

  el("controls").querySelectorAll("[data-key]").forEach((input) => {
    const c = spec.controls.find((x) => x.key === input.dataset.key);
    input.addEventListener("input", () => {
      const val = c.type === "select" ? input.value : Number(input.value);
      state.params[c.key] = val;
      const out = el("o-" + c.key);
      if (out) out.innerHTML = fmt(val, c.step) + \`<small>\${c.unit}</small>\`;
      scheduleRun();
    });
  });
}

function fmt(v, step) {
  if (typeof v !== "number") return v;
  const dec = step >= 1 ? 0 : String(step).split(".")[1]?.length ?? 2;
  return v.toFixed(dec);
}

function renderResult(res) {
  const p = res.payload || {};
  el("fig-title").textContent = p.title || "Simulation results";

  const fig = el("figure");
  // gnuplot emits an XML prolog. Inlined into an HTML document that becomes a
  // stray comment node, so drop everything before the root element.
  const raw = res.svg || "";
  const start = raw.indexOf("<svg");
  fig.innerHTML = start > 0 ? raw.slice(start) : raw;
  fig.classList.remove("loading");
  fig.firstElementChild?.classList.add("fade-in");

  el("legend").innerHTML = (p.series || []).map((s) => {
    const dash = s.style === "dashed" ? "dashed" : ["dotted", "dashdot"].includes(s.style) ? "dotted" : "solid";
    return \`<span><i class="swatch" style="border-top-style:\${dash}; border-top-color:\${s.color}"></i>\${s.label}</span>\`;
  }).join("");

  const prev = state.result?.payload?.metrics || [];
  el("metrics").innerHTML = (p.metrics || []).map((m, i) => {
    const changed = prev[i] && prev[i].text !== m.text ? " changed" : "";
    return \`<div class="metric\${changed}"><div class="k">\${escapeHtml(m.label)}</div>
      <div class="v">\${escapeHtml(m.text)}\${m.unit ? \`<small>\${escapeHtml(m.unit)}</small>\` : ""}</div>
      \${m.help ? \`<p class="help">\${escapeHtml(m.help)}</p>\` : ""}</div>\`;
  }).join("");

  el("snippet").textContent = p.snippet || "-";

  const c = el("console");
  if (res.console) { c.textContent = res.console; el("console-wrap").classList.remove("hidden"); }
  else { el("console-wrap").classList.add("hidden"); }

  el("error-slot").innerHTML = "";
  setStatus("idle", \`\${(res.durationMs / 1000).toFixed(1)}s\`);
}

function renderError(res) {
  el("figure").classList.remove("loading");
  el("figure").innerHTML = "";
  el("error-slot").innerHTML = \`<div class="error"><b>\${escapeHtml(res.error || "Run failed")}</b>
    <code>\${escapeHtml(res.hint || res.kind || "")}</code></div>\`;
  setStatus("error", "failed");
}

const escapeHtml = (s) => String(s).replace(/[&<>"]/g, (ch) =>
  ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[ch]);

function setStatus(kind, text) {
  el("status").dataset.state = kind;
  el("status-text").textContent = text;
}

/* -------------------------------------------------------------------- data */

async function run() {
  setStatus("running", "Calculating...");
  el("figure").classList.add("loading");
  if (!el("figure").querySelector("svg")) el("figure").innerHTML = '<div class="skeleton"></div>';

  const res = await fetch("api/run", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ scenario: state.scenario, params: state.params, theme: state.theme }),
  }).then((r) => r.json());

  if (res.ok) { renderResult(res); state.result = res; }
  else renderError(res);
}

function scheduleRun() {
  clearTimeout(debounce);
  debounce = setTimeout(run, 260);
}

function switchDemo(scenario) {
  state.scenario = scenario;
  state.params = Object.fromEntries(SCENARIOS[scenario].controls.map((c) => [c.key, c.value]));
  state.result = null;
  renderTabs(); renderControls(); run();
}

/* ------------------------------------------------------------------- wiring */

el("theme-toggle").onclick = () => {
  state.theme = state.theme === "dark" ? "light" : "dark";
  document.documentElement.dataset.theme = state.theme;
  run();
};
el("reset").onclick = () => switchDemo(state.scenario);
el("rerun").onclick = run;
el("copy").onclick = async () => {
  await navigator.clipboard.writeText(el("snippet").textContent);
  el("copy").textContent = "Copied";
  setTimeout(() => (el("copy").textContent = "Copy"), 1200);
};

// The agent can drive the canvas too; poll for state it has changed so the
// panel stays in sync with what the model just did.
let seen = 0;
setInterval(async () => {
  const s = await fetch("api/state").then((r) => r.json()).catch(() => null);
  if (!s || s.revision === seen) return;
  seen = s.revision;
  const themeChanged = s.theme !== state.theme;
  state.scenario = s.scenario; state.params = s.params; state.theme = s.theme;
  document.documentElement.dataset.theme = s.theme;
  renderTabs(); renderControls();
  if (s.result?.ok) { renderResult(s.result); state.result = s.result; }
  else if (s.result) renderError(s.result);
}, 900);

(async function init() {
  const s = await fetch("api/state").then((r) => r.json()).catch(() => null);
  if (s) {
    seen = s.revision; state.scenario = s.scenario; state.params = s.params; state.theme = s.theme;
    document.documentElement.dataset.theme = s.theme;
  }
  renderTabs(); renderControls();
  if (s?.result?.ok) { renderResult(s.result); state.result = s.result; }
  else if (s?.running) { setStatus("running", "Calculating..."); }   // open() already kicked one off
  else run();
})();
</script>
</body>
</html>`;
}
