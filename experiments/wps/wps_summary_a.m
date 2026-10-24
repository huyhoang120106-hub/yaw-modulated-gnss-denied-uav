function [R, txt] = wps_summary_a(s, runs)
%WPS_SUMMARY_A WP-S Part A: sweep policies (analysis/decision_criterion_wps.md).
%   [R, txt] = WPS_SUMMARY_A(s, runs), s = WPS_PARAMS, runs{l} the WPS_SIMULATE
%   outputs of level s.levels{l} (same seeds, sorted, every policy). Returns per
%   level l (R.lv(l)):
%     names (policies), e.(est) (N x numel(names) x 2 errors at s.t_eval),
%     med.(est), med_ci.(est) (numel(names) x 2, 2 x numel(names) x 2),
%     vs_p0.(est), vs_e0p0.(est) (WPT3_PAIRED against P0 of the same estimator /
%     E0 under P0, per policy), h1frac.(est) (rho, ci, ok per policy and tau),
%     since (P2: bins, pooled and per T), cost (mean over the seeds, per policy)
%   and the choice R.best (all candidates), R.best_b (P2-P4), with R.score, R.ties.
%   txt is the Markdown report.
est = {'E0', 'A1'};
nt = numel(s.t_eval);
jt = s.t_eval + 1;                  % log columns (s.log_tau = 0:120)
c3 = struct('boot_n', s.boot_n, 'boot_seed', s.boot_seed);
for l = 1:numel(runs)
    rr = runs{l};
    N = numel(rr);
    names = {rr(1).pol.name};
    np = numel(names);
    g.level = s.levels{l};
    g.names = names;
    g.N = N;
    g.seeds = [rr.seed];
    g.t_loss = [rr.t_loss];
    for k = 1:2
        e = zeros(N, np, nt);
        for i = 1:N
            for j = 1:np
                o = rr(i).pol(j);
                d = o.est.(est{k}).x_hat(:, jt) - o.x_true(:, jt);
                e(i, j, :) = sqrt(sum(d.^2, 1));
            end
        end
        g.e.(est{k}) = e;
    end
    i0 = find(strcmp(names, 'P0'));
    ih = find(strcmp(names, 'H1'));
    rs = rand_stream(s.boot_seed);
    B = ceil(N*stream_rand(rs, N, s.boot_n));
    lo = max(1, round(0.025*s.boot_n));
    hi = round(0.975*s.boot_n);
    for k = 1:2
        e = g.e.(est{k});
        e00 = g.e.E0(:, i0, :);
        g.med.(est{k}) = squeeze(median(e, 1));
        for j = 1:np
            a = reshape(e(:, j, :), N, nt);
            g.vs_p0.(est{k})(j) = wpt3_paired(a, reshape(e(:, i0, :), N, nt), c3);
            g.vs_e0p0.(est{k})(j) = wpt3_paired(a, reshape(e00, N, nt), c3);
            g.med_ci.(est{k})(:, j, :) = reshape(g.vs_p0.(est{k})(j).med_a_ci, 2, 1, nt);
        end
        for j = 1:np
            % fraction of the H1 gain retained: (m0 - m)/(m0 - mH), same resamples
            rho = zeros(1, nt);
            ci = zeros(2, nt);
            ok = false(1, nt);
            for t = 1:nt
                x0 = e(:, i0, t);
                x = e(:, j, t);
                xh = e(:, ih, t);
                rho(t) = (median(x0) - median(x))/(median(x0) - median(xh));
                v = sort((median(x0(B), 1) - median(x(B), 1))./(median(x0(B), 1) - median(xh(B), 1)));
                ci(:, t) = [v(lo); v(hi)];
                ok(t) = g.vs_p0.(est{k})(ih).red_ci(1, t) > 0;
            end
            g.h1frac.(est{k})(j) = struct('rho', rho, 'ci', ci, 'ok', ok);
        end
    end
    % cost (mean over the seeds)
    for j = 1:np
        cs = arrayfun(@(r) r.pol(j).cost, rr);
        g.cost(j) = struct('duty', mean([cs.duty]), 'rot_rev_h', mean([cs.rot_rev_h]), ...
            'dev_rms_deg', mean([cs.dev_rms_deg]), 'energy_J_h', mean([cs.energy_J_h]), ...
            'post_rot_rev', mean([cs.post_rot_rev]), 'post_energy_J', mean([cs.post_energy_J]));
    end
    % error vs time since the last sweep (P2, against P1 on the same seeds)
    i1 = find(strcmp(names, 'P1'));
    ip2 = find(strncmp(names, 'P2_', 3));
    sv = zeros(N, numel(ip2));
    for jj = 1:numel(ip2)
        sv(:, jj) = arrayfun(@(r) r.pol(ip2(jj)).since, rr).';
    end
    g.since.values = sv;
    g.since.names = names(ip2);
    groups = [{ip2}, num2cell(ip2)];
    gnames = [{'P2 (all T)'}, names(ip2)];
    nb = numel(s.since_bins);
    for gi = 1:numel(groups)
        cols = find(ismember(ip2, groups{gi}));
        sx = sv(:, cols);
        for k = 1:2
            e = g.e.(est{k});
            a = reshape(e(:, ip2(cols), :), [], nt);
            b = repmat(reshape(e(:, i1, :), N, nt), numel(cols), 1);
            ss = sx(:);
            for bi = 1:nb
                if bi < nb
                    in = ss >= s.since_bins(bi) & ss < s.since_bins(bi + 1);
                    lab = sprintf('[%g, %g)', s.since_bins(bi), s.since_bins(bi + 1));
                    if bi == nb - 1
                        in = ss >= s.since_bins(bi) & ss <= s.since_bins(bi + 1);
                        lab = sprintf('[%g, %g]', s.since_bins(bi), s.since_bins(bi + 1));
                    end
                else
                    in = isnan(ss);
                    lab = 'none';
                end
                bin = struct('group', gnames{gi}, 'bin', lab, 'n', sum(in), 'med', NaN(1, nt), 'med_p1', NaN(1, nt), ...
                    'red', NaN(1, nt), 'red_ci', NaN(2, nt));
                if sum(in) >= 2
                    pr = wpt3_paired(a(in, :), b(in, :), c3);
                    bin.med = pr.med_a;
                    bin.med_p1 = pr.med_b;
                    bin.red = pr.red;
                    bin.red_ci = pr.red_ci;
                end
                g.since.(est{k})(gi, bi) = bin;
            end
        end
    end
    g.since.pairs = struct('s', sv(:), 'ratio_A1', reshape(g.e.A1(:, ip2, 2)./repmat(g.e.A1(:, i1, 2), 1, numel(ip2)), [], 1), ...
        'ratio_E0', reshape(g.e.E0(:, ip2, 2)./repmat(g.e.E0(:, i1, 2), 1, numel(ip2)), [], 1), ...
        'T', reshape(repmat(cellfun(@(n) sscanf(n, 'P2_%d'), names(ip2)), N, 1), [], 1));
    if l == 1
        R.lv = g;
    else
        R.lv(l) = g;
    end
    clear g;
end
R.sigma = s.sigma;
[R.best, R.score, R.ties] = choose(R, s.candidates, s);
[R.best_b, R.score_b, R.ties_b] = choose(R, s.candidates_b, s);
txt = report(R, s);
end

function [best, score, ties] = choose(R, cand, s)
% Criterion: lowest geometric mean of med(A1, P, 120 s)/med(A1, P0, 120 s) over the
% levels; ties = not significantly worse than the best in every level; lowest cost.
names = R.lv(1).names;
nt = numel(s.t_eval);
score = zeros(1, numel(cand));
for c = 1:numel(cand)
    j = find(strcmp(names, cand{c}));
    v = arrayfun(@(g) g.med.(s.score_est)(j, nt)/g.med.(s.score_est)(strcmp(names, 'P0'), nt), R.lv);
    score(c) = exp(mean(log(v)));
end
[~, b] = min(score);
jb = find(strcmp(names, cand{b}));
c3 = struct('boot_n', s.boot_n, 'boot_seed', s.boot_seed);
tie = false(1, numel(cand));
for c = 1:numel(cand)
    j = find(strcmp(names, cand{c}));
    t = true;
    for l = 1:numel(R.lv)
        e = R.lv(l).e.(s.score_est);
        pr = wpt3_paired(e(:, jb, nt), e(:, j, nt), c3);    % 1 - med(B)/med(P)
        t = t && pr.red_ci(1) <= 0;
    end
    tie(c) = t;
end
ties = cand(tie);
% lowest cost among the best and its ties (mean over the levels)
key = zeros(numel(cand), 3);
for c = 1:numel(cand)
    j = find(strcmp(names, cand{c}));
    key(c, :) = [mean(arrayfun(@(g) g.cost(j).rot_rev_h, R.lv)), mean(arrayfun(@(g) g.cost(j).post_rot_rev, R.lv)), ...
        mean(arrayfun(@(g) g.cost(j).dev_rms_deg, R.lv))];
end
idx = find(tie);
[~, o] = sortrows(key(idx, :));
best = cand{idx(o(1))};
end

function txt = report(R, s)
L = {};
L{end+1} = sprintf('WP-S Part A. Criterion analysis/decision_criterion_wps.md. sigma_u = %.1f m/s, %d paired seeds, t_loss uniform in [%g, %g] s.', ...
    s.sigma, R.lv(1).N, s.t_loss_range);
for l = 1:numel(R.lv)
    g = R.lv(l);
    L{end+1} = '';
    L{end+1} = sprintf('**%s: median error [m] at 60 / 120 s after t_loss (95%% CI).**', g.level);
    L{end+1} = '';
    L{end+1} = '| policy | E0 60 s | E0 120 s | A1 60 s | A1 120 s |';
    L{end+1} = '|---|---|---|---|---|';
    for j = 1:numel(g.names)
        L{end+1} = sprintf('| %s | %s | %s | %s | %s |', g.names{j}, mc(g, 'E0', j, 1), mc(g, 'E0', j, 2), mc(g, 'A1', j, 1), mc(g, 'A1', j, 2)); %#ok<AGROW>
    end
    L{end+1} = '';
    L{end+1} = sprintf('**%s: gains (1 - X/ref, paired 95%% CI) and fraction of the H1 gain retained, 60 s / 120 s.**', g.level);
    L{end+1} = '';
    L{end+1} = '| policy | A1 vs P0 (A1) | E0 vs P0 (E0) | A1 vs E0-fixed-heading | E0 vs E0-fixed-heading | H1 fraction A1 | H1 fraction E0 |';
    L{end+1} = '|---|---|---|---|---|---|---|';
    for j = 1:numel(g.names)
        L{end+1} = sprintf('| %s | %s | %s | %s | %s | %s | %s |', g.names{j}, red(g.vs_p0.A1(j)), red(g.vs_p0.E0(j)), ...
            red(g.vs_e0p0.A1(j)), red(g.vs_e0p0.E0(j)), frac(g.h1frac.A1(j)), frac(g.h1frac.E0(j))); %#ok<AGROW>
    end
end
g = R.lv(1);
L{end+1} = '';
L{end+1} = '**Cost of the heading reference** (mean over the seeds; before t_det, then the first 120 s after the loss).';
L{end+1} = '';
L{end+1} = '| policy | duty before loss | rotation [rev/h] | RMS heading deviation [deg] | yaw energy proxy [J/h] | rotation after loss [rev] | energy after loss [J] |';
L{end+1} = '|---|---|---|---|---|---|---|';
for j = 1:numel(g.names)
    c = g.cost(j);
    L{end+1} = sprintf('| %s | %.1f%% | %.1f | %.1f | %.2f | %.1f | %.2f |', g.names{j}, 100*c.duty, c.rot_rev_h, c.dev_rms_deg, ...
        c.energy_J_h, c.post_rot_rev, c.post_energy_J); %#ok<AGROW>
end
for l = 1:numel(R.lv)
    g = R.lv(l);
    L{end+1} = '';
    L{end+1} = sprintf('**%s: error vs time since the last sweep (P2, against P1 on the same seeds).** n, median A1 error P2 / P1 [m] and 1 - P2/P1 (95%% CI), at 60 s; 120 s.', g.level);
    L{end+1} = '';
    L{end+1} = '| group | since last sweep [s] | n | A1 60 s: P2 / P1, red. | A1 120 s: P2 / P1, red. | E0 120 s: P2 / P1, red. |';
    L{end+1} = '|---|---|---|---|---|---|';
    sa = g.since.A1;
    se = g.since.E0;
    for gi = 1:size(sa, 1)
        for bi = 1:size(sa, 2)
            a = sa(gi, bi);
            b = se(gi, bi);
            L{end+1} = sprintf('| %s | %s | %d | %s | %s | %s |', a.group, a.bin, a.n, sb(a, 1), sb(a, 2), sb(b, 2)); %#ok<AGROW>
        end
    end
end
L{end+1} = '';
L{end+1} = sprintf('**Choice** (A1 at 120 s, geometric mean over %s of med(P)/med(P0); ties = not significantly worse than the best in every level; then the lowest cost):', strjoin(s.levels, ', '));
L{end+1} = '';
L{end+1} = sprintf('- all realistic policies: score %s; ties with the lowest score: %s; **chosen: %s**', ...
    strjoin(cellfun(@(n, v) sprintf('%s %.3f', n, v), s.candidates, num2cell(R.score), 'UniformOutput', false), ', '), strjoin(R.ties, ', '), R.best);
L{end+1} = sprintf('- P2-P4 (Part B): ties %s; **chosen: %s**', strjoin(R.ties_b, ', '), R.best_b);
txt = strjoin(L, sprintf('\n'));
end

function t = mc(g, e, j, k)
t = sprintf('%.1f [%.1f, %.1f]', g.med.(e)(j, k), g.med_ci.(e)(1, j, k), g.med_ci.(e)(2, j, k));
end

function t = red(o)
t = sprintf('%+.0f%% [%+.0f, %+.0f]; %+.0f%% [%+.0f, %+.0f]', 100*o.red(1), 100*o.red_ci(:, 1), 100*o.red(2), 100*o.red_ci(:, 2));
end

function t = frac(f)
p = cell(1, 2);
for k = 1:2
    if f.ok(k)
        p{k} = sprintf('%.2f [%.2f, %.2f]', f.rho(k), f.ci(:, k));
    else
        p{k} = 'n/a';
    end
end
t = strjoin(p, '; ');
end

function t = sb(b, k)
if b.n < 2
    t = '-';
else
    t = sprintf('%.0f / %.0f, %+.0f%% [%+.0f, %+.0f]', b.med(k), b.med_p1(k), 100*b.red(k), 100*b.red_ci(:, k));
end
end
