% TEST_E3G_PRE Stage S5, ticket T-P: noise awareness for e3x (E3G_PRE, S5_design.md Section 7 P).
%   1  noise_adapt false: em.R_acc unchanged
%   2  white noise of known variance per axis: em.R_acc - em.R_acc0 converges to the excess within 15 % (as test_e1g.m)
%   3  equals E1G_PRE's diag(ob.Ram(1:2, 1:2)) on the same samples (<= 1e-12)
%   4  nothing else of em changes, R_acc stays 2 x 1 (no z accelerometer R)
% Random draws: dev block 92801-92850 (S5 unit and mechanics checks only), this file takes 92808. No flight.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
n3e = n3.e3x;                              % the estimator side gets only this substruct
em = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3e);
s_nom2 = em.acc_nd^2/em.dt;                 % datasheet white variance per sample
tau_n = 5;                                  % TEST ONLY [s]: time constant of the white-noise estimate (E1G_PARAMS e.tau_n)
mk = @(adapt) struct('g', struct('a_n', exp(-em.dt/tau_n), 's_nom2', s_nom2, 'noise_adapt', adapt), ...
    'oc', struct('Ram', diag([em.R_acc0; em.R_head])), 'dn', [0; 0], 'ap', [NaN; NaN]);
assert(isequal(em.R_acc0, em.R_acc) && isequal(size(em.R_acc0), [2 1]));
rs = rand_stream(92808);
sd = [1.2; 0.8];                            % TEST ONLY: white std per axis, both above the datasheet value
nt = 20000;
z = stream_randn(rs, 2, nt);
accz = -p.g;

%% 1 noise_adapt false: unchanged
E = mk(false);
e0 = em;
for i = 1:nt
    [E, e0] = e3g_pre(E, [[3; -1] + sd.*z(:, i); accz], e0);
end
assert(isequal(e0.R_acc, em.R_acc));

%% 2 + 3 + 4 adaptation
E = mk(true);
Ef = mk(true);
e1 = em;
for i = 1:nt
    a = [[3; -1] + sd.*z(:, i); accz];
    [E, e1] = e3g_pre(E, a, e1);
    [Ef, ob] = e1g_pre(Ef, a(1:2));
    assert(max(abs(e1.R_acc - diag(ob.Ram(1:2, 1:2)))) <= 1e-12);
end
excess = e1.R_acc - em.R_acc0;
fprintf('test_e3g_pre: s_nom2 %.4f, expected excess [%.4f %.4f], got [%.4f %.4f]\n', s_nom2, sd.^2 - s_nom2, excess);
assert(all(abs((excess + s_nom2)./sd.^2 - 1) < 0.15));
assert(isequal(size(e1.R_acc), [2 1]));
f = fieldnames(em);
for j = 1:numel(f)
    if ~strcmp(f{j}, 'R_acc')
        assert(isequal(e1.(f{j}), em.(f{j})));
    end
end
disp('test_e3g_pre: pass');
