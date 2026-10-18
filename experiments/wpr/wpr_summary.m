function [S, txt] = wpr_summary(res, md_file)
%WPR_SUMMARY Decision tables of WP-R (criterion: analysis/decision_criterion_wpr.md).
%   [S, txt] = WPR_SUMMARY(res, md_file), res from WPR_MONTE_CARLO / WPR_MERGE;
%   md_file (optional) receives the Markdown text txt. S.(name) per estimator:
%     med, rms (1 x 2): current horizontal error at t_eval [m]
%     red (1 x 2): 1 - median/median(E0); useful: red >= w.useful_min at both
%     ratio_med, ratio_ci (2 x 2): paired per-seed ratio to E0, median and
%       bootstrap 95% interval (columns: t_eval)
%     past_med, past_red: median past-path RMS [m] and 1 - median/median(E0)
%     nees (1 x 2): mean NEES of the current horizontal position (2 dof)
%     gap (1 x 2): (rms - PCRB)/PCRB
%     ms_step, s_smooth, s_run: filter ms per step, s per smoother run, s per run
%     trig_frac, trig_med: E2, E3 trigger rate and median trigger time [s]
%   S.pcrb (1 x 2), S.best (names), S.no_learning, S.conclusion, S.e1_diff.
w = res.w;
names = res.names;
R = res.runs;
N = numel(R);
ne = numel(w.t_eval);
jl = zeros(1, ne);
for i = 1:ne
    jl(i) = find(abs(R(1).t - (R(1).t_loss + w.t_eval(i))) < 1e-9);
end
jloss = find(abs(R(1).t - R(1).t_loss) < 1e-9);
pc = zeros(N, ne);
for s = 1:N
    for i = 1:ne
        pc(s, i) = trace(R(s).pcrb_Ppp(:, :, jl(i)));
    end
end
S.pcrb = sqrt(mean(pc, 1));
S.N = N;
S.seeds = [R.seed];
rs = rand_stream(w.boot_seed);
B = ceil(N*stream_rand(rs, N, w.boot_n));
for k = 1:numel(names)
    nm = names{k};
    e = zeros(N, ne);
    pa = zeros(N, ne);
    nees = zeros(N, ne);
    tf = zeros(N, 1);
    ts = zeros(N, 1);
    tr = zeros(N, 1);
    nr = zeros(N, 1);
    trig = NaN(N, 1);
    it = [];
    for s = 1:N
        o = R(s).est.(nm);
        for i = 1:ne
            d = o.x_hat(1:2, jl(i)) - R(s).x_true(1:2, jl(i));
            e(s, i) = norm(d);
            nees(s, i) = d.'*(o.Ppp(:, :, jl(i))\d);
            pt = R(s).x_true(1:2, jloss:jl(i));
            pa(s, i) = sqrt(mean(sum((o.past{i} - pt).^2, 1)));
        end
        tf(s) = o.time.filter/o.time.steps;
        ts(s) = o.time.smoother;
        nr(s) = o.time.runs;
        tr(s) = o.time.filter + o.time.smoother;
        trig(s) = o.t_trig;
        it = [it, o.iter]; %#ok<AGROW>
    end
    r.e = e;
    r.med = median(e, 1);
    r.rms = sqrt(mean(e.^2, 1));
    r.past = pa;
    r.past_med = median(pa, 1);
    r.nees = mean(nees, 1);
    r.gap = (r.rms - S.pcrb)./S.pcrb;
    r.ms_step = 1e3*median(tf);
    r.s_smooth = sum(ts)/max(sum(nr), 1);
    r.s_run = median(tr);
    r.trig_frac = mean(~isnan(trig));
    r.trig_med = med0(trig(~isnan(trig)));
    r.iter_med = med0(it);
    S.(nm) = r;
end
e0 = S.E0.e;
for k = 1:numel(names)
    nm = names{k};
    r = S.(nm);
    r.red = 1 - r.med./S.E0.med;
    r.useful = all(r.red >= w.useful_min);
    r.past_red = 1 - r.past_med./S.E0.past_med;
    q = r.e./e0;
    r.ratio_med = median(q, 1);
    r.ratio_ci = zeros(2, ne);
    for i = 1:ne
        qi = q(:, i);
        bm = sort(median(qi(B), 1));
        r.ratio_ci(:, i) = [bm(max(1, round(0.025*w.boot_n))); bm(round(0.975*w.boot_n))];
    end
    S.(nm) = r;
end
S.e1_diff = max([R.e1_diff]);
% E0 diagnostics: accelerometer-bias residual at t_loss (a logged output, CLAUDE.md),
% mean-wind error at t_loss and at the eval times, drag-scale error at the end
ix = wpr_index();
dg.ba = zeros(N, 1);
dg.ba_n = zeros(N, 1);
dg.wbar = zeros(N, 1 + ne);
dg.kd = zeros(N, 1);
for s = 1:N
    o = R(s).est.E0;
    d = o.x_hat(ix.ba, jloss) - R(s).x_true(ix.ba, jloss);
    dg.ba(s) = norm(d);
    dg.ba_n(s) = norm(d)/sqrt(sum(o.P_diag(ix.ba, jloss)));
    jj = [jloss, jl];
    for i = 1:numel(jj)
        dg.wbar(s, i) = norm(o.x_hat(ix.wbar, jj(i)) - R(s).x_true(ix.wbar, jj(i)));
    end
    dg.kd(s) = max(abs(o.x_hat(ix.kd, end) - R(s).x_true(ix.kd, end)));
end
S.diag = dg;
% best model-based estimator per time (E0-E6) and the learning decision
mb = {'E0', 'E1', 'E2', 'E3', 'E4', 'E5', 'E6'};
S.best = cell(1, ne);
S.best_gap = zeros(1, ne);
for i = 1:ne
    v = cellfun(@(nm) S.(nm).rms(i), mb);
    [~, b] = min(v);
    S.best{i} = mb{b};
    S.best_gap(i) = S.(mb{b}).gap(i);
end
S.no_learning = all(S.best_gap <= w.gap_max);
retro = {'E1', 'E2', 'E3', 'E5'};
use = cellfun(@(nm) S.(nm).useful, retro);
pr = cell2mat(cellfun(@(nm) S.(nm).past_red, retro, 'UniformOutput', false).');
if any(use)
    S.conclusion = sprintf('Retrodiction helps the current position (useful: %s).', strjoin(retro(use), ', '));
elseif any(all(pr >= w.useful_min, 2))
    [~, b] = max(min(pr, [], 2));
    S.conclusion = sprintf('Retrodiction helps only the past path (best %s: past-path RMS %.0f%% / %.0f%% below E0 at %d / %d s; current position: no estimator useful).', ...
        retro{b}, 100*pr(b, 1), 100*pr(b, 2), w.t_eval(1), w.t_eval(2));
else
    S.conclusion = 'Retrodiction helps neither the current position nor the past path (criterion: 20%).';
end

% --- Markdown ------------------------------------------------------------------
L = {};
L{end+1} = sprintf('WP-R, N = %d development seeds (%d-%d); times after t_loss; criterion analysis/decision_criterion_wpr.md.', N, min(S.seeds), max(S.seeds));
L{end+1} = '';
L{end+1} = sprintf('**Conclusion:** %s', S.conclusion);
if S.no_learning
    lt = 'no learning component';
else
    lt = 'a learning component is not excluded';
end
L{end+1} = sprintf('**Gap of the best model-based estimator:** %s %+.0f%% at %d s, %s %+.0f%% at %d s -> %s.', ...
    S.best{1}, 100*S.best_gap(1), w.t_eval(1), S.best{2}, 100*S.best_gap(2), w.t_eval(2), lt);
L{end+1} = sprintf('Position PCRB (RMS over seeds): %.1f m at %d s, %.1f m at %d s. E1 sanity: max |current E1 - E0| = %.3g.', ...
    S.pcrb(1), w.t_eval(1), S.pcrb(2), w.t_eval(2), S.e1_diff);
L{end+1} = '';
L{end+1} = '| estimator | current error median [m] 60 / 120 s | RMS [m] | reduction vs E0 | paired ratio median [95% CI] 60 s ; 120 s | useful | past-path RMS median [m] | past reduction | NEES mean (band [1.48, 2.59]) | gap to PCRB | filter ms/step | s per smoother run | s per run |';
L{end+1} = '|---|---|---|---|---|---|---|---|---|---|---|---|---|';
for k = 1:numel(names)
    nm = names{k};
    r = S.(nm);
    yn = 'no';
    if r.useful
        yn = 'YES';
    end
    if strcmp(nm, 'E0P2')
        yn = [yn ' (logged)'];
    end
    L{end+1} = sprintf('| %s | %.1f / %.1f | %.1f / %.1f | %+.0f%% / %+.0f%% | %.2f [%.2f, %.2f] ; %.2f [%.2f, %.2f] | %s | %.1f / %.1f | %+.0f%% / %+.0f%% | %.2f / %.2f | %+.0f%% / %+.0f%% | %.2f | %.1f | %.0f |', ...
        nm, r.med, r.rms, 100*r.red, r.ratio_med(1), r.ratio_ci(:, 1), r.ratio_med(2), r.ratio_ci(:, 2), yn, ...
        r.past_med, 100*r.past_red, r.nees, 100*r.gap, r.ms_step, r.s_smooth, r.s_run); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = sprintf('Triggers: E2 %.0f%% of runs (median %.0f s after t_loss), E3 %.0f%% (median %.0f s). Gauss-Newton iterations per run (median): E2 %.0f, E3 %.0f, E5 %.0f.', ...
    100*S.E2.trig_frac, S.E2.trig_med, 100*S.E3.trig_frac, S.E3.trig_med, S.E2.iter_med, S.E3.iter_med, S.E5.iter_med);
L{end+1} = sprintf('E0 diagnostics (median over seeds): b_a residual at t_loss %.3f m/s^2 (%.1f x its sqrt(tr P_ba)); mean-wind error %.2f / %.2f / %.2f m/s at t_loss / %d s / %d s; max |kd error| at the end %.2f.', ...
    median(dg.ba), median(dg.ba_n), median(dg.wbar, 1), w.t_eval(1), w.t_eval(2), median(dg.kd));
L{end+1} = 'Runtimes: GNU Octave 8.4 on this machine; relative values only. E0-P2: the Phase 2 18-state EKF (logged, no decision).';
txt = strjoin(L, sprintf('\n'));
if nargin >= 2 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end

function m = med0(v)
% Median, NaN for an empty set.
if isempty(v)
    m = NaN;
else
    m = median(v);
end
end
