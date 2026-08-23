function m = analyze_step (r, tol)
  % ANALYZE_STEP  Classic step-response metrics for the canvas metrics strip.
  %
  %   m = analyze_step (resp)          % 2% settling band by default
  %   m = analyze_step (resp, 0.05)    % 5% band
  %
  % Returns: overshoot_pct, rise_time_s (10->90%), settling_time_s,
  %          steady_state_error, peak_value, peak_time_s.

  if nargin < 2 || isempty (tol), tol = 0.02; end

  y  = r.y(:);
  t  = r.t(:);
  sp = r.setpoint;

  [peak, ip] = max (y);
  m.peak_value   = peak;
  m.peak_time_s  = t(ip);
  m.overshoot_pct = max (0, (peak - sp) / sp * 100);

  m.rise_time_s = crossing (t, y, 0.9*sp) - crossing (t, y, 0.1*sp);

  outside = find (abs (y - sp) > tol * abs (sp), 1, "last");
  if isempty (outside)
    m.settling_time_s = 0;
  elseif outside >= numel (t)
    m.settling_time_s = NaN;   % never settles within the simulated window
  else
    m.settling_time_s = t(outside + 1);
  end

  tail = y(max (1, round (0.9*numel (y))):end);
  m.steady_state_error = sp - mean (tail);
  m.max_control_effort = max (abs (r.u));
  m.gains = r.gains;
end

function tc = crossing (t, y, level)
  idx = find (y >= level, 1);
  if isempty (idx)
    tc = NaN;
  elseif idx == 1
    tc = t(1);
  else
    % Linear interpolation between the two bracketing samples.
    y0 = y(idx-1); y1 = y(idx);
    tc = t(idx-1) + (level - y0) / (y1 - y0) * (t(idx) - t(idx-1));
  end
end
