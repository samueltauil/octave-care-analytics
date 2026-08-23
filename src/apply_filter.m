function y = apply_filter (f, x)
  % APPLY_FILTER  Filter a signal and compensate the linear-phase group delay.
  %
  %   y = apply_filter (filt, x)
  %
  % A linear-phase FIR delays the output by order/2 samples; we shift it back
  % so the filtered trace lines up with the original in the time-domain plot.

  x = x(:);
  y = filter (f.b, f.a, x);

  d = round (f.order / 2);
  if d > 0
    y = [y(d+1:end); zeros(d, 1)];
  end
end
