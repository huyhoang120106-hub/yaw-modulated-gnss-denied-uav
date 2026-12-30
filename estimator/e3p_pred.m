function [x, P, A] = e3p_pred(x, P, dang, dvel, dt, em)
%E3P_PRED One filter-step prediction of e3p (E0P_spec.md Section 4): strapdown state prediction from the bias-corrected delta angle
%   and delta velocity, and the covariance P <- A P A' + G diag(sigma_a^2 x3, sigma_g^2 x3) G' plus the diagonal random walks of
%   the biases and the magnetic field. The wind noise (needs the wind flag and the climb rate) is added by E3P_STEP.
%   [x, P, A] = E3P_PRED(x, P, dang, dvel, dt, em): dang (rad), dvel (m/s) over dt (3 x 1, body); A = the error-state transition
%   (23 x 23). Error definition: left-multiplied attitude error (E3P_INDEX).
ix = em.ix;
R = quat2rot_hamilton(x(ix.nq));
dac = dang(:) - x(ix.nbg)*dt;
dvc = dvel(:) - x(ix.nba)*dt;
vinc = R*dvc;
q = e3p_qmul(x(ix.nq), e3p_qexp(dac));
vn = x(ix.nv) + vinc + [0; 0; em.g]*dt;
x(ix.np) = x(ix.np) + (x(ix.nv) + vn)*dt/2;
x(ix.nv) = vn;
x(ix.nq) = q/norm(q);
A = eye(ix.n);
A(ix.th, ix.bg) = -R*dt;
A(ix.v, ix.th) = -skew(vinc);
A(ix.v, ix.ba) = -R*dt;
A(ix.p, ix.v) = eye(3)*dt;
A(ix.p, ix.th) = A(ix.v, ix.th)*dt/2;
A(ix.p, ix.ba) = A(ix.v, ix.ba)*dt/2;
G = zeros(ix.n, 6);
G(ix.v, 1:3) = -R*dt;
G(ix.p, 1:3) = -R*dt^2/2;
G(ix.th, 4:6) = -R*dt;
Pn = A*P*A.' + G*blkdiag(em.acc_noise^2*eye(3), em.gyr_noise^2*eye(3))*G.';
d = zeros(ix.n, 1);
d(ix.bg) = (dt*em.gyr_b_noise)^2;
d(ix.ba) = (dt*em.acc_b_noise)^2;
d(ix.mi) = (dt*em.mag_e_noise)^2;
d(ix.mb) = (dt*em.mag_b_noise)^2;
P = Pn + diag(d);
P = (P + P.')/2;
end

function S = skew(v)
S = [0, -v(3), v(2); v(3), 0, -v(1); -v(2), v(1), 0];
end
