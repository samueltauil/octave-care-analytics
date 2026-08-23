% OC_SERVE  Long-lived Octave worker for the Copilot canvas.
%
%   octave-cli --no-gui --norc --quiet src/oc_serve.m
%   (with OC_MAILBOX pointing at a working directory)
%
% Protocol -- a file mailbox rather than stdin/stdout:
%
%   <mailbox>/req/<id>.json   written by the extension (atomically, via rename)
%   <mailbox>/res/<id>.json   written back by this worker (also via rename)
%   <mailbox>/ready           touched once the interpreter is warm
%
% Why not stdin? Octave's fgetl(stdin) does not observe data written to an
% anonymous pipe by a Node child process on Windows, so a stdin protocol works
% from a shell but silently hangs when driven by the extension. Files are
% boring, portable and easy to debug.
%
% Keeping the interpreter warm removes ~0.8 s of start-up plus the gnuplot
% warm-up from every run, which is what makes dragging a slider feel live.
% Requests are decoded as data only -- nothing is ever eval'd.

1;

addpath (fileparts (mfilename ("fullpath")));

oc_box = getenv ("OC_MAILBOX");
if (isempty (oc_box))
  error ("oc_serve: OC_MAILBOX is not set");
end
oc_reqdir = fullfile (oc_box, "req");
oc_resdir = fullfile (oc_box, "res");
for oc_d = {oc_reqdir, oc_resdir}
  if (~exist (oc_d{1}, "dir"))
    mkdir (oc_d{1});
  end
end

% Warm the graphics stack up front so the first user-visible run isn't the one
% that pays for gnuplot initialisation.
try
  oc_warm = new_figure (oc_theme ());
  plot (axes ("parent", oc_warm), [0 1], [0 1]);
  print (oc_warm, fullfile (oc_box, "warmup.svg"), "-dsvg");
  close (oc_warm);
catch
  % A failed warm-up is not fatal; real runs will report the error properly.
end

oc_fid = fopen (fullfile (oc_box, "ready"), "w");
fclose (oc_fid);

while (true)
  oc_pending = glob (fullfile (oc_reqdir, "*.json"));

  if (isempty (oc_pending))
    if (~exist (oc_box, "dir"))
      break;                      % the canvas closed and cleaned up
    end
    pause (0.03);
    continue;
  end

  oc_path = oc_pending{1};
  oc_id = "unknown";
  try
    oc_txt = fileread (oc_path);
    delete (oc_path);
    oc_req = jsondecode (oc_txt);
    if (isfield (oc_req, "id"))
      oc_id = oc_req.id;
    end

    oc_params = struct ();
    if (isfield (oc_req, "params") && isstruct (oc_req.params))
      oc_params = oc_req.params;
    end
    oc_outdir = oc_box;
    if (isfield (oc_req, "outdir"))
      oc_outdir = oc_req.outdir;
    end
    oc_thm = "dark";
    if (isfield (oc_req, "theme"))
      oc_thm = oc_req.theme;
    end
    if (isfield (oc_req, "formats"))
      setenv ("OC_FORMATS", oc_req.formats);
    else
      setenv ("OC_FORMATS", "svg");
    end

    oc_t0 = tic;
    oc_out = run_scenario (oc_req.scenario, oc_params, oc_outdir, oc_thm);
    oc_out.elapsed_s = toc (oc_t0);
    oc_out.ok = true;
  catch oc_err
    if (exist (oc_path, "file"))
      delete (oc_path);
    end
    oc_out = struct ("ok", false, ...
                     "error", oc_err.message, ...
                     "identifier", oc_err.identifier);
  end

  oc_out.id = oc_id;

  % Write then rename so the reader never sees a half-written file.
  oc_tmp = fullfile (oc_resdir, [oc_id ".part"]);
  oc_fid = fopen (oc_tmp, "w");
  fwrite (oc_fid, jsonencode (oc_out));
  fclose (oc_fid);
  movefile (oc_tmp, fullfile (oc_resdir, [oc_id ".json"]), "f");
end
