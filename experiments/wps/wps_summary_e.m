function [R, txt] = wps_summary_e(s, runs, kc)
%WPS_SUMMARY_E WP-S Part E: landing recalibration (analysis/decision_criterion_wps_E.md).
%   [R, txt] = WPS_SUMMARY_E(s, runs, kc), runs{l} the Part E outputs of level
%   s.levels{l} (pol(1) = no landing, then the landing variants), kc(l) the Part C
%   k(t) of the cell <level>_su150 (fields knots, k). Per level and variant:
%     before / after: median |error| at t_l and at lift-off (position, velocity,
%     tilt [deg], accelerometer bias, gyro bias z [deg/h]) for E0 and A1;
%     vs: WPT3_PAIRED of the landing errors at s.t_eval against no landing;
%     ts: T_safe(50 m) of A1 with kc (median, IQR) and the coverage of kc at
%     s.t_eval (with CP intervals), also for no landing.
est = {'E0', 'A1'};
c3 = s.t.c3;
cb = struct('boot_n', s.boot_n, 'boot_seed', s.boot_seed);
jt = s.t_eval + 1;
tau = s.log_tau;
width = c3.widths(end);
for l = 1:numel(runs)
    rr = runs{l};
    N = numel(rr);
    kt = interp1(kc(l).knots, kc(l).k, tau);
    for j = 1:numel(rr(1).pol)
        v.name = rr(1).pol(j).name;
        for k = 1:2
            ek = zeros(N, numel(jt));
            ba = NaN(N, 2, 5);
            d2 = zeros(N, numel(tau));
            lm = zeros(N, numel(tau));
            ef = zeros(N, numel(tau));
            for n = 1:N
                o = rr(n).pol(j);
                x = o.est.(est{k});
                ek(n, :) = sqrt(sum((x.x_hat(:, jt) - o.x_true(:, jt)).^2, 1));
                d = x.x_hat_land - o.x_true_land;
                if all(isfinite(d(:)))
                    ba(n, :, :) = reshape([sqrt(sum(d(1:2, :).^2, 1)); sqrt(sum(d(3:4, :).^2, 1)); ...
                        sqrt(sum(d(5:6, :).^2, 1))*180/pi; sqrt(sum(d(8:9, :).^2, 1)); abs(d(12, :))*180/pi*3600].', 1, 2, 5);
                end
                for t = 1:numel(tau)
                    e = x.x_hat(:, t) - o.x_true(:, t);
                    P = x.Ppp(:, :, t);
                    d2(n, t) = e.'*(P\e);
                    lm(n, t) = max(eig((P + P.')/2));
                    ef(n, t) = norm(e);
                end
            end
            v.err.(est{k}) = ek;
            v.before_after.(est{k}) = squeeze(median(ba, 1));     % 2 (t_l, lift-off) x 5
            if k == 2
                hit = d2(:, jt)./kt(jt).^2 <= c3.c2.chi2_2_95;
                v.cover = mean(hit, 1);
                v.cover_ci = [wpc2_cp(sum(hit(:, 1)), N, c3.cp_alpha).', wpc2_cp(sum(hit(:, 2)), N, c3.cp_alpha).'];
                v.validated = all(v.cover >= c3.cover) && all(v.cover_ci(1, :) >= c3.cp_lower_min);
                r95 = kt.*sqrt(c3.c2.chi2_2_95*lm);
                ts = inf(N, 1);
                for n = 1:N
                    q = find(r95(n, :) >= width, 1, 'first');
                    if ~isempty(q)
                        ts(n) = tau(q);
                    end
                end
                st = sort(ts);
                v.ts = struct('w', width, 'med', st(ceil(0.5*N)), 'p25', st(max(1, ceil(0.25*N))), 'p75', st(ceil(0.75*N)), ...
                    'cens', mean(~isfinite(ts)), 'fc', mean(arrayfun(@(n) any(ef(n, tau < ts(n)) > width), 1:N)));
            end
        end
        if j == 1
            g.var = v;
        else
            g.var(j) = v;
        end
    end
    for j = 1:numel(g.var)
        for k = 1:2
            g.var(j).vs.(est{k}) = wpt3_paired(g.var(j).err.(est{k}), g.var(1).err.(est{k}), cb);
        end
    end
    g.level = s.levels{l};
    g.N = N;
    if l == 1
        R.lv = g;
    else
        R.lv(l) = g;
    end
    clear g v;
end
txt = report(R, s);
end

function txt = report(R, s)
L = {};
L{end+1} = sprintf('WP-S Part E: landing recalibration (10 s on the ground, zero-velocity update + leveling, no position reset). Criterion analysis/decision_criterion_wps_E.md. %d seeds per level.', R.lv(1).N);
nm = {'position [m]', 'velocity [m/s]', 'tilt [deg]', 'acc. bias [m/s^2]', 'gyro bias z [deg/h]'};
for l = 1:numel(R.lv)
    g = R.lv(l);
    L{end+1} = '';
    L{end+1} = sprintf('**%s: median |error| before (at t_l) / after (at lift-off).**', g.level);
    L{end+1} = '';
    L{end+1} = ['| variant | estimator |' sprintf(' %s |', nm{:})];
    L{end+1} = ['|---|---|' repmat('---|', 1, numel(nm))];
    for j = 2:numel(g.var)
        for e = {'E0', 'A1'}
            b = g.var(j).before_after.(e{1});
            c = arrayfun(@(i) sprintf('%.3g / %.3g', b(1, i), b(2, i)), 1:numel(nm), 'UniformOutput', false);
            L{end+1} = sprintf('| %s | %s | %s |', g.var(j).name, e{1}, strjoin(c, ' | ')); %#ok<AGROW>
        end
    end
    L{end+1} = '';
    L{end+1} = sprintf('**%s: position error after t_loss, median [m] (95%% CI), and 1 - landing/no landing (paired 95%% CI).**', g.level);
    L{end+1} = '';
    L{end+1} = '| variant | E0 60 s | E0 120 s | A1 60 s | A1 120 s |';
    L{end+1} = '|---|---|---|---|---|';
    for j = 1:numel(g.var)
        c = {};
        for e = {'E0', 'A1'}
            o = g.var(j).vs.(e{1});
            for t = 1:2
                c{end+1} = sprintf('%.1f [%.1f, %.1f], %+.0f%% [%+.0f, %+.0f]', o.med_a(t), o.med_a_ci(:, t), 100*o.red(t), 100*o.red_ci(:, t)); %#ok<AGROW>
            end
        end
        L{end+1} = sprintf('| %s | %s |', g.var(j).name, strjoin(c, ' | ')); %#ok<AGROW>
    end
    L{end+1} = '';
    L{end+1} = sprintf('**%s: T_safe(50 m) of A1 with the Part C k(t)** (median [IQR], censored; false confidence; coverage of k(t) at 60 / 120 s [CP 95%%]).', g.level);
    L{end+1} = '';
    L{end+1} = '| variant | T_safe(50 m) [s] | false confidence | coverage 60 s | coverage 120 s | validated |';
    L{end+1} = '|---|---|---|---|---|---|';
    for j = 1:numel(g.var)
        v = g.var(j);
        L{end+1} = sprintf('| %s | %s [%s, %s], %.0f%% | %.1f%% | %.1f%% [%.1f, %.1f] | %.1f%% [%.1f, %.1f] | %s |', v.name, f(v.ts.med), f(v.ts.p25), f(v.ts.p75), ...
            100*v.ts.cens, 100*v.ts.fc, 100*v.cover(1), 100*v.cover_ci(:, 1), 100*v.cover(2), 100*v.cover_ci(:, 2), yn(v.validated)); %#ok<AGROW>
    end
end
txt = strjoin(L, sprintf('\n'));
end

function q = f(x)
if isinf(x)
    q = '> 120';
else
    q = sprintf('%.0f', x);
end
end

function q = yn(b)
if b
    q = 'YES';
else
    q = 'no';
end
end
