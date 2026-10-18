function est = eskf_propagate(est, omega_m, acc_m, dt)
%ESKF_PROPAGATE Strapdown propagation of the nominal state and covariance.
x = est.x;
F = eskf_transition(x, omega_m, acc_m, dt);
a = x.R*(acc_m - x.ba) + [0; 0; -est.g];
x.p = x.p + x.v*dt + 0.5*a*dt^2;
x.v = x.v + a*dt;
x.R = orthonormalize(x.R*expm_so3((omega_m - x.bg)*dt));
est.x = x;
est.P = F*est.P*F' + est.Qd;
end
