function X = quad_step(X, T, tau, wind, qp, g, dt)
%QUAD_STEP Propagate the true rigid-body state over one step.
%   X has fields p, v (world), R (body to world) and omega (body rates).
%   Thrust T and torque tau are held constant over the step, as is the wind.
%   Rotational dynamics use RK4; attitude uses the exponential map with the
%   mid-step rate; translation uses Heun's method.

J = qp.J;
om0 = X.omega;
k1 = rot_dyn(om0, tau, J);
k2 = rot_dyn(om0 + 0.5*dt*k1, tau, J);
k3 = rot_dyn(om0 + 0.5*dt*k2, tau, J);
k4 = rot_dyn(om0 + dt*k3, tau, J);
om1 = om0 + dt/6*(k1 + 2*k2 + 2*k3 + k4);
R1 = orthonormalize(X.R*expm_so3(0.5*(om0 + om1)*dt));

a0 = quad_accel(X.R, X.v, T, wind, qp, g);
a1 = quad_accel(R1, X.v + a0*dt, T, wind, qp, g);
v1 = X.v + 0.5*(a0 + a1)*dt;

X.p = X.p + 0.5*(X.v + v1)*dt;
X.v = v1;
X.R = R1;
X.omega = om1;
end

function om_dot = rot_dyn(om, tau, J)
om_dot = J\(tau - cross(om, J*om));
end
