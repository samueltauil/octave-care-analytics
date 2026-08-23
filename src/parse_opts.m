function p = parse_opts (args, defaults)
  % PARSE_OPTS  Tiny name/value option parser used across the library.
  %
  %   p = parse_opts (varargin, struct ("fs", 1000, ...))

  p = defaults;
  if isempty (args)
    return;
  end
  if numel (args) == 1 && isstruct (args{1})
    given = args{1};
    keys = fieldnames (given);
    for k = 1:numel (keys)
      p.(keys{k}) = given.(keys{k});
    end
    return;
  end
  if mod (numel (args), 2) != 0
    error ("parse_opts:args", "Options must be given as name/value pairs.");
  end
  for k = 1:2:numel (args)
    name = args{k};
    if ~ischar (name)
      error ("parse_opts:args", "Option names must be strings.");
    end
    if ~isfield (p, name)
      error ("parse_opts:unknown", "Unknown option '%s'.", name);
    end
    p.(name) = args{k+1};
  end
end
