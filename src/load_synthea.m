function d = load_synthea (what)
  % LOAD_SYNTHEA  Read one of the committed Synthea extracts from data/.
  %
  %   s = load_synthea ("stays")       % 1 row per acute inpatient stay
  %   b = load_synthea ("baselines")   % 1 row per patient, resting vitals
  %
  % The files are produced by scripts/extract_synthea.mjs from a raw Synthea
  % run (see README). They are numeric-only on purpose so this reader is a
  % single dlmread with no CSV parsing.
  %
  % Synthea (https://github.com/synthetichealth/synthea) generates synthetic
  % patients. There is no PHI here and the data is safe to redistribute.

  persistent cache;
  if isempty (cache)
    cache = struct ();
  end

  key = lower (what);
  if isfield (cache, key)
    d = cache.(key);
    return;
  end

  root = fileparts (fileparts (mfilename ("fullpath")));

  switch (key)
    case "stays"
      m = read_table (fullfile (root, "data", "synthea_stays.csv"));
      d.los_days = m(:,1).';
      d.age      = m(:,2).';
      d.icu      = logical (m(:,3).');
      d.n        = numel (d.los_days);

    case "baselines"
      m = read_table (fullfile (root, "data", "synthea_baselines.csv"));
      d.age  = m(:,1).';
      d.sex  = m(:,2).';       % 1 = female
      d.hr   = m(:,3).';
      d.rr   = m(:,4).';
      d.sbp  = m(:,5).';
      d.spo2 = m(:,6).';       % -1 when not recorded
      d.temp = m(:,7).';       % -1 when not recorded
      d.n    = numel (d.age);

    otherwise
      error ("load_synthea:unknown", ...
             "Unknown extract '%s' (use 'stays' or 'baselines').", what);
  end

  cache.(key) = d;
end

% ---------------------------------------------------------------------------

function m = read_table (file)
  if (exist (file, "file") ~= 2)
    error ("load_synthea:missing", ...
           ["Synthea extract not found: %s\n" ...
            "Regenerate it with scripts/extract_synthea.mjs, or restore it " ...
            "from version control."], file);
  end
  m = dlmread (file, ",", 1, 0);   % skip the one header row
end
