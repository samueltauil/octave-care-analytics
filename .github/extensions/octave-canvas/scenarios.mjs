// scenario definitions shared by the canvas UI and the agent-callable actions.
// Keeping them in one place means the sliders the user drags and the params
// the agent sets can never drift apart.
//
// Both SCENARIOS come from the HLS Use Case Catalog, Health Providers ->
// Care Delivery & Clinical Operations.

export const SCENARIOS = {
    capacity: {
        label: "Bed capacity",
        blurb: "Explore demand for staffed beds.",
        explanation:
            "The chart shows how many patients need a bed over 180 simulated days. " +
            "The dotted line estimates average demand: average simulated admissions per day times average stay " +
            "(Little's Law). It does not predict the busiest day. Synthetic data, not a capacity guarantee.",
        controls: [
            { key: "admits", label: "Daily admissions", min: 10, max: 90, step: 1, unit: "patients/day", value: 45, help: "Patients admitted each day before the seasonal increase. Actual counts vary." },
            { key: "alos", label: "Average stay", min: 2, max: 10, step: 0.1, unit: "days", value: 4.8, help: "Average time each patient occupies a bed. Shorter stays reduce bed demand." },
            { key: "beds", label: "Staffed beds", min: 120, max: 420, step: 5, unit: "beds", value: 265, help: "Beds with the staff needed to use them, not just available rooms." },
            { key: "surge", label: "Seasonal increase", min: 0, max: 60, step: 5, unit: "%", value: 25, help: "Largest increase in expected daily admissions. At the seasonal peak, 40% means 1.4 times the baseline." },
        ],
    },
    monitoring: {
        label: "Early warning",
        blurb: "Explore alert timing and false alarms.",
        explanation:
            "NEWS2 scores vital-sign measurements. This demo uses five measurements, " +
            "leaving out consciousness and extra oxygen. The shaded area starts when the simulated " +
            "patient begins to decline. Alerts before then count as false alerts in this model. " +
            "This is a learning model, not clinical advice.",
        controls: [
            { key: "patient", label: "Patient example", min: 1, max: 100, step: 1, unit: "", value: 19, help: "Synthetic patient whose resting measurements start the simulation." },
            { key: "threshold", label: "Score needed to alert", min: 2, max: 9, step: 0.5, unit: "points", value: 4, help: "The averaged score must reach this value. Higher values can reduce false alerts but delay detection." },
            { key: "persist", label: "Readings needed", min: 1, max: 8, step: 1, unit: "in a row", value: 2, help: "A reading arrives every 5 minutes. An alert needs this many qualifying readings in a row." },
            { key: "window", label: "Average over", min: 5, max: 120, step: 5, unit: "min", value: 30, help: "Uses only current and earlier scores. Longer averaging can quiet noise but delay an alert." },
            { key: "noise", label: "Measurement noise", min: 0.2, max: 2.5, step: 0.1, unit: "x", value: 1.4, help: "Scales random variation and occasional sensor spikes. Larger values make readings less reliable." },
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