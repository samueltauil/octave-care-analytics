function m = analyze_filter (f, s)
  % ANALYZE_FILTER  Quantify how well a filter cleans up a signal.
  %
  %   m = analyze_filter (filt, sig)
  %
  % Returns the metrics the canvas shows in its metrics strip:
  %   fc_hz, taps, f3db_hz, passband_ripple_db,
  %   stopband_atten_db (worst attenuation above the first stopband tone),
  %   hum_atten_db (attenuation at the strongest interfering tone),
  %   snr_before_db / snr_after_db / snr_gain_db.

  r = filter_response (f);

  m.fc_hz = f.fc;
  m.taps  = f.taps;
  m.order = f.order;

  % -3 dB point.
  below = find (r.db <= -3, 1);
  if isempty (below)
    m.f3db_hz = NaN;
  else
    m.f3db_hz = r.freq(below);
  end

  pass = r.freq <= 0.8 * f.fc;
  m.passband_ripple_db = max (r.db(pass)) - min (r.db(pass));

  stop = r.freq >= 2 * f.fc;
  if any (stop)
    m.stopband_atten_db = -max (r.db(stop));
  else
    m.stopband_atten_db = NaN;
  end

  if nargin >= 2 && ~isempty (s)
    % Attenuation at the loudest interfering tone (everything but the target).
    [~, keep] = min (s.tones);
    others = setdiff (1:numel (s.tones), keep);
    if isempty (others)
      m.hum_hz = NaN;
      m.hum_atten_db = NaN;
    else
      [~, worst] = max (s.amps(others));
      fhum = s.tones(others(worst));
      m.hum_hz = fhum;
      m.hum_atten_db = -interp1 (r.freq, r.db, fhum, "linear", "extrap");
    end

    y = apply_filter (f, s.x);
    m.snr_before_db = snr_db (s.target, s.x - s.target);
    m.snr_after_db  = snr_db (s.target, y - s.target);
    m.snr_gain_db   = m.snr_after_db - m.snr_before_db;
    m.rms_error     = sqrt (mean ((y - s.target).^2));
  end
end

function v = snr_db (sig, err)
  v = 10 * log10 (sum (sig.^2) / max (sum (err.^2), 1e-18));
end
