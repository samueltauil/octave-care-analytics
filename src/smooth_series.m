function y = smooth_series (x, win)
  % SMOOTH_SERIES  Trailing moving average over `win` samples.
  %
  %   y = smooth_series (score, 6)
  %
  % Trailing, not centred, on purpose: a bedside monitor cannot see the
  % future. A centred window would let the detector react to a rise before it
  % happened and would make early warning look better than it is.
  %
  % This is also the whole tradeoff in the monitoring scenario. A longer window
  % suppresses artefacts and false alerts, and delays every real detection by
  % roughly half the window.

  win = max (1, round (win));
  n = numel (x);
  y = zeros (1, n);

  c = [0, cumsum(x(:).')];        % running sum -> O(n) regardless of window
  for i = 1:n
    a = max (1, i - win + 1);
    y(i) = (c(i+1) - c(a)) / (i - a + 1);
  end
end
