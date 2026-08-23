function v = sim_vitals (varargin)
  % SIM_VITALS  A 24-hour bedside telemetry stream for one deteriorating patient.
  %
  %   v = sim_vitals ("patient", 19, "noise", 1.4)
  %
  % The patient's resting vital signs are a real row from
  % data/synthea_baselines.csv (1,456 synthetic patients). On top of that
  % baseline this adds:
  %
  %   * a slow circadian drift,
  %   * measurement noise,
  %   * occasional artefacts -- a cuff slipping, a probe off the finger, the
  %     patient rolling over -- which are the single biggest source of false
  %     alerts in real monitoring, and
  %   * a sepsis-like deterioration beginning at `onset` hours: respiratory
  %     rate and heart rate climb, blood pressure falls, saturation drops and
  %     temperature rises.
  %
  % Synthea gives us a believable starting physiology; it does not produce
  % high-frequency telemetry, so the stream itself is simulated.

  p = parse_opts (varargin, struct ( ...
        "patient", 1, "hours", 24, "dt_min", 5, ...
        "onset", 14, "noise", 1.4, "seed", 11));

  b = load_synthea ("baselines");
  idx = 1 + mod (round (p.patient) - 1, b.n);

  % SpO2 and temperature are only charted when there is a reason to, so a
  % patient may have no recorded value. Fall back to normal adult resting
  % values rather than dropping the patient.
  base.hr   = b.hr(idx);
  base.rr   = b.rr(idx);
  base.sbp  = b.sbp(idx);
  base.spo2 = pick (b.spo2(idx), 97.0);
  base.temp = pick (b.temp(idx), 36.8);

  rand ("state", p.seed + idx);
  randn ("state", p.seed + idx);

  n = round (p.hours * 60 / p.dt_min);
  t = (0:n-1) * p.dt_min / 60;

  % Deterioration ramp: exactly zero until onset, then a saturating rise.
  %
  % This has to be zero before onset, not merely small. A sigmoid centred on
  % onset would already have the patient 40% deteriorated at onset, so the
  % alert that correctly caught them would be scored as a false alert.
  tau  = 3.0;                       % hours to substantially deteriorate
  ramp = (t >= p.onset) .* (1 - exp (-(t - p.onset) / tau));
  ramp = max (0, ramp);

  % Sepsis-like trajectory. Deltas are the full-deterioration offsets.
  clean.rr   = base.rr   + 12.0 * ramp;
  clean.hr   = base.hr   + 45.0 * ramp;
  clean.sbp  = base.sbp  - 35.0 * ramp;
  clean.spo2 = base.spo2 -  9.0 * ramp;
  clean.temp = base.temp +  2.3 * ramp;

  % Circadian wobble, out of phase per vital so they do not move as one.
  clean.rr   += 0.6 * sin (2*pi*t/12);
  clean.hr   += 3.0 * sin (2*pi*t/12 + 0.7);
  clean.sbp  += 4.0 * sin (2*pi*t/12 + 1.4);
  clean.temp += 0.15 * sin (2*pi*t/12 + 2.1);

  sd = struct ("rr", 1.1, "hr", 3.5, "sbp", 5.0, "spo2", 0.9, "temp", 0.18);
  keys = fieldnames (sd);

  v.raw = struct ();
  for k = 1:numel (keys)
    f = keys{k};
    noise = p.noise * sd.(f) * randn (1, n);
    v.raw.(f) = clean.(f) + noise + p.noise * artefact (n, sd.(f));
  end

  % Keep every channel physiologically possible after noise.
  v.raw.spo2 = min (100, max (60, v.raw.spo2));
  v.raw.sbp  = max (40, v.raw.sbp);
  v.raw.rr   = max (4,  v.raw.rr);
  v.raw.hr   = max (25, v.raw.hr);

  v.t       = t;
  v.clean   = clean;
  v.base    = base;
  v.onset   = p.onset;
  v.dt_min  = p.dt_min;
  v.patient = idx;
  v.age     = b.age(idx);
  v.sex     = b.sex(idx);

  v.score       = news2_score (v.raw);
  v.clean_score = news2_score (clean);
end

% ---------------------------------------------------------------------------

function a = artefact (n, sd)
  % Isolated spikes at ~2% of samples: a probe off, a cuff slipping, movement.
  a = zeros (1, n);
  hit = rand (1, n) < 0.02;
  k = sum (hit);
  if k > 0
    a(hit) = sd * (3 + 3 * rand (1, k)) .* sign (randn (1, k));
  end
end

function x = pick (value, fallback)
  if value < 0 || isnan (value)
    x = fallback;
  else
    x = value;
  end
end
