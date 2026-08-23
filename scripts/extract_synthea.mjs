// Reduce a raw Synthea CSV export into the two small numeric tables this repo
// ships in data/. Run it only when you want to refresh or enlarge the sample:
//
//   node scripts/extract_synthea.mjs .synthea/big/csv data
//
// The output is deliberately numeric-only so the Octave side can read it with
// a plain dlmread() and no CSV parsing, and small enough to commit.
//
// Synthea output is synthetic. It contains no PHI and is safe to redistribute.
//
// A full Synthea export is large (observations.csv alone runs to hundreds of
// megabytes), so every file is streamed and filtered row by row rather than
// read into memory.

import { createReadStream, writeFileSync, mkdirSync } from "node:fs";
import { createInterface } from "node:readline";
import path from "node:path";

const srcDir = process.argv[2] ?? ".synthea/big/csv";
const outDir = process.argv[3] ?? "data";

/** Split one CSV line, honouring quoted fields that contain commas. */
function splitLine(line) {
    const out = [];
    let field = "";
    let quoted = false;

    for (let i = 0; i < line.length; i++) {
        const c = line[i];
        if (quoted) {
            if (c === '"') {
                if (line[i + 1] === '"') {
                    field += '"';
                    i++;
                } else quoted = false;
            } else field += c;
        } else if (c === '"') quoted = true;
        else if (c === ",") {
            out.push(field);
            field = "";
        } else field += c;
    }
    out.push(field);
    return out;
}

/** Stream a CSV file, invoking onRow for each record. Keeps memory flat. */
async function streamCsv(file, onRow) {
    const rl = createInterface({
        input: createReadStream(file),
        crlfDelay: Infinity,
    });

    let header = null;
    for await (const line of rl) {
        if (!line) continue;
        if (!header) {
            header = splitLine(line).map((h) => h.trim());
            continue;
        }
        const cells = splitLine(line);
        const row = {};
        for (let i = 0; i < header.length; i++) row[header[i]] = cells[i] ?? "";
        onRow(row);
    }
}

const yearsBetween = (a, b) => (b - a) / (365.2425 * 24 * 3600 * 1000);

// ----------------------------------------------------------------- patients

const birth = new Map();
const sexOf = new Map();

await streamCsv(path.join(srcDir, "patients.csv"), (p) => {
    birth.set(p.Id, new Date(p.BIRTHDATE).getTime());
    sexOf.set(p.Id, p.GENDER === "F" ? 1 : 0);
});
console.log(`patients: ${birth.size}`);

// ------------------------------------------------------------------- stays
// One row per acute inpatient stay: length of stay, patient age at admission,
// and whether it was an ICU admission.

const stays = [];

await streamCsv(path.join(srcDir, "encounters.csv"), (e) => {
    if (e.ENCOUNTERCLASS !== "inpatient") return;

    const start = new Date(e.START).getTime();
    const stop = new Date(e.STOP).getTime();
    if (!Number.isFinite(start) || !Number.isFinite(stop) || stop <= start) return;

    const los = (stop - start) / 86_400_000;
    // Drop implausible acute stays: sub-4-hour "admissions" are really
    // observation visits, and Synthea occasionally emits multi-year records.
    if (los < 0.16 || los > 60) return;

    const b = birth.get(e.PATIENT);
    const age = b ? Math.round(yearsBetween(b, start)) : -1;
    if (age < 0 || age > 105) return;

    const icu = /intensive care|critical care/i.test(e.DESCRIPTION ?? "") ? 1 : 0;
    stays.push([los.toFixed(3), age, icu]);
});
console.log(`stays: ${stays.length}`);

// ---------------------------------------------------------------- baselines
// One row per patient, from that patient's most recent observation of each
// vital sign.
//
// Heart rate, respiratory rate and systolic BP are charted at routine visits,
// so nearly every adult has them. SpO2 and temperature are only recorded when
// there is a reason to -- which means requiring them would select almost
// exclusively for already-sick patients (in a 1745-patient run, mean SpO2 of
// the complete-vitals cohort is 89% and mean temperature 38.2 C). They are
// therefore optional here and written as -1 when absent, which is also a fair
// reflection of how sparse real EHR vitals are.

const WANT = {
    "Heart rate": "hr",
    "Respiratory rate": "rr",
    "Systolic Blood Pressure": "sbp",
    "Oxygen saturation in Arterial blood": "spo2",
    "Body temperature": "temp",
};
const REQUIRED = ["hr", "rr", "sbp"];
const latest = new Map();

await streamCsv(path.join(srcDir, "observations.csv"), (o) => {
    const key = WANT[o.DESCRIPTION];
    if (!key) return;

    const value = Number(o.VALUE);
    if (!Number.isFinite(value)) return;

    const when = new Date(o.DATE).getTime();
    let rec = latest.get(o.PATIENT);
    if (!rec) {
        rec = {};
        latest.set(o.PATIENT, rec);
    }
    if (!rec[key] || when > rec[key].when) rec[key] = { value, when };
});

const baselines = [];
for (const [id, rec] of latest) {
    if (!REQUIRED.every((k) => rec[k])) continue;

    const b = birth.get(id);
    const age = b ? Math.round(yearsBetween(b, rec.hr.when)) : -1;
    if (age < 16 || age > 105) continue; // adult NEWS2 only

    const opt = (k, digits) => (rec[k] ? rec[k].value.toFixed(digits) : "-1");

    baselines.push([
        age,
        sexOf.get(id) ?? 0,
        rec.hr.value.toFixed(1),
        rec.rr.value.toFixed(1),
        rec.sbp.value.toFixed(1),
        opt("spo2", 1),
        opt("temp", 2),
    ]);
}
console.log(`baselines: ${baselines.length}`);

// -------------------------------------------------------------------- write

mkdirSync(outDir, { recursive: true });

const write = (name, header, rows) => {
    const file = path.join(outDir, name);
    writeFileSync(file, header + "\n" + rows.map((r) => r.join(",")).join("\n") + "\n");
    console.log(`wrote ${file}: ${rows.length} rows`);
};

write("synthea_stays.csv", "los_days,age,icu", stays);
write("synthea_baselines.csv", "age,sex,hr,rr,sbp,spo2,temp", baselines);
