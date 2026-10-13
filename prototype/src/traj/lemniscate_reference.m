function ref = lemniscate_reference(t, tp)
%LEMNISCATE_REFERENCE Figure-eight reference with a smooth start.
%   ref = LEMNISCATE_REFERENCE(t, tp) returns position ref.p, velocity ref.v
%   and acceleration ref.a at time t, plus the heading of the path tangent
%   ref.psi_path and its rate ref.psi_path_dot. tp is P.traj.
%
%   Path (lemniscate of Gerono): f(s) = c + [a sin(w s); a/2 sin(2 w s); 0].
%   The path parameter s(t) holds still during the hover phase, then its rate
%   ramps from 0 to 1 with a half-cosine so velocity and acceleration are
%   continuous. The tangent heading is taken from df/ds, which never vanishes,
%   so it is defined during hover as well.

tau = t - tp.hover_time;
tr = tp.ramp_time;
if tau <= 0
    s = 0; sd = 0; sdd = 0;
elseif tau < tr
    s = 0.5*(tau - tr/pi*sin(pi*tau/tr));
    sd = 0.5*(1 - cos(pi*tau/tr));
    sdd = 0.5*pi/tr*sin(pi*tau/tr);
else
    s = tau - tr/2; sd = 1; sdd = 0;
end

w = 2*pi/tp.period;
a = tp.size;
f0 = [a*sin(w*s); 0.5*a*sin(2*w*s); 0];
f1 = [a*w*cos(w*s); a*w*cos(2*w*s); 0];
f2 = [-a*w^2*sin(w*s); -2*a*w^2*sin(2*w*s); 0];

ref.p = tp.center + f0;
ref.v = f1*sd;
ref.a = f2*sd^2 + f1*sdd;
ref.psi_path = atan2(f1(2), f1(1));
ref.psi_path_dot = (f1(1)*f2(2) - f1(2)*f2(1))/(f1(1)^2 + f1(2)^2)*sd;
end
