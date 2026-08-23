function h = oc_hex (rgb)
  % OC_HEX  Convert a 1x3 RGB triple in [0,1] to a "#rrggbb" string.
  % Used to hand figure colors to the canvas so its HTML legend chips match
  % the rendered SVG exactly.
  v = round (max (0, min (1, rgb(:)')) * 255);
  h = sprintf ("#%02x%02x%02x", v(1), v(2), v(3));
end
