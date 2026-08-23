function score = news2_score (v)
  % NEWS2_SCORE  National Early Warning Score 2, computed per sample.
  %
  %   score = news2_score (struct ("rr", .., "spo2", .., "sbp", .., "hr", .., "temp", ..))
  %
  % Fields are row vectors of equal length. Returns the aggregate NEWS2 score
  % at each sample.
  %
  % This is the real published scoring table (RCP NEWS2, SpO2 Scale 1). The
  % consciousness (ACVPU) and supplemental-oxygen components are not modelled
  % here, so scores are the physiological subtotal. Escalation thresholds in
  % routine use: 5 = urgent review, 7 = emergency response.

  n = numel (v.rr);
  score = zeros (1, n);

  % ------------------------------------------------------- respiratory rate
  rr = v.rr;
  score += 3 * (rr < 9) ...
         + 1 * (rr >= 9  & rr < 12) ...
         + 2 * (rr >  20 & rr <= 24) ...
         + 3 * (rr >  24);

  % -------------------------------------------------- oxygen saturation (S1)
  sp = v.spo2;
  score += 3 * (sp < 92) ...
         + 2 * (sp >= 92 & sp < 94) ...
         + 1 * (sp >= 94 & sp < 96);

  % ------------------------------------------------------ systolic pressure
  sbp = v.sbp;
  score += 3 * (sbp <= 90) ...
         + 2 * (sbp >  90  & sbp <= 100) ...
         + 1 * (sbp > 100  & sbp <= 110) ...
         + 3 * (sbp >= 220);

  % ------------------------------------------------------------------ pulse
  hr = v.hr;
  score += 3 * (hr <= 40) ...
         + 1 * (hr >  40  & hr <= 50) ...
         + 1 * (hr >  90  & hr <= 110) ...
         + 2 * (hr > 110  & hr <= 130) ...
         + 3 * (hr > 130);

  % ------------------------------------------------------------ temperature
  tp = v.temp;
  score += 3 * (tp <= 35.0) ...
         + 1 * (tp >  35.0 & tp <= 36.0) ...
         + 1 * (tp >  38.0 & tp <= 39.0) ...
         + 2 * (tp >  39.0);
end
