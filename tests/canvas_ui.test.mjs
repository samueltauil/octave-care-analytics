import assert from "node:assert/strict";
import { test } from "node:test";
import vm from "node:vm";

import { defaultParams, SCENARIOS } from "../.github/extensions/octave-canvas/scenarios.mjs";
import { renderHtml } from "../.github/extensions/octave-canvas/ui.mjs";

async function openPanel(scenario) {
    const elements = new Map();
    const element = (id) => {
        if (!elements.has(id)) elements.set(id, {
            innerHTML: "", textContent: "", dataset: {},
            classList: { add() {}, remove() {} },
            querySelectorAll: () => [], querySelector: () => null,
        });
        return elements.get(id);
    };
    const context = vm.createContext({
        document: { getElementById: element, documentElement: { dataset: {} } },
        fetch: async () => ({ json: async () => ({
            scenario, params: defaultParams(scenario), theme: "light", running: true,
        }) }),
        setInterval: () => 0, setTimeout, clearTimeout,
    });
    const script = renderHtml().match(/<script type="module">([\s\S]*?)<\/script>/)[1];
    await new vm.Script(script).runInContext(context);
    return { element, context };
}

for (const scenario of Object.keys(SCENARIOS)) {
    test(`${scenario} controls show explanations linked to their inputs`, async () => {
        const { element } = await openPanel(scenario);
        assert.equal(element("scenario-explanation").textContent, SCENARIOS[scenario].explanation);
        const controls = element("controls").innerHTML;
        for (const control of SCENARIOS[scenario].controls) {
            assert.ok(control.help.length > 0);
            assert.ok(controls.includes(`aria-describedby="h-${control.key}"`));
            assert.ok(controls.includes(`id="h-${control.key}"`));
            assert.ok(controls.includes(control.help));
        }
    });
}

test("result explanations are visible, escaped and paired with the right line style", async () => {
    const { element, context } = await openPanel("capacity");
    context.renderResult({
        ok: true, durationMs: 1000, svg: "<svg></svg>",
        payload: {
            title: "Capacity result",
            metrics: [{ label: "Bed-days short", text: "10", help: "5 beds < 6 beds & 2 days" }],
            series: [{ label: "Expected average", style: "dotted", color: "#123456" }],
        },
    });
    assert.match(element("metrics").innerHTML, /class="help">5 beds &lt; 6 beds &amp; 2 days/);
    assert.match(element("legend").innerHTML, /border-top-style:dotted/);
    assert.match(element("metrics").innerHTML, /Bed-days short/);
});
