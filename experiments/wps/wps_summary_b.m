function [R, txt] = wps_summary_b(s, runs, labels)
%WPS_SUMMARY_B WP-S Part B: 3-axis magnetometer ON vs OFF (analysis/decision_criterion_wps.md).
%   [R, txt] = WPS_SUMMARY_B(s, runs, labels), runs{i} the WPS_SIMULATE outputs of
%   one Part B job (level x disturbance; same seeds, sorted), labels{i} its name.
%   R.cfg(i).pol(j): name, med.(est) (1 x 2 at s.t_eval), med_ci.(est), on_off.E0 /
%   on_off.A1 (WPT3_PAIRED of ON against OFF), head_err / tilt_err (median |error|
%   at t_loss, deg) per estimator. txt is the Markdown report.
est = s.b_names;
jt = s.t_eval + 1;
nt = numel(jt);
c3 = struct('boot_n', s.boot_n, 'boot_seed', s.boot_seed);
for i = 1:numel(runs)
    rr = runs{i};
    N = numel(rr);
    cfg.label = labels{i};
    cfg.delta_deg = rr(1).delta*180/pi;
    cfg.N = N;
    for j = 1:numel(rr(1).pol)
        q.name = rr(1).pol(j).name;
        e = struct();
        for k = 1:numel(est)
            ek = zeros(N, nt);
            hd = zeros(N, 1);
            td = zeros(N, 1);
            for n = 1:N
                o = rr(n).pol(j);
                d = o.est.(est{k}).x_hat(:, jt) - o.x_true(:, jt);
                ek(n, :) = sqrt(sum(d.^2, 1));
                xf = o.est.(est{k}).x_hat_full(:, 1);
                tf = o.x_true_full(:, 1);
                hd(n) = abs(wrap_pi(xf(7) - tf(7)))*180/pi;
                td(n) = norm(xf(5:6) - tf(5:6))*180/pi;
            end
            e.(est{k}) = ek;
            pr = wpt3_paired(ek, ek, c3);
            q.med.(est{k}) = pr.med_a;
            q.med_ci.(est{k}) = pr.med_a_ci;
            q.head_err.(est{k}) = median(hd);
            q.tilt_err.(est{k}) = median(td);
        end
        q.on_off.E0 = wpt3_paired(e.E0on, e.E0, c3);
        q.on_off.A1 = wpt3_paired(e.A1on, e.A1, c3);
        if j == 1
            cfg.pol = q;
        else
            cfg.pol(j) = q;
        end
    end
    if i == 1
        R.cfg = cfg;
    else
        R.cfg(i) = cfg;
    end
    clear cfg q;
end
txt = report(R, est);
end

function txt = report(R, est)
L = {};
L{end+1} = 'WP-S Part B: 3-axis magnetometer in the estimator ON vs OFF. Criterion analysis/decision_criterion_wps.md.';
L{end+1} = '';
L{end+1} = '| configuration | disturbance | policy | E0 OFF 60 / 120 s | E0 ON | A1 OFF | A1 ON | E0: 1 - ON/OFF, 60 s; 120 s | A1: 1 - ON/OFF, 60 s; 120 s |';
L{end+1} = '|---|---|---|---|---|---|---|---|---|';
for i = 1:numel(R.cfg)
    c = R.cfg(i);
    for j = 1:numel(c.pol)
        q = c.pol(j);
        m = cellfun(@(e) sprintf('%.1f / %.1f', q.med.(e)), {'E0', 'E0on', 'A1', 'A1on'}, 'UniformOutput', false);
        L{end+1} = sprintf('| %s | %.1f deg | %s | %s | %s | %s | %s | %s | %s |', c.label, c.delta_deg, q.name, m{:}, ...
            red(q.on_off.E0), red(q.on_off.A1)); %#ok<AGROW>
    end
end
L{end+1} = '';
L{end+1} = 'Median heading error / tilt error at t_loss [deg]:';
L{end+1} = '';
L{end+1} = ['| configuration | disturbance | policy | ' strjoin(est, ' | ') ' |'];
L{end+1} = ['|---|---|---|' repmat('---|', 1, numel(est))];
for i = 1:numel(R.cfg)
    c = R.cfg(i);
    for j = 1:numel(c.pol)
        q = c.pol(j);
        m = cellfun(@(e) sprintf('%.2f / %.2f', q.head_err.(e), q.tilt_err.(e)), est, 'UniformOutput', false);
        L{end+1} = sprintf('| %s | %.1f deg | %s | %s |', c.label, c.delta_deg, q.name, strjoin(m, ' | ')); %#ok<AGROW>
    end
end
txt = strjoin(L, sprintf('\n'));
end

function t = red(o)
t = sprintf('%+.0f%% [%+.0f, %+.0f]; %+.0f%% [%+.0f, %+.0f]', 100*o.red(1), 100*o.red_ci(:, 1), 100*o.red(2), 100*o.red_ci(:, 2));
end
