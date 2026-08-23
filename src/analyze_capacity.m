function m = analyze_capacity (s)
  % ANALYZE_CAPACITY  Turn a simulated census into capacity metrics.
  %
  %   m = analyze_capacity (sim_census ())
  %
  % `overflow` is the number of patients per day with no staffed bed. In a real
  % hospital those patients do not vanish -- they board in the ED, delay
  % elective cases, or get diverted -- so bed-days of overflow is the number
  % operations leaders actually feel.

  over = max (0, s.census - s.beds);

  m.mean_census   = mean (s.census);
  m.peak_census   = max (s.census);
  m.occupancy_pct = 100 * mean (s.census) / s.beds;
  m.peak_occ_pct  = 100 * max (s.census) / s.beds;
  m.days_over     = sum (over > 0);
  m.days_total    = numel (s.census);
  m.pct_days_over = 100 * sum (over > 0) / numel (s.census);
  m.beddays_over  = sum (over);
  m.worst_overflow = max (over);
  m.overflow      = over;

  % Beds you would have to add to absorb the peak, or free beds at the peak.
  m.beds_to_add   = max (0, m.peak_census - s.beds);
  m.headroom      = s.beds - m.peak_census;

  % Little's Law: the steady-state census implied by the arrival rate actually
  % simulated (including the seasonal surge) and the average length of stay.
  % The census curve should hover around this line -- that is the check that
  % the simulation is behaving, and the reason ALOS is a capacity lever.
  m.mean_admits    = mean (s.admissions);
  m.littles_census = m.mean_admits * s.alos;
  m.realized_alos  = s.realized_alos;

  % What one fewer day of ALOS would release, in beds. This is the number the
  % catalog's discovery question asks for.
  m.beds_per_alos_day = m.mean_admits;

  m.alos   = s.alos;
  m.admits = s.admits;
  m.beds   = s.beds;
end
