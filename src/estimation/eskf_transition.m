function F = eskf_transition(x, omega_m, acc_m, dt)
%ESKF_TRANSITION Error-state transition matrix over one IMU step.
%   Continuous error dynamics (body-frame attitude error):
%     dp'  = dv
%     dv'  = -R*[a_m - ba]x*dth - R*dba
%     dth' = -[w_m - bg]x*dth - dbg
%     dbg' = dba' = dw' = 0  (+ random walks)
ix = eskf_index();
f = acc_m - x.ba;
om = omega_m - x.bg;
F = eye(ix.n);
F(ix.p, ix.v) = eye(3)*dt;
F(ix.v, ix.th) = -x.R*skew(f)*dt;
F(ix.v, ix.ba) = -x.R*dt;
F(ix.th, ix.th) = expm_so3(om*dt)';
F(ix.th, ix.bg) = -eye(3)*dt;
end
