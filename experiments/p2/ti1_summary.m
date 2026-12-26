function S = ti1_summary(od)
%TI1_SUMMARY Stage TI-1 (analysis/staged/env/TI1_criteria.md): turbulence intensity from the GNSS-phase
%   accelerometer, without the drag scale.
%   Per flight, over the straight cruise window [t_straight + T_ramp + win(1), t_loss) (TI1_CELLS),
%   body x (along-track):
%     f      = acc - b_a_hat (E0's bias estimate), x component
%     I_hat  = sqrt(max(var(detrended f) - s_n^2, 0)) / |mean f|; s_n^2 = accelerometer white-noise
%              variance per sample (datasheet density^2 / filter step), known to the estimator
%     I_true = 2 std(detrended u) / |mean u|, u = truth air velocity along body x (evaluation only)
%     s_hat  = I_hat |mean vr_hat_x| / 2  (E0's own air-velocity estimate; no truth)
%     s_true = std(detrended u)
%   Linearised quadratic drag along x: f' = 2 k c |U| u', mean f = k c U |U|, so the ratio
%   std(f') / |mean f| = 2 sigma_u / |U| does not contain the drag scale k.
%   Ratios r1 = I_hat / I_true (T1), r2 = s_hat / s_true (T2).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[conds, seeds, ~, ~, win] = ti1_cells();
s_n2 = p.imu.acc.noise_density^2/p.sim.dt_filter;   % [m^2/s^4] SOURCE: ICM density, per filter sample
lo = 0.77;                          % [-] CHECK: ratio band (+/- 30 %, log-symmetric)
hi = 1.30;                          % [-] CHECK
disc = 0.25;                        % [-] CHECK: calm median I_hat <= disc x dry05 median I_hat
turb = {'dry05', 'dry10', 'vk05', 'light', 'moderate'};
t0w = w.t_straight + w.T_ramp + win(1);
winds = {conds.wind};
nc = numel(winds);
ns = numel(seeds);
Ih = NaN(nc, ns);
It = NaN(nc, ns);
Sh = NaN(nc, ns);
St = NaN(nc, ns);
Iy = NaN(nc, ns);
Uh = NaN(nc, ns);
Ut = NaN(nc, ns);
nmiss = 0;
ndiv = 0;
for ic = 1:nc
    c = conds(ic);
    tag = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        f = fullfile(od, sprintf('ti1_%s_cl%s_%d.mat', tag, c.main, seeds(is)));
        if ~exist(f, 'file')
            nmiss = nmiss + 1;
            continue;
        end
        Z = load(f);
        S0 = Z.r.mis.S0(1);
        if isfinite(S0.diverged) && S0.diverged < Z.r.t_loss
            ndiv = ndiv + 1;
            continue;
        end
        tr = S0.env.tr;
        k = tr(1, :) >= t0w & tr(1, :) < Z.r.t_loss;
        if sum(k) < 100
            continue;
        end
        t = tr(1, k);
        fx = tr(14, k) - tr(16, k);
        fy = tr(15, k) - tr(17, k);
        u = tr(10, k);
        Ih(ic, is) = sqrt(max(var(detr(t, fx)) - s_n2, 0))/abs(mean(fx));
        Iy(ic, is) = sqrt(max(var(detr(t, fy)) - s_n2, 0))/abs(mean(fx));
        It(ic, is) = 2*std(detr(t, u))/abs(mean(u));
        Uh(ic, is) = mean(tr(2, k));
        Ut(ic, is) = mean(u);
        Sh(ic, is) = Ih(ic, is)*abs(Uh(ic, is))/2;
        St(ic, is) = std(detr(t, u));
    end
end
fprintf('TI-1: turbulence intensity from the GNSS-phase accelerometer (E0 flying, dev seeds %d-%d)\n', seeds(1), seeds(end));
fprintf('missing files %d; flights diverged before the loss %d\n\n', nmiss, ndiv);
fprintf('%-9s | %-26s | %-26s | %-28s | %s\n', 'cell', 'I_hat / I_true (median)', ...
    'r1 median [IQR]', 's_hat / s_true [m/s]; r2 median [IQR]', 'U_hat / U_true; I_y/I_x');
r1m = NaN(1, nc);
r2m = NaN(1, nc);
for ic = 1:nc
    r1 = Ih(ic, :)./It(ic, :);
    r2 = Sh(ic, :)./St(ic, :);
    r1m(ic) = nmedian(r1);
    r2m(ic) = nmedian(r2);
    fprintf('%-9s | %7.3f / %7.3f          | %5.2f [%5.2f, %5.2f]      | %5.2f / %5.2f; %5.2f [%5.2f, %5.2f] | %5.2f / %5.2f; %5.2f\n', ...
        winds{ic}, nmedian(Ih(ic, :)), nmedian(It(ic, :)), r1m(ic), q(r1, 0.25), q(r1, 0.75), ...
        nmedian(Sh(ic, :)), nmedian(St(ic, :)), r2m(ic), q(r2, 0.25), q(r2, 0.75), ...
        nmedian(Uh(ic, :)), nmedian(Ut(ic, :)), nmedian(Iy(ic, :)./Ih(ic, :)));
end
it = ismember(winds, turb);
ok1 = all(r1m(it) >= lo & r1m(it) <= hi);
ok2 = all(r2m(it) >= lo & r2m(it) <= hi);
ic_calm = find(strcmp(winds, 'calm'));
ic_d5 = find(strcmp(winds, 'dry05'));
okd = nmedian(Ih(ic_calm, :)) <= disc*nmedian(Ih(ic_d5, :));
fprintf('\nT1 I_hat / I_true within [%.2f, %.2f] in every turbulent cell: %s (%s)\n', lo, hi, pf(ok1), ...
    sprintf('%.2f ', r1m(it)));
fprintf('T2 s_hat / s_true within [%.2f, %.2f] in every turbulent cell: %s (%s)\n', lo, hi, pf(ok2), ...
    sprintf('%.2f ', r2m(it)));
fprintf('D  calm median I_hat %.3f <= %.2f x dry05 %.3f: %s\n', nmedian(Ih(ic_calm, :)), disc, ...
    nmedian(Ih(ic_d5, :)), pf(okd));
if ok1 && okd && ok2
    v = 'FEASIBLE';
elseif ok1 && okd
    v = 'PARTIAL (the intensity is measured; the airspeed for sigma_u is not good enough)';
else
    v = 'NOT FEASIBLE';
end
fprintf('DECISION: %s\n', v);
S = struct('Ih', Ih, 'It', It, 'Sh', Sh, 'St', St, 'Iy', Iy, 'Uh', Uh, 'Ut', Ut, 'r1m', r1m, 'r2m', r2m, ...
    'verdict', v);
end

function y = detr(t, x)
% Remove the least-squares line (slow bias drift and slow mean change).
A = [ones(numel(t), 1), (t(:) - mean(t))];
y = x(:) - A*(A\x(:));
end

function m = nmedian(x)
x = x(isfinite(x));
if isempty(x)
    m = NaN;
else
    m = median(x);
end
end

function v = q(x, a)
x = sort(x(isfinite(x)));
if isempty(x)
    v = NaN;
else
    v = x(max(1, min(numel(x), round(a*(numel(x) - 1)) + 1)));
end
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
