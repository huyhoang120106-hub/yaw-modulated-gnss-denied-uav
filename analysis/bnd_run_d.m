function res = bnd_run_d(p, in_file, out_file)
%BND_RUN_D WP1 parts that need the B results: D combinations, prior sweep, E shares.
%   res = BND_RUN_D(p, in_file, out_file), in_file the merged BND_RUN result.
%   - Best trajectory: the B case with the smallest decision tilt metric
%     (larger principal std at t_loss + b.T_metric, dw/dt = b.dwdt_decision,
%     tau_wd = b.tau_wd) among the feasible ones (if none is feasible, among all,
%     and res.best.feasible = false).
%   - D1-<acc>: best trajectory + M5 calibrated (heading accuracy acc) + W1;
%     D2-<acc>: the same + barometer (M4). All b.mag_acc_sweep.
%   - Prior sweep (C): wind-rate prior std b.prior_sweep fused at t_loss on the
%     hover baseline, the best trajectory and D1 at the best accuracy; the
%     largest prior std that still gives the metric <= 1 mrad and <= 3 mrad
%     (log-linear interpolation; NaN if never, Inf if always).
%   - E (BND_OUTBACK): shares of the position error from the t_loss tilt and
%     bias errors that cancel on the out-and-back against a straight flight.
b = bnd_params(p);
m = bnd_model_params(p, b);
S = load(in_file);
res = S.res;
C = cellfun(@(e) e.case, res.cases);
names = {C.name};
isB = strcmp({C.group}, 'B');
met = cellfun(@(e) metric(e, b), res.cases);
feas = cellfun(@(e) e.feas.ok, res.cases);
cand = find(isB & feas);
res.best.feasible = ~isempty(cand);
if isempty(cand)
    cand = find(isB);
end
[~, j] = min(met(cand));
best = C(cand(j));
res.best.name = best.name;
res.best.traj = best.traj;
fprintf('Best trajectory: %s (%.2f mrad), feasible %d\n', best.name, 1e3*met(cand(j)), res.best.feasible);

nom = bnd_nominal(p, b, best.traj, m);
lin = bnd_linearize(nom, m, b);
d2r = pi/180;
res.d_cases = {};
for baro = [false true]
    for acc = b.mag_acc_sweep
        c = best;
        c.group = 'D';
        c.mech = 'D';
        c.closed_loop = false;
        c.external = false;
        c.opt = {'mag_acc', acc, 'mag_cal', true, 'keep_wd', true, 'baro', baro};
        c.assume = 'b_m constant from the GNSS phase; wind rate Gauss-Markov with the same tau_wd before and after t_loss';
        if baro
            c.name = sprintf('D2-%gdeg', acc/d2r);
            c.desc = sprintf('%s + barometer + magnetometer %g deg calibrated + W1', best.name, acc/d2r);
        else
            c.name = sprintf('D1-%gdeg', acc/d2r);
            c.desc = sprintf('%s + magnetometer %g deg calibrated + W1', best.name, acc/d2r);
        end
        res.d_cases{end+1} = bnd_eval(lin, nom, b, c);
        fprintf('%-12s %6.2f mrad\n', c.name, 1e3*metric(res.d_cases{end}, b));
    end
end

% prior sweep
nomh = bnd_nominal(p, b, C(strcmp(names, 'A0')).traj, m);
linh = bnd_linearize(nomh, m, b, lin);
dm = cellfun(@(e) metric(e, b), res.d_cases(1:numel(b.mag_acc_sweep)));
[~, jd] = min(dm);
sets = {'A0 (hover)', linh, nomh, {}; ...
    sprintf('%s', best.name), lin, nom, {}; ...
    sprintf('D1-%gdeg without W1', b.mag_acc_sweep(jd)/d2r), lin, nom, {'mag_acc', b.mag_acc_sweep(jd), 'mag_cal', true}};
res.prior = struct('name', {}, 'sigma', {}, 'metric', {}, 'thr', {}, 'no_prior', {});
for i = 1:size(sets, 1)
    o = bnd_opt(b, sets{i, 4}{:});
    y = zeros(size(b.prior_sweep));
    for k = 1:numel(b.prior_sweep)
        o.wd_prior = b.prior_sweep(k);
        r = bnd_pcrb(sets{i, 2}, sets{i, 3}, b, o);
        s = bnd_summary(r, sets{i, 3}, b);
        y(k) = s.metric(1);
    end
    o.wd_prior = [];
    s0 = bnd_summary(bnd_pcrb(sets{i, 2}, sets{i, 3}, b, o), sets{i, 3}, b);
    pr.name = sets{i, 1};
    pr.sigma = b.prior_sweep;
    pr.metric = y;
    pr.thr = [threshold(b.prior_sweep, y, 1e-3), threshold(b.prior_sweep, y, 3e-3)];
    pr.no_prior = s0.metric(1);
    res.prior(end+1) = pr;
    fprintf('prior sweep %-28s: <= 1 mrad up to %g, <= 3 mrad up to %g m/s^2\n', pr.name, pr.thr);
end

res.outback = bnd_outback(res, b);
if nargin >= 3 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
end
end

function y = metric(e, b)
s = bnd_var(e, b.dwdt_decision, b.tau_wd);
y = s.metric(1);
end

function x = threshold(sig, y, level)
% Largest prior std with metric <= level (metric increases with the prior std).
ok = y <= level;
if all(ok)
    x = Inf;
elseif ~ok(1)
    x = NaN;
else
    k = find(~ok, 1, 'first');
    a = (level - y(k - 1))/(y(k) - y(k - 1));
    x = exp(log(sig(k - 1)) + a*(log(sig(k)) - log(sig(k - 1))));
end
end
