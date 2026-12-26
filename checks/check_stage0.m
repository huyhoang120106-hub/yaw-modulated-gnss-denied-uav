function ok = check_stage0()
%CHECK_STAGE0 Staged validation, stage 0: the amendment 3 truth model (analysis/staged/stage0.md).
%   ok = CHECK_STAGE0() prints PASS / FAIL per check and writes results/stage0.mat.
%   Development seeds 92101-92150 only; no v2 test seed (93201-93400).
%   T0.1 drift starts at t = 0 and does not depend on t_loss: one seed, two t_loss values
%        (same draw length) -> identical bias series; b(0) = 0 and b(dt) ~= 0.
%   T0.2 bias std at 120 s: (a) the variance recursion with the implemented coefficients
%        is within 5% of the analytic sigma_inf sqrt(1 - exp(-240/tau)), which equals the
%        DESIGN target 0.0577 deg/s; (b) the analytic value lies in the 95% interval of the
%        RMS over 50 development seeds x 3 axes (mean known zero; chi-square, Wilson-Hilferty).
%   T0.3 drift off (G1 of WPR_PARAMS) and vibration off: bit-identical to the v1 code
%        (wpn_simulate.m of commit b8bedf8 with the single MIL-F-8785C erratum line of
%        7c11534), on short test flights: seed 92101 Dryden, 92102 MoTUS (v1 day), 92103
%        Dryden with the v1 grade G0.
%   T0.4 tests/test_wpn.m and tests/test_wind_mil.m run without error, and
%        PLATFORM_PARAM_CLASSES reports no bad entry.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c, 'WORST');
seeds = 92101:92150;
d2r = pi/180;
R = struct();

% --- T0.1 ---------------------------------------------------------------------------------
n1 = n;
n1.t_loss_range = [130 n.t_loss_range(2)];
n2 = n;
n2.t_loss_range = [400 n.t_loss_range(2)];
a = wpn_simulate(pc, wc, n1, seeds(1), 'test', struct('bias_only', true));
b = wpn_simulate(pc, wc, n2, seeds(1), 'test', struct('bias_only', true));
ok1 = a.t_loss ~= b.t_loss && isequal(a.bg_drift, b.bg_drift) && all(a.bg_drift(:, 1) == 0) && all(a.bg_drift(:, 2) ~= 0);
R.T01 = struct('t_loss', [a.t_loss b.t_loss], 'max_abs_diff', max(abs(a.bg_drift(:) - b.bg_drift(:))), ...
    'b0', a.bg_drift(:, 1), 'n_steps', size(a.bg_drift, 2), 'ok', ok1);
fprintf('T0.1 t_loss %.1f / %.1f s, %d steps, max |diff| %.3g rad/s, b(0) = [%g %g %g], b(dt) ~= 0: %s\n', ...
    a.t_loss, b.t_loss, size(a.bg_drift, 2), R.T01.max_abs_diff, a.bg_drift(:, 1), pf(ok1));

% --- T0.2 ---------------------------------------------------------------------------------
dt = p.sim.dt_filter;
k120 = round(120/dt);
[ag, sg] = gauss_markov_coeffs(dt, wc.g1.bg_gm_tau, wc.g1.bg_gm_sigma);
v = 0;
for k = 1:k120
    v = ag^2*v + sg^2;
end
s_rec = sqrt(v);
s_ana = wc.g1.bg_gm_sigma*sqrt(1 - exp(-2*120/wc.g1.bg_gm_tau));
s_tgt = c.imu.drift_sig_120;
ok2a = abs(s_rec/s_ana - 1) < 0.05 && abs(s_ana/s_tgt - 1) < 0.05;
X = zeros(3, numel(seeds));
for i = 1:numel(seeds)
    o = wpn_simulate(pc, wc, n, seeds(i), 'test', struct('bias_only', true));
    X(:, i) = o.bg_drift(:, k120 + 1);     % column k is the bias at t = (k - 1) dt
end
N = numel(X);
rms = sqrt(mean(X(:).^2));
z = 1.959963984540054;
chi_lo = N*(1 - 2/(9*N) - z*sqrt(2/(9*N)))^3;
chi_hi = N*(1 - 2/(9*N) + z*sqrt(2/(9*N)))^3;
ci = rms*sqrt(N./[chi_hi chi_lo]);
ok2b = s_ana >= ci(1) && s_ana <= ci(2);
ok2 = ok2a && ok2b;
R.T02 = struct('s_rec', s_rec, 's_ana', s_ana, 's_target', s_tgt, 'rms', rms, 'ci', ci, 'N', N, ...
    'tau', wc.g1.bg_gm_tau, 'sigma_inf', wc.g1.bg_gm_sigma, 'ok', ok2);
fprintf(['T0.2 (a) recursion %.5f, analytic %.5f, target %.5f deg/s (rel %.2g, %.2g); ' ...
    '(b) RMS over %d = %.5f deg/s, 95%% CI [%.5f, %.5f] (rel %+.1f%%): %s\n'], s_rec/d2r, s_ana/d2r, s_tgt/d2r, ...
    s_rec/s_ana - 1, s_ana/s_tgt - 1, N, rms/d2r, ci/d2r, 100*(rms/s_ana - 1), pf(ok2));

% --- T0.3 ---------------------------------------------------------------------------------
ref = fullfile(tempdir, sprintf('stage0_ref_%d', round(1e6*rand)));
mkdir(ref);
src = fileread(fullfile(root, 'checks', 'stage0_ref', 'wpn_simulate_v1_b8bedf8.m.txt'));
old = 'C.Lw = alt/(0.177 + 0.000823*alt)^1.2;';
assert(numel(strfind(src, old)) == 1);
src = strrep(src, old, 'C.Lw = mil_low_altitude(alt, p.wind.mil);');
fid = fopen(fullfile(ref, 'wpn_simulate.m'), 'w');
fprintf(fid, '%s', src);
fclose(fid);
nq = n;
nq.t_loss_range = [60 60];
nq.outage = 10;
nq.log_tau = 0:10;
mf = fullfile(root, 'results', 'wpn_motus');
Wd = wpn_wind_data({fullfile(mf, 'motus_2018-12-20_anem7.csv')});
o1 = struct('methods', {{'N2'}}, 'cal_sweep', n.esc.cal_sweep, 'e0_consider', n.esc.e0_consider, 'log_pre', true);
o2 = o1;
o2.wind_data = Wd;
[p0, w0] = wpn_level(p, w, n, 'G0');
cases = {seeds(1), p, w, o1, 'Dryden, G1'; seeds(2), p, w, o2, 'MoTUS, G1'; seeds(3), p0, w0, o1, 'Dryden, G0'};
same = false(1, size(cases, 1));
for j = 1:size(cases, 1)
    addpath(ref, '-begin');
    clear wpn_simulate
    A = wpn_simulate(cases{j, 2}, cases{j, 3}, nq, cases{j, 1}, 'test', cases{j, 4});
    rmpath(ref);
    clear wpn_simulate
    B = wpn_simulate(cases{j, 2}, cases{j, 3}, nq, cases{j, 1}, 'test', cases{j, 4});
    same(j) = isequaln(A.res, B.res) && isequaln(A.pre, B.pre) && isequaln(A.t_loss, B.t_loss);
    fprintf('T0.3 seed %d (%s): %s\n', cases{j, 1}, cases{j, 5}, ternary(same(j), 'bit-identical', 'DIFFERENT'));
end
rmdir(ref, 's');
ok3 = all(same);
R.T03 = struct('cases', {cases(:, 5)}, 'same', same, 'ok', ok3);
fprintf('T0.3 drift off + vibration off vs v1 code: %s\n', pf(ok3));

% --- T0.4 ---------------------------------------------------------------------------------
t1 = run_test(fullfile(root, 'tests', 'test_wpn.m'));
t2 = run_test(fullfile(root, 'tests', 'test_wind_mil.m'));
[bad, nv] = platform_param_classes();
ok4 = isempty(t1) && isempty(t2) && isempty(bad);
R.T04 = struct('test_wpn', t1, 'test_wind_mil', t2, 'bad', {bad}, 'n_values', nv, 'ok', ok4);
fprintf('T0.4 test_wpn: %s; test_wind_mil: %s; platform_param_classes: %d bad of %d: %s\n', ...
    ternary(isempty(t1), 'pass', t1), ternary(isempty(t2), 'pass', t2), numel(bad), nv, pf(ok4));

ok = ok1 && ok2 && ok3 && ok4;
R.ok = ok;
save(fullfile(root, 'results', 'stage0.mat'), 'R', '-v7');
fprintf('Stage 0: T0.1 %s, T0.2 %s, T0.3 %s, T0.4 %s -> %s\n', pf(ok1), pf(ok2), pf(ok3), pf(ok4), pf(ok));
end

function msg = run_test(file)
% Runs a script-based test file in its own workspace; '' when it passes, else the error.
msg = '';
try
    if exist('OCTAVE_VERSION', 'builtin')
        source(file);
    else
        run(file);
    end
catch err
    msg = err.message;
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end

function s = ternary(b, x, y)
if b
    s = x;
else
    s = y;
end
end
