% OC_MAIN  Non-interactive entry point used by the Copilot canvas extension.
%
% Invoked as:
%   octave-cli --no-gui --norc --quiet oc_main.m
% with the request supplied through environment variables so nothing the user
% types is ever interpolated into an Octave command string:
%
%   OC_SCENARIO    "filter" | "pid"
%   OC_PARAMS  JSON object of parameters
%   OC_OUTDIR  directory to write figures into
%   OC_THEME   "dark" | "light"
%
% Prints exactly one framed line to stdout so the extension can pick the
% payload out of any surrounding Octave chatter:
%   <<<OC_JSON>>>{...}<<<END>>>

1;   % force script (not function file) interpretation

function v = oc_getenv (name, fallback)
  v = getenv (name);
  if isempty (v)
    v = fallback;
  end
end

addpath (fileparts (mfilename ("fullpath")));

OC_SCENARIO   = oc_getenv ("OC_SCENARIO", "filter");
oc_outdir = oc_getenv ("OC_OUTDIR", tempdir ());
oc_theme_ = oc_getenv ("OC_THEME", "dark");
oc_raw    = oc_getenv ("OC_PARAMS", "{}");

try
  oc_params = jsondecode (oc_raw);
catch
  oc_params = struct ();
end
if ~isstruct (oc_params)
  oc_params = struct ();
end

try
  oc_t0 = tic;
  oc_out = run_scenario (OC_SCENARIO, oc_params, oc_outdir, oc_theme_);
  oc_out.elapsed_s = toc (oc_t0);
  oc_out.ok = true;
catch oc_err
  oc_out = struct ("ok", false, "scenario", OC_SCENARIO, ...
                   "error", oc_err.message, ...
                   "identifier", oc_err.identifier);
end

printf ("<<<OC_JSON>>>%s<<<END>>>\n", jsonencode (oc_out));
fflush (stdout);
