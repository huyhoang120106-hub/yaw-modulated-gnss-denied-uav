function [x, P, A] = akf_ekf_step(x, P, gyro, acc, zm, zg, em, o, A)
%AKF_EKF_STEP One step of E0-std (WPS_EKF_STEP_AUG, same model and Jacobians, heading magnetometer,
%   flight) with a published noise-adaptive block (stage G3e, analysis/staged/env/G3e_criteria.md;
%   sources read in LIT_competitors.md). The block adapts the noise of the two measurement groups,
%   the accelerometer / heading rows (every step, "am") and the GNSS position (at fixes, "g"), or
%   the process noise, from the filter's own innovations. A = AKF_INIT(mode, ...) holds its state.
%     A.mode 'iaer'  innovation-based adaptive estimation, R only (Mohamed & Schwarz, J. Geodesy 73
%                    (1999) 193-203; Mohamed, dissertation Univ. Calgary 1999, UCGE 20127, eq. 4.17,
%                    4.24): per group, R = diag( mean over the last N epochs of r r' ) + diag(H P+ H'),
%                    r = z - h(x+) the residual (linearised: innovation - H dx), applied from the
%                    next epoch of that group once N epochs are in the window (before: the default R)
%            'iaeq'  IAE, Q only (thesis eq. 4.35, the simplified form; ch. 9: "safe to always use
%                    Q-only"): Q = diag( mean over the last N steps of dx dx' ), dx = x+ - x- the
%                    step's total correction, applied from the next step once N steps are in the
%                    window (before: the default Q)
%            'vb'    variational Bayesian adaptive KF (Sarkka & Nummenmaa, IEEE TAC 54 (2009)
%                    596-600, Algorithm 1; EKF form, Sarkka & Hartikainen, arXiv 1302.0681 (2013)):
%                    per group, diagonal inverse-gamma variances (alpha, beta); per epoch of the group
%                    alpha = 1/2 + rho alpha, beta- = rho beta, then A.n_iter fixed-point iterations of
%                    { R = diag(beta / alpha); KF update from (x-, P-) with R; beta = beta- +
%                    (r.^2 + diag(H P H'))/2 }, r the linearised residual at the new estimate
%   The consider mask o.keep applies as in E0 (Joseph form). Nothing here reads the truth.
dt = em.dt;
g = em.g;
m = em.m;
dm = em.drag;
keep = [];
if isfield(o, 'keep')
    keep = o.keep;
end
% --- prediction (as WPS_EKF_STEP_AUG) -----------------------------------------------------------
r = gyro(3) - x(12);
c2 = x(20:21);
wxy = gyro(1:2) - c2*r - x(10:11);
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
D2k = dm.D2.*[x(22), x(23)];
D1k = dm.D1.*[x(22), x(23)];
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + D1k*vr + nv*(D2k*vr));
if nv > em.jac_floor
    Aj = -(D1k + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    Aj = -D1k;
end
M = R*Aj*R.'/m;
RS = [R(:, 2), -R(:, 1)];
Phi = o.Phi0;
Phi(3:4, 3:4) = o.I2 + M*dt;
Phi(3:4, 7) = (R*([-fd(2); fd(1)] - Aj*[-vr(2); vr(1)])/m)*dt;
Phi(3:4, 13:16) = [-M, -M]*dt;
Phi(3:4, 22:23) = (R*(-(dm.D1 + nv*dm.D2).*[vr(1), vr(2)])/m)*dt;
Phi(5:6, 7) = (-R*wxy)*dt;
Phi(5:6, 10:12) = [-RS, RS*c2]*dt;
Phi(5:6, 20:21) = (-RS*r)*dt;
Phi(5:6, o.ix_sg) = -[RS(:, 1)*wxy(1), RS(:, 1)*wxy(2), RS(:, 2)*wxy(1), RS(:, 2)*wxy(2)]*dt;
Phi(7, 12) = (-(1 - x(19)))*dt;
Phi(7, 19) = (-r)*dt;
Qv = 0;
if isfield(o, 'sd') && o.sd
    [ac, Phi, Qv] = ekf_sd_predict(x, Phi, acc, R, dt, g, o);   % stage B2: strapdown velocity (as the base)
else
    ac = g*x(5:6) + R*fd/m;
end
x(1:2) = x(1:2) + dt*x(3:4) + (0.5*dt^2)*ac;
x(3:4) = x(3:4) + dt*ac;
x(5:6) = x(5:6) + dt*[-cp*wxy(2) - sn*wxy(1); -sn*wxy(2) + cp*wxy(1)];
x(7) = x(7) + dt*(1 - x(19))*r;
x(15:16) = em.gust_a*x(15:16);
x(17:18) = em.beta_a*x(17:18);
x(o.ix_ea) = o.ea_a*x(o.ix_ea);
Qd = o.Qd;
if strcmp(A.mode, 'iaeq') && A.q.n >= A.q.N
    Qd = diag(A.q.s/A.q.N);         % thesis eq. 4.35 (diagonal case)
end
P = Phi*P*Phi.' + Qd + Qv;
P = (P + P.')/2;
xm = x;                             % prior of the step (for the Q-only correction dx)
% --- accelerometer and heading rows (as WPS_EKF_STEP_AUG, o.mag3 false) --------------------------
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
D2k = dm.D2.*[x(22), x(23)];
D1k = dm.D1.*[x(22), x(23)];
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + D1k*vr + nv*(D2k*vr));
if nv > em.jac_floor
    Aj = -(D1k + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    Aj = -D1k;
end
G = Aj*R.'/m;
H = o.Ham0;
H(1:2, [3 4 7 13 14 15 16 22 23]) = [G, -Aj*[-vr(2); vr(1)]/m, -G, -G, -(dm.D1 + nv*dm.D2).*[vr(1), vr(2)]/m];
fm = fd/m;
H(1:2, o.ix_sa) = [fm(1), fm(2), 0, 0; 0, 0, fm(1), fm(2)];
res = [acc - (fd/m + x(8:9) + x(o.ix_ea)); wrap_pi(zm - x(7))];
[x, P, A.am] = group_update(x, P, res, H, o.Ram, o.I23, keep, A.mode, A.am, A.n_iter);
% --- GNSS position --------------------------------------------------------------------------------
if ~isempty(zg)
    rg = zg - x(1:2) - x(17:18);
    [x, P, A.g] = group_update(x, P, rg, o.Hg, em.R_gnss, o.I23, keep, A.mode, A.g, A.n_iter);
end
if strcmp(A.mode, 'iaeq')
    A.q = win_push(A.q, (x - xm).^2);
end
end

function [x, P, B] = group_update(x, P, res, H, R0, I, keep, mode, B, n_iter)
% One measurement group's update with its adaptive block B.
switch mode
    case 'iaer'
        Rm = R0;
        if B.n >= B.N
            Rm = diag(B.R);
        end
        xp = x;
        [x, P] = kf_update(x, P, res, H, Rm, I, keep);
        rr = res - H*(x - xp);      % residual r = z - h(x+), linearised (eq. 4.17)
        B = win_push(B, rr.^2);
        if B.n >= B.N
            B.R = B.s/B.N + diag(H*P*H.');   % eq. 4.24, diagonal case
        end
    case 'iaeq'
        [x, P] = kf_update(x, P, res, H, R0, I, keep);
    case 'vb'
        al = 0.5 + B.rho*B.al;      % Algorithm 1: predicted alpha, beta (eq. 8), then alpha update
        bm = B.rho*B.be;
        be = bm;
        xm = x;
        Pm = P;
        for it = 1:n_iter
            [x, P] = kf_update(xm, Pm, res, H, diag(be./al), I, keep);
            rr = res - H*(x - xm);  % y - h(m), linearised at the prior (EKF form)
            be = bm + (rr.^2 + diag(H*P*H.'))/2;
        end
        B.al = al;
        B.be = be;
    otherwise
        error('akf_ekf_step:mode', 'unknown mode %s', mode);
end
end

function B = win_push(B, v)
% Moving window of the last B.N column vectors (circular buffer, running sum; exact re-sum at each wrap).
B.i = mod(B.i, B.N) + 1;
B.s = B.s - B.buf(:, B.i) + v;
B.buf(:, B.i) = v;
B.n = B.n + 1;
if B.i == B.N
    B.s = sum(B.buf, 2);
end
end

function [x, P] = kf_update(x, P, r, H, Rm, I, keep)
% Kalman update in Joseph form (as WPS_EKF_STEP_AUG); keep: consider-state mask or [].
PHt = P*H.';
K = PHt/(H*PHt + Rm);
if ~isempty(keep)
    K = K.*keep;
end
x = x + K*r;
IKH = I - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
