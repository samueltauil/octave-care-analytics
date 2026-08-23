function d = detect_deterioration (t, y, varargin)
  % DETECT_DETERIORATION  Threshold-with-persistence alerting on a score stream.
  %
  %   d = detect_deterioration (v.t, smoothed, "threshold", 5, "persist", 3, "onset", 14)
  %
  % Fires when the score has been at or above `threshold` for `persist`
  % consecutive readings, then re-arms once it drops back below. That is how
  % ward alerting actually works: one sustained episode should raise one alert,
  % not one per reading.
  %
  % Alerts before `onset` are false -- the patient was not deteriorating yet.
  % Those are the alerts that cause alert fatigue and get early-warning systems
  % switched off, so they are reported as prominently as the true detection.

  p = parse_opts (varargin, struct ("threshold", 5, "persist", 3, "onset", NaN));

  n = numel (y);
  above = y >= p.threshold;
  run = 0;
  armed = true;
  times = [];

  for i = 1:n
    if above(i)
      run = run + 1;
    else
      run = 0;
      armed = true;                 % re-arm once the patient settles
    end

    if run >= p.persist && armed
      times(end+1) = t(i);
      armed = false;
    end
  end

  d.alerts    = times;
  d.threshold = p.threshold;
  d.persist   = p.persist;
  d.onset     = p.onset;

  if isnan (p.onset)
    d.false_alerts = [];
    d.true_alert   = NaN;
  else
    d.false_alerts = times(times < p.onset);
    later = times(times >= p.onset);
    if isempty (later)
      d.true_alert = NaN;
    else
      d.true_alert = later(1);
    end
  end

  d.n_false = numel (d.false_alerts);
  d.detected = ~isnan (d.true_alert);

  % A threshold set below the patient's own resting score leaves the alarm
  % permanently on: it fires once, never clears, and so never re-arms to flag
  % the real deterioration. That is a distinct failure from "never crossed the
  % threshold", and it is the failure a too-low threshold actually causes.
  d.saturated = ~d.detected && ~isnan (p.onset) && any (above & (t >= p.onset));

  % Hours from the start of deterioration to the alert that caught it. This is
  % "time to recognition" -- the number the clinical case rests on.
  if d.detected
    d.time_to_recognition = d.true_alert - p.onset;
  else
    d.time_to_recognition = NaN;
  end

  % False alerts normalised to a 24-hour ward day, over the stable period only.
  stable_hours = p.onset - t(1);
  if stable_hours > 0
    d.false_per_day = 24 * d.n_false / stable_hours;
  else
    d.false_per_day = NaN;
  end
end
