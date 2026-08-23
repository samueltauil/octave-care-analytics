function s = sim_census (varargin)
  % SIM_CENSUS  Simulate daily inpatient census for a medical service line.
  %
  %   s = sim_census ("admits", 45, "alos", 4.8, "beds", 250, "surge", 20)
  %
  % Lengths of stay are resampled from the 1,807 real acute inpatient stays in
  % data/synthea_stays.csv, so the distribution keeps its true right skew -- a
  % long tail of complex patients on top of a short median stay. That tail is
  % exactly what makes bed planning hard, and an exponential fit would flatten
  % it.
  %
  % The `alos` slider rescales that empirical distribution to the requested
  % mean. The shape stays real; the mean is the scenario.
  %
  % Little's Law is the punchline: mean census ~= admits/day x ALOS. Taking
  % half a day off ALOS removes roughly admits/2 patients from the ward at any
  % moment, which is why length of stay is a capacity lever and not just a
  % quality metric.
  %
  % Core Octave only: there is no poissrnd without the statistics package, so
  % the arrival sampler is implemented below.

  p = parse_opts (varargin, struct ( ...
        "days", 180, "admits", 45, "alos", 4.8, ...
        "beds", 250, "surge", 20, "seed", 7));

  rand ("state", p.seed);

  stays = load_synthea ("stays");
  emp   = stays.los_days;
  scale = p.alos / mean (emp);      % retarget the real distribution's mean

  days    = max (30, round (p.days));
  burn    = 150;                    % discarded warm-up days (see below)
  total   = days + burn;
  horizon = total + 400;            % room for stays running past the horizon
  discharge = zeros (1, horizon + 1);

  % Warm start: seed the ward with a steady-state population so day 1 is not
  % an empty hospital. This is only approximate -- the patients occupying beds
  % at any instant are length-biased towards long stays -- so the first months
  % are simulated and then discarded as burn-in rather than reported.
  n0 = round (p.admits * p.alos);
  for i = 1:n0
    los = draw_los (emp, scale);
    d = 1 + floor (rand () * los);   % uniformly through their stay
    if d <= horizon
      discharge(d) = discharge(d) + 1;
    end
  end
  occupied = n0;

  census     = zeros (1, total);
  admissions = zeros (1, total);
  surge      = zeros (1, total);
  los_sum = 0;
  los_n   = 0;

  for d = 1:total
    surge(d) = surge_factor (d - burn, days, p.surge);
    a = poisson_sample (p.admits * surge(d));
    admissions(d) = a;

    for i = 1:a
      los = draw_los (emp, scale);
      los_sum = los_sum + los;
      los_n = los_n + 1;
      idx = d + los;
      if idx <= horizon
        discharge(idx) = discharge(idx) + 1;
      end
    end

    occupied = occupied + a - discharge(d);
    census(d) = occupied;
  end

  keep = burn + (1:days);           % report the equilibrium period only

  s.day        = 1:days;
  s.census     = census(keep);
  s.admissions = admissions(keep);
  s.surge      = surge(keep);
  s.beds       = round (p.beds);
  s.alos       = p.alos;
  s.admits     = p.admits;
  s.surge_pct  = p.surge;
  s.n_stays    = stays.n;
  s.realized_alos = los_sum / max (1, los_n);
end

% ---------------------------------------------------------------------------

function los = draw_los (emp, scale)
  % Resample a real stay and rescale it to the requested mean, then round to
  % whole bed-days without bias: a plain ceil() would add about half a day to
  % every stay and quietly break Little's Law. At least 1 day, because a
  % patient who stays overnight occupies a bed for the whole day.
  x = emp(randi(numel(emp))) * scale;
  los = max (1, floor (x) + (rand () < mod (x, 1)));
end

function f = surge_factor (d, days, surge_pct)
  % A smooth seasonal bump peaking 60% of the way through the horizon.
  c = 0.60 * days;
  w = 0.22 * days;
  f = 1 + (surge_pct / 100) * exp (-0.5 * ((d - c) / w)^2);
end

function k = poisson_sample (lambda)
  % Knuth's algorithm. Fine for the arrival rates a hospital ward sees;
  % exp(-lambda) only underflows past lambda ~ 700.
  if lambda <= 0
    k = 0;
    return;
  end
  L = exp (-lambda);
  k = 0;
  prod_ = 1;
  do
    k = k + 1;
    prod_ = prod_ * rand ();
  until (prod_ <= L)
  k = k - 1;
end
