function r = pid_step (varargin)
  % PID_STEP  Closed-loop step response of a PID-controlled second-order plant.
  %
  %   r = pid_step ("kp", 2.0, "ki", 1.2, "kd", 0.25, "wn", 4, "zeta", 0.25)
  %
  % Plant:  G(s) = wn^2 / (s^2 + 2*zeta*wn*s + wn^2)
  % Simulated directly with a fixed-step RK-free state update (core Octave only,
  % no control package), which keeps the demo dependency-free and fast enough
  % to re-run on every slider drag in the canvas.

  p = parse_opts (varargin, struct ( ...
        "kp", 2.0, "ki", 1.2, "kd", 0.25, ...
        "wn", 4.0, "zeta", 0.25, ...
        "tfinal", 8.0, "dt", 1e-3, "setpoint", 1.0, ...
        "umax", 20));

  n = round (p.tfinal / p.dt);
  t = (0:n-1)' * p.dt;

  y = zeros (n, 1);   % plant output
  v = 0;              % plant output derivative
  ei = 0;             % integral of error
  eprev = p.setpoint; % previous error (for derivative)
  u = zeros (n, 1);

  for k = 1:n
    e = p.setpoint - y(max (k-1, 1)) * (k > 1);
    if k == 1
      e = p.setpoint;
    end

    de = (e - eprev) / p.dt;
    ei_trial = ei + e * p.dt;
    uk = p.kp*e + p.ki*ei_trial + p.kd*de;

    % Anti-windup: only accumulate the integral when the actuator isn't saturated.
    if abs (uk) <= p.umax
      ei = ei_trial;
    else
      uk = sign (uk) * p.umax;
    end

    ycur = y(max (k-1, 1)) * (k > 1);
    a = p.wn^2 * (uk - ycur) - 2*p.zeta*p.wn*v;
    v = v + a * p.dt;
    y(k) = ycur + v * p.dt;

    u(k) = uk;
    eprev = e;
  end

  r.t = t;
  r.y = y;
  r.u = u;
  r.setpoint = p.setpoint;
  r.gains = struct ("kp", p.kp, "ki", p.ki, "kd", p.kd);
  r.plant = struct ("wn", p.wn, "zeta", p.zeta);
  r.dt = p.dt;
end
