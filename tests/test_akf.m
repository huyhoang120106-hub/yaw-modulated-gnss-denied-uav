% TEST_AKF Script-based tests for AKF_EKF_STEP / AKF_INIT (stage G3e, the published noise-adaptive
% competitors IAE and VB-AKF on E0-std): (1) before its window is full IAE is exactly E0's step;
% (2) VB-AKF with a prior of near-infinite weight is E0's step; (3) IAE (R only) and VB-AKF
% recover a larger accelerometer white-noise variance; (4) IAE (Q only) adapts a non-negative Q.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_akf.m')
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'), fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
oe = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n);
em = wpr_model(p, w, zeros(2, 1), zeros(2, 1));
o = wps_ekf_consts_aug(em, struct('qc', 0, 'mag3', false), oe.e0_aug);
o.keep = ones(o.n, 1);
o.keep([o.ix_sa, o.ix_sg]) = 0;
x = zeros(o.n, 1);
x(3:4) = [4; 1];
x(5:6) = [0.02; -0.01];
x(7) = 0.3;
x(13:14) = [1; -0.5];
x(22:23) = 1;
P = 1e-2*eye(o.n);
gy = [0.01; -0.02; 0.05];
ac = [-0.3; 0.1];
zg = [0.5; -0.3];
sa = 2*sqrt(max(o.Ram([1 5])));     % [m/s^2] per-sample white noise, 4 x the default R (stage RN made the default
                                    % PX4's drag noise, 2.5 (m/s^2)^2, above the old 0.85 m/s^2 level: the test must
                                    % stay informative)
xs = zeros(o.n, 1);                 % level hover, still air (shared by the sections: MATLAB runs each section
xs(22:23) = 1;                      % with only the code before the first section)
s = struct('mode', 'iaer', 'N_am', 20, 'N_g', 20, 'N_q', 40, 'rho_am', 1, 'rho_g', 1, 'n_iter', 2, ...
    'alpha0', 1);

%% IAE before its window is full equals E0's step exactly (with and without GNSS)
for md = {'iaer', 'iaeq'}
    s.mode = md{1};
    A = akf_init(s, o.Ram, em.R_gnss, o.n);
    [x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, o);
    [x2, P2, A] = akf_ekf_step(x, P, gy, ac, 0.3, [], em, o, A);
    assert(max(abs(x1 - x2)) == 0 && max(abs(P1(:) - P2(:))) == 0, [md{1} ': same step as E0']);
    [x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, zg, em, o);
    [x2, P2] = akf_ekf_step(x, P, gy, ac, 0.3, zg, em, o, A);
    assert(max(abs(x1 - x2)) == 0 && max(abs(P1(:) - P2(:))) == 0, [md{1} ': same step with GNSS']);
end

%% VB-AKF with a prior of near-infinite weight equals E0's step (to round-off)
s.mode = 'vb';
s.alpha0 = 1e12;
A = akf_init(s, o.Ram, em.R_gnss, o.n);
[x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, zg, em, o);
[x2, P2] = akf_ekf_step(x, P, gy, ac, 0.3, zg, em, o, A);
assert(max(abs(x1 - x2)) < 1e-9 && max(abs(P1(:) - P2(:))) < 1e-9, 'vb: heavy prior = E0');

%% IAE (R only) and VB-AKF recover a larger accelerometer white-noise variance (hover, still air)
rs = rand_stream(92104);
nk = 6000;
Z = stream_randn(rs, 2, nk);
for md = {'iaer', 'vb'}
    s.mode = md{1};
    s.alpha0 = 1;
    s.N_am = 2000;
    s.rho_am = 1 - 1/2000;
    A = akf_init(s, o.Ram, em.R_gnss, o.n);
    xk = xs;
    Pk = 1e-2*eye(o.n);
    for k = 1:nk
        a_k = -em.g*xs(5:6) + sa*Z(:, k);   % level hover: the drag is zero, noise only
        [xk, Pk, A] = akf_ekf_step(xk, Pk, [0; 0; 0], a_k, 0, [], em, o, A);
    end
    if strcmp(md{1}, 'iaer')
        Rh = A.am.R(1:2);
    else
        Rh = A.am.be(1:2)./A.am.al(1:2);
    end
    assert(all(abs(Rh/sa^2 - 1) < 0.2), sprintf('%s: R %.3f %.3f vs %.3f', md{1}, Rh, sa^2));
    assert(all(o.Ram([1 5]) < 0.5*sa^2), 'the default R is below the true noise (the test is informative)');
end

%% IAE (Q only): once the window is full the adapted Q is diagonal, non-negative, and in use
Z = stream_randn(rand_stream(92104), 2, 100);
s.mode = 'iaeq';
s.N_q = 40;
A = akf_init(s, o.Ram, em.R_gnss, o.n);
xk = xs;
Pk = 1e-2*eye(o.n);
for k = 1:100
    [xk, Pk, A] = akf_ekf_step(xk, Pk, [0; 0; 0], -em.g*xs(5:6) + sa*Z(:, k), 0, [], em, o, A);
end
assert(A.q.n == 100 && all(A.q.s >= 0) && all(isfinite(xk)) && all(isfinite(Pk(:))), 'iaeq adapted');
assert(all(A.q.s(o.keep == 0) == 0), 'iaeq: no Q for the consider states (no correction reaches them)');
disp('test_akf PASS');
