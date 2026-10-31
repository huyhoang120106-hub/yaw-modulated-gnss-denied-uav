function ok = check_stage1(pat, seeds, outname)
%CHECK_STAGE1 Staged validation, stage 1: E0 consistency with GNSS on (analysis/staged/stage1.md).
%   ok = CHECK_STAGE1() reads results/stage1_part*.mat (STAGE1_RUN: 20 development seeds
%   92101-92120, GNSS on for the whole 600 s flight, MoTUS v1 days, G1, drift WORST), prints
%   PASS / FAIL per check and writes results/stage1.mat. chi2 quantiles: 2 gammaincinv(p, k/2).
%   T1.1 NEES of (p, v, tilt, gyro bias; 9 states) averaged over the N = 20 seeds, at the 1 Hz
%        steps with t > 30 s: N * mean NEES inside the two-sided 95% chi2 band of N * 9 dof
%        for >= 90% of the steps.
%   T1.2 NIS of the GNSS updates (2 dof) averaged over the seeds at each GNSS epoch (5 Hz, all
%        epochs of the flight): N * mean NIS inside the two-sided 95% chi2 band of N * 2 dof
%        for >= 90% of the epochs. (Also reported for t > 30 s; not part of the rule.)
%   T1.3 gyro bias at t = 100 s: per axis (x, y, z), |b_hat - b_true| < 2 sqrt(P_ii) for
%        >= 18 of the 20 seeds, on every axis.
%   ok = CHECK_STAGE1(pat, seeds, outname) (stage 1b): the same checks and thresholds on the
%   runs results/<pat> with the seed list seeds, written to results/<outname>.
root = add_project_paths();
if nargin < 1
    pat = 'stage1_part*.mat';
    seeds = 92101:92120;
    outname = 'stage1.mat';
end
fs = dir(fullfile(root, 'results', pat));
R = struct([]);
for i = 1:numel(fs)
    L = load(fullfile(root, 'results', fs(i).name));
    if isempty(R)
        R = L.runs;
    else
        R = [R, L.runs]; %#ok<AGROW>
    end
end
[~, o] = sort([R.seed]);
R = R(o);
N = numel(R);
assert(N == 20 && isequal([R.seed], seeds), 'stage 1 needs the 20 seeds of the set');
chi2q = @(pr, k) 2*gammaincinv(pr, k/2);
t = R(1).t;
nt = numel(t);
nx = size(R(1).x, 1);
E = zeros(N, nt);
Eb = zeros(N, nt, 4);               % per block: p, v, tilt, gyro bias
blk = {1:2, 3:4, 5:6, 7:9};
for i = 1:N
    for j = 1:nt
        e = R(i).xt(:, j) - R(i).x(:, j);
        Pj = R(i).P(:, :, j);
        E(i, j) = e.'*(Pj\e);
        for b = 1:4
            ib = blk{b};
            Eb(i, j, b) = e(ib).'*(Pj(ib, ib)\e(ib));
        end
    end
end
% --- T1.1 ---------------------------------------------------------------------------------
in30 = t > 30;
band1 = [chi2q(0.025, N*nx), chi2q(0.975, N*nx)]/N;
m1 = mean(E, 1);
f1 = mean(m1(in30) >= band1(1) & m1(in30) <= band1(2));
ok1 = f1 >= 0.90;
mb = squeeze(mean(mean(Eb(:, in30, :), 1), 2)).'./[2 2 2 3];
fprintf(['T1.1 mean NEES (9 dof) inside [%.2f, %.2f] at %.1f%% of %d steps (t > 30 s); median %.2f, ' ...
    'below %.1f%%, above %.1f%%; per block NEES/dof (p, v, tilt, b_g) %.2f %.2f %.2f %.2f: %s\n'], ...
    band1, 100*f1, sum(in30), median(m1(in30)), 100*mean(m1(in30) < band1(1)), 100*mean(m1(in30) > band1(2)), mb, pf(ok1));
% --- T1.2 ---------------------------------------------------------------------------------
Z = reshape([R.nis], [], N).';
tn = R(1).t_nis;
band2 = [chi2q(0.025, 2*N), chi2q(0.975, 2*N)]/N;
m2 = mean(Z, 1);
f2 = mean(m2 >= band2(1) & m2 <= band2(2));
f2b = mean(m2(tn > 30) >= band2(1) & m2(tn > 30) <= band2(2));
ok2 = f2 >= 0.90;
fprintf(['T1.2 mean NIS (2 dof) inside [%.2f, %.2f] at %.1f%% of %d GNSS epochs (t > 30 s: %.1f%%); ' ...
    'median %.2f, below %.1f%%, above %.1f%%: %s\n'], band2, 100*f2, numel(m2), 100*f2b, median(m2), ...
    100*mean(m2 < band2(1)), 100*mean(m2 > band2(2)), pf(ok2));
% --- T1.3 ---------------------------------------------------------------------------------
j100 = find(t == 100, 1);
zb = zeros(N, 3);
for i = 1:N
    e = R(i).xt(7:9, j100) - R(i).x(7:9, j100);
    zb(i, :) = (abs(e)./sqrt(diag(R(i).P(7:9, 7:9, j100)))).';
end
cnt = sum(zb < 2, 1);
ok3 = all(cnt >= 18);
fprintf('T1.3 gyro bias at 100 s within 2 sigma: x %d, y %d, z %d of %d seeds (max |e|/sigma %.2f %.2f %.2f): %s\n', ...
    cnt, N, max(zb, [], 1), pf(ok3));
ok = ok1 && ok2 && ok3;
S = struct('t', t, 'nees_mean', m1, 'band1', band1, 'f1', f1, 'nees_block_dof', mb, 't_nis', tn, 'nis_mean', m2, ...
    'band2', band2, 'f2', f2, 'f2_after30', f2b, 'zb100', zb, 'cnt', cnt, 'ok', [ok1 ok2 ok3]);
save(fullfile(root, 'results', outname), 'S', '-v7');
fprintf('Stage 1: T1.1 %s, T1.2 %s, T1.3 %s -> %s\n', pf(ok1), pf(ok2), pf(ok3), pf(ok));
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
