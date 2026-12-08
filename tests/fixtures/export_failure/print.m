function print (varargin)
  global OC_PRINT_FAILURES OC_PRINT_CALLS;
  OC_PRINT_CALLS = OC_PRINT_CALLS + 1;
  if (~isempty (OC_PRINT_FAILURES))
    message = OC_PRINT_FAILURES{1};
    OC_PRINT_FAILURES(1) = [];
    error ("test:export", "%s", message);
  end
end
