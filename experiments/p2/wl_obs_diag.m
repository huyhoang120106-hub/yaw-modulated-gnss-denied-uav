function wl_obs_diag(od, set, seeds)
%WL_OBS_DIAG Stage WL (analysis/staged/env/WL_diag.md; diagnosis, no claim): why is E2 v2's learned law mis-shaped?
%   For each E2 v2 flight with the logged samples (env.e2obs at the final-pass loss: times, observed wind, air
%   velocity), the law (E2_WIND_LAW, E2's settings) is fitted to
%     (a) the observed wind, as E2 does;
%     (b) the TRUE wind at the same times (data/s3_wind.mat);
%     (c) the observation error alone, observed - true;
%     (d) the observed wind on the samples whose airspeed is within 10 % of the last 150 s's median (one leg).
%   Printed per flight: sigma, T, q of each; the correlation of the error with the airspeed. Truth for the diagnosis
%   only.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
g = e1g_params(p, w);
Sw = load(fullfile(root, 'data', 's3_wind.mat'));
fs = Sw.fs;
[~, sall] = s3_cells();
fprintf('seed  | (a) observed: sig T q | (b) true: sig T q | (c) error: sig T q | (d) one leg: sig T q | corr(|err|, airspeed)\n');
A = NaN(numel(seeds), 12);
for is = 1:numel(seeds)
    f = fullfile(od, sprintf('%s_seg_v5_tdb2a_Y0_cle2o_%d.mat', set, seeds(is)));
    if ~exist(f, 'file')
        continue;
    end
    Z = load(f);
    o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
    if isempty(o) || isempty(o.S) || ~isfield(o.S.env, 'e2obs') || isempty(o.S.env.e2obs)
        fprintf('%d: no samples logged\n', seeds(is));
        continue;
    end
    s = o.S.env.e2obs;
    i0 = find(sall == seeds(is), 1);
    wt = double(squeeze(Sw.segs_cms(i0, 1:2, :)))/100;
    ii = min(round(s.t*fs) + 1, size(wt, 2));
    Wt = wt(:, ii);
    Er = s.W - Wt;
    sp = sqrt(sum(s.Va.^2, 1));
    k1 = s.t >= s.t(end) - 150;
    m1 = median(sp(k1));
    kl = abs(sp - m1) <= 0.1*m1;
    L = {e2_wind_law(s.t, s.W, g), e2_wind_law(s.t, Wt, g), e2_wind_law(s.t, Er, g), e2_wind_law(s.t(kl), s.W(:, kl), g)};
    v = NaN(1, 12);
    for j = 1:4
        if ~isempty(L{j})
            v(3*j - 2:3*j) = [L{j}.sig, L{j}.T, L{j}.q];
        end
    end
    A(is, :) = v;
    c = corrcoef(sqrt(sum(Er.^2, 1)), sp);
    fprintf('%d | %.2f %4.1f %.3f | %.2f %4.1f %.3f | %.2f %4.1f %.3f | %.2f %4.1f %.3f | %.2f  (samples %d, one leg %d)\n', ...
        seeds(is), v, c(1, 2), numel(s.t), sum(kl));
end
fprintf('median ratios: observed / true: sig %.2f T %.2f q %.2f; one leg / true: sig %.2f T %.2f q %.2f\n', ...
    nmed(A(:, 1)./A(:, 4)), nmed(A(:, 2)./A(:, 5)), nmed(A(:, 3)./A(:, 6)), nmed(A(:, 10)./A(:, 4)), ...
    nmed(A(:, 11)./A(:, 5)), nmed(A(:, 12)./A(:, 6)));
end

function m = nmed(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end
