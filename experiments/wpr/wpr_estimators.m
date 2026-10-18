function E = wpr_estimators(D, p, w)
%WPR_ESTIMATORS Run E1-E6 and E0-P2 on the recorded data of one WP-R run.
%   E = WPR_ESTIMATORS(D, p, w), D = WPR_SIMULATE(p, w, seed). Definitions in
%   analysis/decision_criterion_wpr.md. Every estimator sees D.gyro, D.am, D.gnss
%   and D.z0 only (never D.xt). E.(name) for name in E0, E1, E2, E3, E4, E5, E6,
%   E0P2, with
%     x (n x nl), Ppp (2 x 2 x nl)   current estimate on the log grid (after any
%                                    retrodiction run at that time)
%     past{i} (2 x m)                best estimate of the past positions on the log
%                                    grid over [t_loss, t_eval(i)] (smoothed for
%                                    E1, E2, E3, E5 after the run at t_eval(i))
%     time                           filter time [s], smoother time [s], number of
%                                    smoother runs, steps filtered
%     t_trig                         trigger time after t_loss [s] (E2, E3; NaN: none)
%     e1_diff                        E1 only: max |current E1 - E0| over the eval times
%     iter, runs_t                   E2, E3, E5: Gauss-Newton iterations and time
%                                    after t_loss of each smoother run
em = D.em;
ix = wpr_index();
k_loss = D.k_loss;
nk = D.nk;
nl = numel(D.t);
kl = k_loss + w.t_eval/p.sim.dt_filter;     % eval steps
jl_eval = kl/D.n_log + 1;                    % eval log columns
jl_loss = k_loss/D.n_log + 1;

% --- E0 (in the loop, from D) ----------------------------------------------------
E.E0.x = D.e0.x;
E.E0.Ppp = D.e0.Ppp;
E.E0.past = filtered_past(D.e0.x, jl_loss, jl_eval);
E.E0.time = struct('filter', D.e0.time, 'smoother', 0, 'runs', 0, 'steps', nk);
E.E0.t_trig = NaN;

% --- E1: RTS on the stored E0 quantities ---------------------------------------
E.E1 = E.E0;
E.E1.past = cell(1, numel(kl));
t1 = 0;
dmax = 0;
for i = 1:numel(kl)
    n = kl(i) - k_loss + 1;
    t0 = tic;
    Xs = wpr_rts(D.e0.Xf, D.e0.Xp, D.e0.Pf, D.e0.Pp, D.gyro(:, k_loss + 1:kl(i)), em, n);
    t1 = t1 + toc(t0);
    E.E1.past{i} = Xs(1:2, 1:D.n_log:n);
    dmax = max(dmax, max(abs(Xs(:, n) - D.e0.x(:, jl_eval(i)))));
end
E.E1.time.smoother = t1;
E.E1.time.runs = numel(kl);
E.E1.e1_diff = dmax;
E.E1.runs_t = w.t_eval;

% --- E2, E5: E0 until their first run, then their own filter --------------------
chk = jl_loss + round(w.trigger_dt/w.log_dt):round(w.trigger_dt/w.log_dt):nl;
jt = chk(find(sqrt(D.e0.trPba(chk)) <= w.gamma_off, 1, 'first'));
o2 = struct('mode', 'passes', 'passes', w.e2_passes);
if isempty(jt)
    E.E2 = E.E0;
    E.E2.iter = zeros(1, 0);
    E.E2.runs_t = zeros(1, 0);
else
    kt = (jt - 1)*D.n_log;
    runs = unique([kt, kl(kl >= kt)]);
    E.E2 = own_filter(D, em, w, kt, runs, o2, jl_eval);
    E.E2.t_trig = kt*p.sim.dt_filter - p.outage.t_loss;
end
o5 = struct('mode', 'converge', 'max_iter', w.e5_max_iter, 'tol', w.e5_tol, ...
    'max_halving', w.e5_max_halving);
runs5 = k_loss + round(w.e5_every/p.sim.dt_filter)*(1:floor((nk - k_loss)/round(w.e5_every/p.sim.dt_filter)));
E.E5 = own_filter(D, em, w, runs5(1), runs5, o5, jl_eval);
E.E5.t_trig = NaN;

% --- E3: Schmidt on b_a before the trigger ------------------------------------
E.E3 = e3_filter(D, em, w, o2, kl, jl_eval, jl_loss);

% --- E4 IEKF, E6 UKF, E0-P2 ------------------------------------------------------
E.E4 = plain_filter(D, em, w, 'iekf', jl_loss, jl_eval);
E.E6 = plain_filter(D, em, w, 'ukf', jl_loss, jl_eval);
E.E0P2 = plain_filter(D, em, w, 'p2', jl_loss, jl_eval);
end

% =================================================================================
function past = filtered_past(x, jl_loss, jl_eval)
past = cell(1, numel(jl_eval));
for i = 1:numel(jl_eval)
    past{i} = x(1:2, jl_loss:jl_eval(i));
end
end

function [z_g] = gnss_at(D, k)
z_g = [];
if ~isnan(D.gnss(1, k))
    z_g = D.gnss(:, k);
end
end

function R = own_filter(D, em, w, k_start, runs, opt, jl_eval)
% EKF from E0's filtered state at k_start; at each step in runs: smoother on
% [t_loss, t_k] (prior: E0 at t_loss), current state and covariance replaced.
ix = wpr_index();
k_loss = D.k_loss;
nk = D.nk;
nl = numel(D.t);
R.x = D.e0.x;
R.Ppp = D.e0.Ppp;
Xw = D.e0.Xf;                        % own path from t_loss (filtered, then smoothed)
j0 = k_start - k_loss + 1;
x = D.e0.Xf(:, j0);
P = D.e0.Pf(:, :, j0);
R.past = cell(1, numel(jl_eval));
smoothed_at = false(1, numel(jl_eval));
R.iter = zeros(1, 0);
R.runs_t = zeros(1, 0);
t_f = 0;
t_s = 0;
nr = 0;
for k = k_start:nk
    if k > k_start
        t0 = tic;
        [x, P] = wpr_ekf_step(x, P, D.gyro(:, k), D.am(:, k), gnss_at(D, k), em);
        t_f = t_f + toc(t0);
        Xw(:, k - k_loss + 1) = x;
    end
    if any(runs == k)
        j = k - k_loss + 1;
        [Xs, P, info] = wpr_gn_smoother(D.e0.x_loss, D.e0.P_loss, Xw(:, 1:j), ...
            D.gyro(:, k_loss + 1:k), D.am(:, k_loss + 1:k), em, opt);
        t_s = t_s + info.time;
        nr = nr + 1;
        R.iter(end + 1) = info.iter;
        R.runs_t(end + 1) = (k - k_loss)*em.dt;
        Xw(:, 1:j) = Xs;
        x = Xs(:, j);
        ie = find(k == (jl_eval - 1)*D.n_log);
        if ~isempty(ie)
            R.past{ie} = Xs(1:2, 1:D.n_log:j);
            smoothed_at(ie) = true;
        end
    end
    if mod(k, D.n_log) == 0
        jl = k/D.n_log + 1;
        R.x(:, jl) = x;
        R.Ppp(:, :, jl) = P(ix.p, ix.p);
    end
end
for i = find(~smoothed_at)
    R.past{i} = Xw(1:2, 1:D.n_log:(jl_eval(i) - 1)*D.n_log - k_loss + 1);
end
R.time = struct('filter', D.e0.time*(k_start/nk) + t_f, 'smoother', t_s, 'runs', nr, 'steps', nk);
end

function R = e3_filter(D, em, w, opt, kl, jl_eval, jl_loss)
% E3: E0 with zero gain on b_a until the trigger; shadow covariance from t_loss
% with the b_a gain on; at the trigger and at the eval times after it the
% smoother on [t_loss, t_k] with E3's prior at t_loss.
ix = wpr_index();
k_loss = D.k_loss;
nk = D.nk;
nl = numel(D.t);
[x, P] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
R.x = zeros(ix.n, nl);
R.Ppp = zeros(2, 2, nl);
R.x(:, 1) = x;
R.Ppp(:, :, 1) = P(ix.p, ix.p);
Xw = zeros(ix.n, nk - k_loss + 1);
cons = ix.ba;
trig = false;
R.t_trig = NaN;
R.past = cell(1, numel(jl_eval));
smoothed_at = false(1, numel(jl_eval));
chk_every = round(w.trigger_dt/(D.t(2) - D.t(1)))*D.n_log;
R.iter = zeros(1, 0);
R.runs_t = zeros(1, 0);
t_f = 0;
t_s = 0;
nr = 0;
for k = 1:nk
    t0 = tic;
    if k <= k_loss || trig
        [x, P] = wpr_ekf_step(x, P, D.gyro(:, k), D.am(:, k), gnss_at(D, k), em, cons);
    else
        % E3 and its shadow share the linearization at E3's estimate
        Phi = wpr_jac(x, D.gyro(:, k), em);
        Ps = Phi*Ps*Phi.' + em.Qd;
        [x, P] = wpr_ekf_step(x, P, D.gyro(:, k), D.am(:, k), [], em, cons);
        [~, H, Rm] = wpr_meas(x, em, 'accmag');
        PHt = Ps*H.';
        K = PHt/(H*PHt + Rm);
        IKH = eye(ix.n) - K*H;
        Ps = IKH*Ps*IKH.' + K*Rm*K.';
        Ps = (Ps + Ps.')/2;
    end
    t_f = t_f + toc(t0);
    if k == k_loss
        x_loss = x;
        P_loss = P;
        Ps = P;
    end
    if k >= k_loss
        Xw(:, k - k_loss + 1) = x;
    end
    run = false;
    if ~trig && k > k_loss && mod(k - k_loss, chk_every) == 0 && sqrt(trace(Ps(ix.ba, ix.ba))) <= w.gamma_off
        trig = true;
        cons = [];
        R.t_trig = (k - k_loss)*em.dt;
        run = true;
    elseif trig && any(kl == k)
        run = true;
    end
    if run
        j = k - k_loss + 1;
        [Xs, P, info] = wpr_gn_smoother(x_loss, P_loss, Xw(:, 1:j), ...
            D.gyro(:, k_loss + 1:k), D.am(:, k_loss + 1:k), em, opt);
        t_s = t_s + info.time;
        nr = nr + 1;
        R.iter(end + 1) = info.iter;
        R.runs_t(end + 1) = (k - k_loss)*em.dt;
        Xw(:, 1:j) = Xs;
        x = Xs(:, j);
        ie = find(k == (jl_eval - 1)*D.n_log);
        if ~isempty(ie)
            R.past{ie} = Xs(1:2, 1:D.n_log:j);
            smoothed_at(ie) = true;
        end
    end
    if mod(k, D.n_log) == 0
        jl = k/D.n_log + 1;
        R.x(:, jl) = x;
        R.Ppp(:, :, jl) = P(ix.p, ix.p);
    end
end
for i = find(~smoothed_at)
    R.past{i} = R.x(1:2, jl_loss:jl_eval(i));
end
R.time = struct('filter', t_f, 'smoother', t_s, 'runs', nr, 'steps', nk);
end

function R = plain_filter(D, em, w, kind, jl_loss, jl_eval)
% E4 (IEKF), E6 (UKF), E0-P2 (Phase 2 18-state EKF, G1 gyro bias) over the whole run.
ix = wpr_index();
nk = D.nk;
nl = numel(D.t);
switch kind
    case 'p2'
        e18 = em.em18;
        [x, P] = p2d_ekf_init(D.z0{1}, D.z0{2}, D.z0{3}, e18);
    otherwise
        [x, P] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
end
if strcmp(kind, 'iekf')
    T = eye(ix.n);
    for i = 1:numel(ix.world)
        u = ix.world{i};
        T(u, ix.psi) = [x(u(2)); -x(u(1))];
    end
    P = T*P*T.';
end
n = numel(x);
R.x = zeros(n, nl);
R.Ppp = zeros(2, 2, nl);
R.x(:, 1) = x;
R.Ppp(:, :, 1) = P(1:2, 1:2);
t_f = 0;
for k = 1:nk
    zg = gnss_at(D, k);
    t0 = tic;
    switch kind
        case 'iekf'
            [x, P] = wpr_iekf_step(x, P, D.gyro(:, k), D.am(:, k), zg, em);
        case 'ukf'
            [x, P] = wpr_ukf_step(x, P, D.gyro(:, k), D.am(:, k), zg, em, w.ukf);
        case 'p2'
            [x, P] = p2d_ekf_predict(x, P, D.gyro(:, k), e18);
            [h, H, Rm] = p2d_ekf_meas(x, e18, 'accmag');
            [x, P] = ekf_update(x, P, [D.am(1:2, k) - h(1:2); wrap_pi(D.am(3, k) - h(3))], H, Rm);
            if ~isempty(zg)
                [h, H, Rm] = p2d_ekf_meas(x, e18, 'gnss');
                [x, P] = ekf_update(x, P, zg - h, H, Rm);
            end
    end
    t_f = t_f + toc(t0);
    if mod(k, D.n_log) == 0
        jl = k/D.n_log + 1;
        R.x(:, jl) = x;
        if strcmp(kind, 'iekf')
            Pe = wpr_iekf_cov(x, P);
        else
            Pe = P;
        end
        R.Ppp(:, :, jl) = Pe(1:2, 1:2);
    end
end
R.past = filtered_past(R.x, jl_loss, jl_eval);
R.time = struct('filter', t_f, 'smoother', 0, 'runs', 0, 'steps', nk);
R.t_trig = NaN;
end
