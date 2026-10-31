function S = check_stage3()
%CHECK_STAGE3 Staged validation, stage 3 (analysis/staged/stage3.md): E0-std over the outage.
%   Diagnostic, no pass rule. Reads results/stage3_<dryden|motus>_part*.mat (STAGE3_RUN: 50
%   development seeds 92101-92150, stage 2 t_loss, GNSS off for 120 s, E0-std unchanged).
%   tau = time after t_loss on the 1 s grid 0..120 s. Position error e = p_true - p_hat.
%   T3.1 position NEES e' P^-1 e (2 dof) vs tau: mean over the seeds and the two-sided 95% band
%        of the mean, chi2(2N)/N (N = seeds without divergence at that tau).
%   T3.2 the first tau at which the mean NEES leaves the band (above / below), per wind.
%   T3.3 |e| / r95(P) with r95 = sqrt(5.991 lambda_max(P)) at tau = 15, 30, 60, 120 s: median and
%        90th percentile (nearest rank).
%   T3.4 truth ablations at t_loss (E0's estimate of the states set to the truth, P unchanged):
%        (a) wind, (b) tilt + accelerometer bias, (c) velocity. Error share at tau = 30, 60, 120 s:
%        1 - median_s |e_abl| / median_s |e_base| (and the same with RMS over the seeds).
%   T3.5 at t_loss: Mahalanobis of the observable combination c = g dtheta - R(psi_hat) db_a
%        (d = true - estimate; = g dtheta + R db_a with db_a = estimate - true), covariance
%        J P J', J = [g I (tilt), -R (b_a)]; against the separate tilt and accelerometer-bias
%        Mahalanobis (as stage 2: effective accelerometer bias). MoTUS flights = stage 2 flights:
%        the separate values are compared with results/stage2.mat (reproduction).
%   T3.6 T3.1-T3.3 for MoTUS split by day: 2018-12-20 against 2018-11-15 + 2018-11-25.
%   Writes results/stage3.mat.
root = add_project_paths();
tq = [15 30 60 120];
ta = [30 60 120];
g = 9.80665;
for md = {'dryden', 'motus'}
    R = load_set(root, sprintf('stage3_%s_part*.mat', md{1}));
    if isempty(R)
        continue;
    end
    assert(numel(R) == 50 && isequal([R.seed], 92101:92150), 'stage 3 %s: needs seeds 92101-92150', md{1});
    fprintf('\n===== %s (N = %d) =====\n', upper(md{1}), numel(R));
    M = nees_stats(R, tq, md{1});
    S.(md{1}).all = M;
    % T3.4
    E0 = errs(R, 'base');
    fprintf('T3.4 error share removed by the truth ablation at t_loss (1 - median ratio; RMS-based in brackets):\n');
    for ab = {'wind', 'tilt_ba', 'vel'}
        Ea = errs(R, ab{1});
        row = sprintf('  %-8s', ab{1});
        for tt = ta
            j = tt + 1;
            sh = 1 - median(Ea(:, j))/median(E0(:, j));
            shr = 1 - sqrt(mean(Ea(:, j).^2))/sqrt(mean(E0(:, j).^2));
            row = [row sprintf(' | %3d s: %+.0f%% (%+.0f%%)', tt, 100*sh, 100*shr)]; %#ok<AGROW>
            S.(md{1}).share.(ab{1})(tt == ta, :) = [sh shr];
        end
        fprintf('%s\n', row);
    end
    fprintf('  baseline |e| median at 30 / 60 / 120 s: %.1f / %.1f / %.1f m\n', median(E0(:, ta + 1)));
    % T3.5
    mc = zeros(numel(R), 1);
    mt = mc;
    ma = mc;
    for i = 1:numel(R)
        a = R(i).at_loss;
        x = a.x;
        P = a.P;
        Rp = rot2d(x(7));
        dth = a.xt(5:6) - x(5:6);
        dba = a.ba_true - x(8:9);
        cvec = g*dth - Rp*dba;
        J = zeros(2, numel(x));
        J(:, 5:6) = g*eye(2);
        J(:, 8:9) = -Rp;
        mc(i) = sqrt(cvec.'*((J*P*J.')\cvec));
        mt(i) = sqrt(dth.'*(P(5:6, 5:6)\dth));
        ma(i) = sqrt(dba.'*(P(8:9, 8:9)\dba));
    end
    S.(md{1}).mahal = [mc mt ma];
    fprintf(['T3.5 Mahalanobis at t_loss (2 dof; median / 90th pct / max): combination g dtheta - R db_a %.2f / %.2f / %.2f; ' ...
        'tilt %.2f / %.2f / %.2f; accel bias %.2f / %.2f / %.2f; share of seeds within the 95%% radius (2.45): %.0f%% / %.0f%% / %.0f%%\n'], ...
        q3(mc), q3(mt), q3(ma), 100*mean(mc < 2.4477), 100*mean(mt < 2.4477), 100*mean(ma < 2.4477));
    if strcmp(md{1}, 'motus') && exist(fullfile(root, 'results', 'stage2.mat'), 'file')
        L = load(fullfile(root, 'results', 'stage2.mat'));
        d2 = max(abs([L.S.T(:, 8) - mt; L.S.T(:, 11) - ma]));
        fprintf('     reproduction of stage 2 (tilt M, accel-bias M), max |difference| %.2g\n', d2);
        S.motus.repro_stage2 = d2;
    end
    % T3.6
    if strcmp(md{1}, 'motus')
        day = arrayfun(@(r) r.wind_source.file(end - 18:end - 10), R, 'UniformOutput', false);
        k20 = strcmp(day, '2018-12-20');
        fprintf('\nT3.6 MoTUS split by day:\n');
        S.motus.day1220 = nees_stats(R(k20), tq, sprintf('motus 2018-12-20 (N = %d)', sum(k20)));
        S.motus.dayother = nees_stats(R(~k20), tq, sprintf('motus 2018-11-15 + 2018-11-25 (N = %d)', sum(~k20)));
    end
end
save(fullfile(root, 'results', 'stage3.mat'), 'S', '-v7');
end

function M = nees_stats(R, tq, name)
% T3.1-T3.3 for one set of runs.
N = numel(R);
nt = numel(R(1).res.t);
E = NaN(N, nt);
Q = NaN(N, nt);
for i = 1:N
    x = R(i).res;
    for j = 1:nt
        e = x.x_true(:, j) - x.x_hat(:, j);
        Pj = x.Ppp(:, :, j);
        if all(isfinite(e)) && all(isfinite(Pj(:)))
            E(i, j) = e.'*(Pj\e);
            Q(i, j) = norm(e)/sqrt(5.991*max(eig(Pj)));
        end
    end
end
tau = 0:nt - 1;
m = zeros(1, nt);
lo = m;
hi = m;
for j = 1:nt
    ok = isfinite(E(:, j));
    k = sum(ok);
    m(j) = mean(E(ok, j));
    lo(j) = 2*gammaincinv(0.025, k)/k;
    hi(j) = 2*gammaincinv(0.975, k)/k;
end
ia = find(m > hi, 1);
ib = find(m < lo, 1);
M = struct('tau', tau, 'mean', m, 'lo', lo, 'hi', hi, 'ratio', Q, 'n_div', sum(any(~isfinite(E), 2)));
fprintf('[%s] T3.1 mean position NEES (band) at 0/15/30/60/90/120 s: ', name);
fprintf('%.2f [%.2f, %.2f]  ', [m([1 16 31 61 91 121]); lo([1 16 31 61 91 121]); hi([1 16 31 61 91 121])]);
fprintf('\n[%s] T3.1 share of tau inside the band: %.0f%%; seeds with a diverged / non-finite log: %d\n', name, ...
    100*mean(m >= lo & m <= hi), M.n_div);
fprintf('[%s] T3.2 first tau above the band: %s; first tau below: %s\n', name, tstr(tau, ia), tstr(tau, ib));
row = sprintf('[%s] T3.3 |e|/r95 median (90th pct):', name);
for tt = tq
    v = Q(isfinite(Q(:, tt + 1)), tt + 1);
    row = [row sprintf(' %d s %.2f (%.2f);', tt, median(v), pct(v, 90))]; %#ok<AGROW>
end
fprintf('%s\n', row);
M.first_above = tau_or_nan(tau, ia);
M.first_below = tau_or_nan(tau, ib);
end

function E = errs(R, which)
% |position error| per seed and tau for the baseline or an ablation branch (Inf after a divergence).
N = numel(R);
nt = numel(R(1).res.t);
E = zeros(N, nt);
for i = 1:N
    if strcmp(which, 'base')
        x = R(i).res;
    else
        x = R(i).abl.(which);
    end
    e = sqrt(sum((x.x_true - x.x_hat).^2, 1));
    e(~isfinite(e)) = Inf;
    E(i, :) = e;
end
end

function v = q3(x)
v = [median(x), pct(x, 90), max(x)];
end

function v = pct(x, p)
x = sort(x(:));
v = x(max(1, ceil(p/100*numel(x))));
end

function s = tstr(tau, i)
if isempty(i)
    s = 'never (to 120 s)';
else
    s = sprintf('%d s', tau(i));
end
end

function v = tau_or_nan(tau, i)
v = NaN;
if ~isempty(i)
    v = tau(i);
end
end

function R = load_set(root, pat)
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
if ~isempty(R)
    [~, o] = sort([R.seed]);
    R = R(o);
end
end
