// Demo definitions shared by the canvas UI and the agent-callable actions.
// Keeping them in one place means the sliders the user drags and the params
// the agent sets can never drift apart.

export const DEMOS = {
    filter: {
        label: "Low-pass filter",
        blurb: "Rescue a 7 Hz sensor signal buried under 60 Hz mains hum and broadband noise.",
        controls: [
            { key: "fc", label: "Cutoff", min: 2, max: 200, step: 1, unit: "Hz", value: 25 },
            { key: "order", label: "Order", min: 8, max: 256, step: 2, unit: "taps", value: 64 },
            { key: "noise", label: "Noise", min: 0, max: 1, step: 0.05, unit: "sigma", value: 0.35 },
            {
                key: "window",
                label: "Window",
                type: "select",
                options: ["hamming", "hann", "blackman", "rect"],
                value: "hamming",
            },
        ],
    },
    pid: {
        label: "PID step response",
        blurb: "Tune a PID controller driving a lightly damped second-order plant.",
        controls: [
            { key: "kp", label: "Kp", min: 0, max: 20, step: 0.1, unit: "", value: 6 },
            { key: "ki", label: "Ki", min: 0, max: 10, step: 0.1, unit: "", value: 3 },
            { key: "kd", label: "Kd", min: 0, max: 2, step: 0.01, unit: "", value: 0.05 },
            { key: "zeta", label: "Plant damping", min: 0.05, max: 1, step: 0.05, unit: "", value: 0.25 },
            { key: "wn", label: "Plant wn", min: 1, max: 12, step: 0.5, unit: "rad/s", value: 4 },
        ],
    },
};

export function defaultParams(demo) {
    const spec = DEMOS[demo] ?? DEMOS.filter;
    return Object.fromEntries(spec.controls.map((c) => [c.key, c.value]));
}

/** Clamp/coerce agent- or UI-supplied params against the control spec. */
export function sanitizeParams(demo, params) {
    const spec = DEMOS[demo] ?? DEMOS.filter;
    const out = defaultParams(demo);
    if (!params || typeof params !== "object") return out;

    for (const c of spec.controls) {
        if (!(c.key in params)) continue;
        const raw = params[c.key];
        if (c.type === "select") {
            if (c.options.includes(raw)) out[c.key] = raw;
        } else {
            const n = Number(raw);
            if (Number.isFinite(n)) out[c.key] = Math.min(c.max, Math.max(c.min, n));
        }
    }
    return out;
}
