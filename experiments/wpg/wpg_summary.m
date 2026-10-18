function [S, txt] = wpg_summary(res, md_file)
%WPG_SUMMARY Decision tables of WP-G (criterion: analysis/decision_criterion_wpg.md).
%   [S, txt] = WPG_SUMMARY(res, md_file), res from WPG_MONTE_CARLO / WPR_MERGE.
%   S.(name): nees_frac (share of the 1 s points in the window whose mean NEES
%   is in the band), nees (mean at t_eval), med, rms (current error at t_eval),
%   red (1 - median/median(E0)), gap, ba_sig (median b_a residual at t_loss in
%   sigma), ba_ok (share of seeds below g.ba_sigma_ok), kd_loss, kd_end (median
%   max-axis kd error), wbar (median mean-wind error at t_loss and t_eval), time (median filter seconds per run), and the three conditions and success (G1-G3).
%   S.pcrb, S.success (WP-G), S.N.
g = res.g;
names = res.names;
R = res.runs;
N = numel(R);
ix = wpr_index();
t = R(1).t;
jloss = find(abs(t - R(1).t_loss) < 1e-9);
ne = numel(g.t_eval);
jl = zeros(1, ne);
for i = 1:ne
    jl(i) = find(abs(t - (R(1).t_loss + g.t_eval(i))) < 1e-9);
end
jw = find(t > R(1).t_loss + g.nees_window(1) + 1e-9 & t <= R(1).t_loss + g.nees_window(2) + 1e-9);
pc = zeros(N, ne);
for s = 1:N
    for i = 1:ne
        pc(s, i) = trace(R(s).pcrb_Ppp(:, :, jl(i)));
    end
end
S.pcrb = sqrt(mean(pc, 1));
S.N = N;
for k = 1:numel(names)
    nm = names{k};
    nees = zeros(N, numel(t));
    e = zeros(N, ne);
    ba = zeros(N, 1);
    kdl = zeros(N, 1);
    kde = zeros(N, 1);
    tf = zeros(N, 1);
    wb = zeros(N, 1 + ne);
    for s = 1:N
        o = R(s).est.(nm);
        d = o.x_hat(1:2, :) - R(s).x_true(1:2, :);
        for j = 1:numel(t)
            nees(s, j) = d(:, j).'*(o.Ppp(:, :, j)\d(:, j));
        end
        e(s, :) = sqrt(sum(d(:, jl).^2, 1));
        db = o.x_hat(ix.ba, jloss) - R(s).x_true(ix.ba, jloss);
        ba(s) = norm(db)/sqrt(sum(o.P_diag(ix.ba, jloss)));
        kdl(s) = max(abs(o.x_hat(ix.kd, jloss) - R(s).x_true(ix.kd, jloss)));
        kde(s) = max(abs(o.x_hat(ix.kd, end) - R(s).x_true(ix.kd, end)));
        tf(s) = o.time;
        jj = [jloss, jl];
        for i = 1:numel(jj)
            wb(s, i) = norm(o.x_hat(ix.wbar, jj(i)) - R(s).x_true(ix.wbar, jj(i)));
        end
    end
    mn = mean(nees, 1);
    r.nees_series = mn;
    r.nees_frac = mean(mn(jw) >= g.nees_band(1) & mn(jw) <= g.nees_band(2));
    r.nees = mn(jl);
    r.e = e;
    r.med = median(e, 1);
    r.rms = sqrt(mean(e.^2, 1));
    r.gap = (r.rms - S.pcrb)./S.pcrb;
    r.ba_sig = median(ba);
    r.ba_ok = mean(ba < g.ba_sigma_ok);
    r.kd_loss = median(kdl);
    r.kd_end = median(kde);
    r.time = median(tf);
    r.wbar = median(wb, 1);
    S.(nm) = r;
end
for k = 1:numel(names)
    nm = names{k};
    r = S.(nm);
    r.red = 1 - r.med./S.E0.med;
    r.c_nees = r.nees_frac >= g.nees_frac_min;
    r.c_gap = all(r.gap <= g.gap_max);
    r.c_err = all(r.red >= g.err_red_min);
    r.success = r.c_nees && r.c_gap && r.c_err;
    S.(nm) = r;
end
S.success = any(cellfun(@(nm) S.(nm).success, g.decide));
ok = g.decide(cellfun(@(nm) S.(nm).success, g.decide));

yn = {'no', 'YES'};
L = {};
L{end+1} = sprintf('WP-G, N = %d seeds (%d-%d); times after t_loss; criterion analysis/decision_criterion_wpg.md.', N, min([R.seed]), max([R.seed]));
L{end+1} = '';
if S.success
    L{end+1} = sprintf('**WP-G: SUCCESS** (%s).', strjoin(ok, ', '));
else
    L{end+1} = '**WP-G: no estimator meets all three conditions.**';
end
L{end+1} = sprintf('Position PCRB (WP-R definition): %.1f m at %d s, %.1f m at %d s. NEES band [%.2f, %.2f], window (%d, %d] s.', ...
    S.pcrb(1), g.t_eval(1), S.pcrb(2), g.t_eval(2), g.nees_band, g.nees_window);
L{end+1} = '';
L{end+1} = sprintf('| estimator | NEES in band [%% of time] | NEES mean %d / %d s | current error median [m] %d / %d s | RMS [m] | reduction vs E0 | gap to PCRB | b_a residual at t_loss [sigma], median (share < 2) | kd error at t_loss / end | conditions NEES / gap / error | success | filter time per run [s] |', g.t_eval, g.t_eval);
L{end+1} = '|---|---|---|---|---|---|---|---|---|---|---|---|';
for k = 1:numel(names)
    nm = names{k};
    r = S.(nm);
    if any(strcmp(nm, g.decide))
        sc = yn{1 + r.success};
    else
        sc = '(not judged)';
    end
    L{end+1} = sprintf('| %s | %.0f%% | %.2f / %.2f | %.1f / %.1f | %.1f / %.1f | %+.0f%% / %+.0f%% | %+.0f%% / %+.0f%% | %.1f (%.0f%%) | %.2f / %.2f | %s / %s / %s | %s | %.0f |', ...
        nm, 100*r.nees_frac, r.nees, r.med, r.rms, 100*r.red, 100*r.gap, r.ba_sig, 100*r.ba_ok, r.kd_loss, r.kd_end, ...
        yn{1 + r.c_nees}, yn{1 + r.c_gap}, yn{1 + r.c_err}, sc, r.time); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = sprintf('Mean-wind error, median [m/s] at t_loss / %d / %d s: %s.', g.t_eval, ...
    strjoin(cellfun(@(nm) sprintf('%s %.2f / %.2f / %.2f', nm, S.(nm).wbar), names, 'UniformOutput', false), '; '));
L{end+1} = 'G3c: logged only (G3 + gyro cross-axis c as consider parameters). Runtimes: GNU Octave 8.4, relative values only.';
txt = strjoin(L, sprintf('\n'));
if nargin >= 2 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
