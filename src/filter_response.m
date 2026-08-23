function r = filter_response (f, npoints)
  % FILTER_RESPONSE  Magnitude response of an FIR filter via zero-padded FFT.
  %
  %   r = filter_response (filt)   % filt from design_lowpass
  %
  % Implemented with fft() alone so no signal package is needed.
  % Returns: freq (Hz), mag (linear), db (dB), and the filter itself.

  if nargin < 2 || isempty (npoints), npoints = 4096; end

  H = fft (f.b(:), 2 * npoints);
  H = H(1:npoints);

  r.freq = (0:npoints-1)' * (f.fs / 2) / npoints;
  r.mag  = abs (H);
  r.db   = 20 * log10 (max (r.mag, 1e-12));
  r.filt = f;
end
