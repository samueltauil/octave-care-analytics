// scenario definitions shared by the canvas UI and the agent-callable actions.
// Keeping them in one place means the sliders the user drags and the params
// the agent sets can never drift apart.
//
// Both SCENARIOS come from the HLS Use Case Catalog, Health Providers ->
// Care Delivery & Clinical Operations.

export const SCENARIOS = {
    capacity: {
        label: "Bed capacity",
        blurb:
            "Hospital Capacity and Length-of-Stay Optimization. Lengths of stay are resampled " +
            "from 1,807 real Synthea inpatient stays. How many beds does half a day of ALOS free up?",
        controls: [
            { key: "admits", label: "Admissions", min: 10, max: 90, step: 1, unit: "/day", value: 45 },
            { key: "alos", label: "Avg length of stay", min: 2, max: 10, step: 0.1, unit: "days", value: 4.8 },
            { key: "beds", label: "Staffed beds", min: 120, max: 420, step: 5, unit: "", value: 265 },
            { key: "surge", label: "Seasonal surge", min: 0, max: 60, step: 5, unit: "%", value: 25 },
        ],
    },
    monitoring: {
        label: "Early warning",
        blurb:
            "Real-Time Clinical Surveillance and Early Warning. A NEWS2 score on a Synthea patient's " +
            "vitals. Catch deterioration sooner, or stop crying wolf -- pick one.",
        controls: [
            { key: "patient", label: "Patient", min: 1, max: 100, step: 1, unit: "#", value: 19 },
            { key: "threshold", label: "Alert threshold", min: 2, max: 9, step: 0.5, unit: "NEWS2", value: 4 },
            { key: "persist", label: "Consecutive readings", min: 1, max: 8, step: 1, unit: "", value: 2 },
            { key: "window", label: "Smoothing", min: 5, max: 120, step: 5, unit: "min", value: 30 },
            { key: "noise", label: "Artefact level", min: 0.2, max: 2.5, step: 0.1, unit: "x", value: 1.4 },
        ],
    },
};

export function defaultParams(scenario) {
    const spec = SCENARIOS[scenario] ?? SCENARIOS.capacity;
    return Object.fromEntries(spec.controls.map((c) => [c.key, c.value]));
}

/** Clamp/coerce agent- or UI-supplied params against the control spec. */
export function sanitizeParams(scenario, params) {
    const spec = SCENARIOS[scenario] ?? SCENARIOS.capacity;
    const out = defaultParams(scenario);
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