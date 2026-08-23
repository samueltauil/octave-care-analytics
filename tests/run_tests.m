% RUN_TESTS  Dependency-free test suite for the Octave library.
%
%   octave-cli --no-gui --norc --quiet tests/run_tests.m
%
% Exits non-zero on failure so CI can gate on it. Uses plain assertions
% instead of a framework so it runs on a bare `apt install octave`.

1;

function ok = check (name, cond, detail)
  global PASSED FAILED;
  if nargin < 3, detail = ""; end
  if cond
    PASSED++;
    printf ("  ok   %s\n", name);
    ok = true;
  else
    FAILED++;
    printf ("  FAIL %s %s\n", name, detail);
    ok = false;
  end
end

function ok = check_near (name, actual, expected, tol)
  d = abs (actual - expected);
  ok = check (name, d <= tol, ...
              sprintf ("(got %.6g, expected %.6g +/- %.3g)", actual, expected, tol));
end

global PASSED FAILED;
PASSED = 0;
FAILED = 0;

here = fileparts (mfilename ("fullpath"));
addpath (fullfile (here, "..", "src"));

printf ("\nparse_opts\n");
p = parse_opts ({"fs", 500}, struct ("fs", 1000, "fc", 25));
check ("overrides a value", p.fs == 500);
check ("keeps defaults", p.fc == 25);
err = "";
try
  parse_opts ({"nope", 1}, struct ("fs", 1));
catch e
  err = e.identifier;
end
check ("rejects unknown options", strcmp (err, "parse_opts:unknown"), err);

printf ("\ngen_signal\n");
s = gen_signal ("fs", 1000, "duration", 1.0, "seed", 7);
check ("returns fs samples", numel (s.x) == 1000);
check ("is reproducible", isequal (s.x, gen_signal ("fs", 1000, "duration", 1.0, "seed", 7).x));
check ("noise actually added", ~isequal (s.x, s.clean));
check ("target is the lowest tone", max (abs (s.target)) > 0);

printf ("\ndesign_lowpass\n");
f = design_lowpass ("fs", 1000, "fc", 25, "order", 64);
check ("odd tap count (linear phase)", mod (f.taps, 2) == 1);
check_near ("unity DC gain", sum (f.b), 1.0, 1e-12);
check ("symmetric impulse response", max (abs (f.b - fliplr (f.b))) < 1e-12);
err = "";
try
  design_lowpass ("fs", 1000, "fc", 600);
catch e
  err = e.identifier;
end
check ("rejects cutoff above Nyquist", strcmp (err, "design_lowpass:fc"), err);
err = "";
try
  design_lowpass ("window", "banana");
catch e
  err = e.identifier;
end
check ("rejects unknown window", strcmp (err, "design_lowpass:window"), err);

printf ("\nfilter_response\n");
r = filter_response (f);
check_near ("0 dB at DC", r.db(1), 0, 1e-6);
check ("monotonic-ish rolloff past cutoff", ...
       interp1 (r.freq, r.db, 100) < interp1 (r.freq, r.db, 25));
check ("frequency axis stops at Nyquist", abs (r.freq(end) - 500) < 1);

printf ("\napply_filter / analyze_filter\n");
y = apply_filter (f, s.x);
check ("length preserved", numel (y) == numel (s.x));
m = analyze_filter (f, s);
check ("improves SNR", m.snr_gain_db > 3, sprintf ("(gain %.2f dB)", m.snr_gain_db));
check ("rejects mains hum", m.hum_atten_db > 20, sprintf ("(%.1f dB)", m.hum_atten_db));
check ("-3 dB point below cutoff", m.f3db_hz > 0 && m.f3db_hz <= f.fc);

sharp = analyze_filter (design_lowpass ("fs", 1000, "fc", 25, "order", 128), s);
check ("higher order -> more stopband attenuation", ...
       sharp.stopband_atten_db >= m.stopband_atten_db - 1e-9);

printf ("\npid_step / analyze_step\n");
lo = pid_step ("kp", 6, "ki", 3, "kd", 0.05, "tfinal", 6);
mlo = analyze_step (lo);
check ("underdamped gains overshoot", mlo.overshoot_pct > 10, ...
       sprintf ("(%.1f%%)", mlo.overshoot_pct));
hi = pid_step ("kp", 6, "ki", 3, "kd", 0.8, "tfinal", 6);
mhi = analyze_step (hi);
check ("more derivative gain damps overshoot", mhi.overshoot_pct < mlo.overshoot_pct, ...
       sprintf ("(%.1f%% vs %.1f%%)", mhi.overshoot_pct, mlo.overshoot_pct));
check ("integral action kills steady-state error", abs (mhi.steady_state_error) < 0.05, ...
       sprintf ("(%.4f)", mhi.steady_state_error));
check ("control effort is saturated by umax", ...
       max (abs (pid_step ("kp", 500, "umax", 5).u)) <= 5 + 1e-9);
check ("rise time is positive and finite", mlo.rise_time_s > 0 && isfinite (mlo.rise_time_s));

printf ("\noc_theme / oc_hex\n");
check ("dark and light differ", ~isequal (oc_theme ("dark").bg, oc_theme ("light").bg));
check ("palette is 6x3", isequal (size (oc_theme ().palette), [6 3]));
check ("hex conversion", strcmp (oc_hex ([1 0 0]), "#ff0000"), oc_hex ([1 0 0]));

printf ("\nrun_demo (headless rendering)\n");
outdir = fullfile (tempdir (), sprintf ("oc_tests_%d", int32 (rand () * 1e6)));
ok_filter = false;
try
  o = run_demo ("filter", struct ("fc", 30), outdir, "dark");
  ok_filter = ~isempty (o.figures) && exist (o.figures{1}, "file") == 2;
catch e
  printf ("       (%s)\n", e.message);
end
check ("filter demo exports a figure", ok_filter);

ok_pid = false;
try
  o2 = run_demo ("pid", struct ("kp", 4), outdir, "light");
  ok_pid = ~isempty (o2.figures) && numel (o2.metrics) >= 4;
catch e
  printf ("       (%s)\n", e.message);
end
check ("pid demo exports figure + metrics", ok_pid);

err = "";
try
  run_demo ("nope", struct (), outdir);
catch e
  err = e.identifier;
end
check ("unknown demo is rejected", strcmp (err, "run_demo:unknown"), err);

if exist (outdir, "dir")
  confirm_recursive_rmdir (false, "local");
  rmdir (outdir, "s");
end

printf ("\n----------------------------------------\n");
printf ("%d passed, %d failed\n\n", PASSED, FAILED);
if FAILED > 0
  exit (1);
end
exit (0);
