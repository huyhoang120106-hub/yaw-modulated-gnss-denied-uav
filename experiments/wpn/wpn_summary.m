function S = wpn_summary(o)
%WPN_SUMMARY WP-N tables and decision (analysis/decision_criterion_wpn.md).
%   S = WPN_SUMMARY() reads results/wpn_test_<case>_part*.mat (WPN_RUN) and
%   results/wpn_net.mat (WPN_TRAIN); writes results/wpn_summary.md and .mat. Per drag
%   case, method and time after t_loss: median and 95th percentile of TSE, NSE, FTE with
%   percentile-bootstrap 95% CIs (seeds resampled, n.boot_n, RAND_STREAM(n.boot_seed));
%   the paired reduction 1 - med TSE(N4) / med TSE(Nx); the decision of the criterion;
%   the RMS wind-estimate error of each method after t_det. A branch that diverged
%   (WPN_SIMULATE) has infinite errors from its divergence on (criterion amendment 2);
%   divergences are counted per method.
%   S = WPN_SUMMARY(o) (WP-N diagnostic): o.tag (result files wpn_<tag>_<case>_part*),
%   o.methods, o.net (network file in results/), o.out (output name in results/). The
%   decision is still N4 against N0-N3; other methods (N4b) get their own paired table.
if nargin < 1
    o = struct();
end
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
n = wpn_params(p);
o = fill(o, struct('tag', 'test', 'methods', {n.methods}, 'net', 'wpn_net', 'out', 'wpn_summary'));
L = load(fullfile(root, 'results', [o.net '.mat']));
M = L.M;
mt = o.methods;
nm = numel(mt);
te = n.t_eval;
nt = numel(te);
names = struct('N0', 'no compensation', 'N1', 'DOB', 'N2', 'EKF + drag model', 'N3', 'Dryden-Kalman predictor', 'N4', 'NN', ...
    'N4b', 'NN control only (diagnostic)');
iN4 = find(strcmp(mt, 'N4'));
icmp = find(ismember(mt, {'N0', 'N1', 'N2', 'N3'}));
L = {};
L{end + 1} = '# WP-N summary (criterion analysis/decision_criterion_wpn.md)';
L{end + 1} = '';
L{end + 1} = sprintf(['Network: %d parameters, best epoch %d; bound %.3f rad; validation RMS %.4f rad (R^2 %.3f), ' ...
    'after t_loss %.4f (R^2 %.3f). DOB bandwidth %.1f rad/s (training RMS %s for %s rad/s), validation RMS %.4f rad. ' ...
    'Validation wind RMS after t_loss: NN %.2f m/s, DOB %.2f m/s.'], M.n_params, M.hist.best_epoch, M.bound, ...
    M.val.rms, M.val.r2, M.val.rms_post, M.val.r2_post, M.omega_d, mat2str(M.dob_rms, 3), mat2str(n.dob_omega), ...
    M.val.dob_rms, M.val.wind_rms_N, M.val.wind_rms_D);
S.net = M;
for c = 1:numel(n.drag_cases)
    dc = n.drag_cases{c};
    runs = load_runs(root, o.tag, dc);
    if isempty(runs)
        continue;
    end
    ns = numel(runs);
    E = struct();
    for q = {'TSE', 'NSE', 'FTE'}
        E.(q{1}) = zeros(ns, nt, nm);
    end
    W = zeros(ns, nm);
    ndiv = zeros(1, nm);
    for s = 1:ns
        for m = 1:nm
            r = runs(s).res.(mt{m});
            for k = 1:nt
                j = find(abs(n.log_tau - te(k)) < 1e-9);
                E.TSE(s, k, m) = norm(r.x_true(:, j) - r.p_ref(:, j));
                E.NSE(s, k, m) = norm(r.x_true(:, j) - r.x_hat(:, j));
                E.FTE(s, k, m) = norm(r.x_hat(:, j) - r.p_ref(:, j));
            end
            ndiv(m) = ndiv(m) + isfinite(r.diverged);
            jj = n.log_tau >= runs(s).t_det - runs(s).t_loss + 1;
            e = r.w_hat(:, jj) - r.w_true(:, jj);
            e = e(:, all(isfinite(e), 1));
            W(s, m) = sqrt(mean(e(:).^2));
        end
    end
    for q = {'TSE', 'NSE', 'FTE'}
        E.(q{1})(isnan(E.(q{1}))) = Inf;
    end
    rs = rand_stream(n.boot_seed);
    B = ceil(ns*stream_rand(rs, ns, n.boot_n));
    S.(dc).ndiv = ndiv;
    S.(dc).E = E;
    S.(dc).W = W;
    S.(dc).seeds = [runs.seed];
    L{end + 1} = '';
    L{end + 1} = sprintf('## Drag case %s (%d seeds)', dc, ns);
    L{end + 1} = '';
    L{end + 1} = sprintf('Diverged branches (infinite error from then on): %s.', ...
        strjoin(arrayfun(@(m) sprintf('%s %d', mt{m}, ndiv(m)), 1:nm, 'UniformOutput', false), ', '));
    for q = {'TSE', 'NSE', 'FTE'}
        L{end + 1} = '';
        L{end + 1} = sprintf('**%s [m]: median [95%% CI]; 95th percentile [95%% CI].**', q{1});
        L{end + 1} = ['| method | ' strjoin(arrayfun(@(t) sprintf('%d s', t), te, 'UniformOutput', false), ' | ') ' |'];
        L{end + 1} = ['|---|' repmat('---|', 1, nt)];
        for m = 1:nm
            row = sprintf('| %s %s |', mt{m}, names.(mt{m}));
            for k = 1:nt
                x = E.(q{1})(:, k, m);
                [md, cm] = stat(x, B, 50);
                [p95, c95] = stat(x, B, 95);
                row = [row sprintf(' %.1f [%.1f, %.1f]; %.1f [%.1f, %.1f] |', md, cm, p95, c95)]; %#ok<AGROW>
            end
            L{end + 1} = row; %#ok<AGROW>
        end
    end
    % paired reduction of the NN against each method, and the best method per time
    for ix = find(ismember(mt, {'N4', 'N4b'}))
        L{end + 1} = ''; %#ok<AGROW>
        L{end + 1} = sprintf('**TSE: 1 - med(%s)/med(Nx), paired 95%% CI.**', mt{ix}); %#ok<AGROW>
        L{end + 1} = ['| against | ' strjoin(arrayfun(@(t) sprintf('%d s', t), te, 'UniformOutput', false), ' | ') ' |']; %#ok<AGROW>
        L{end + 1} = ['|---|' repmat('---|', 1, nt)]; %#ok<AGROW>
        lo = zeros(numel(icmp), nt);
        for a = 1:numel(icmp)
            m = icmp(a);
            row = sprintf('| %s |', mt{m});
            for k = 1:nt
                [rd, ci] = paired(E.TSE(:, k, ix), E.TSE(:, k, m), B);
                lo(a, k) = ci(1);
                row = [row sprintf(' %+.0f%% [%+.0f, %+.0f] |', 100*rd, 100*ci)]; %#ok<AGROW>
            end
            L{end + 1} = row; %#ok<AGROW>
        end
        if ix == iN4
            red_lo = lo;
        end
    end
    S.(dc).red_lo = red_lo;
    k60 = find(te == 60);
    k120 = find(te == 120);
    S.(dc).nn_wins = all(all(red_lo(:, [k60 k120]) > 0));
    L{end + 1} = '';
    L{end + 1} = '**Best method by median TSE (ties: paired CI of 1 - med(best)/med(X) includes 0).**';
    for k = 1:nt
        md = squeeze(median(E.TSE(:, k, :), 1));
        [~, b] = min(md);
        ties = {};
        for m = setdiff(1:nm, b)
            [~, ci] = paired(E.TSE(:, k, b), E.TSE(:, k, m), B);
            if ci(1) <= 0
                ties{end + 1} = mt{m}; %#ok<AGROW>
            end
        end
        L{end + 1} = sprintf('- %d s: %s (%s), ties: %s', te(k), mt{b}, names.(mt{b}), strjoin_or(ties)); %#ok<AGROW>
    end
    L{end + 1} = '';
    L{end + 1} = sprintf('**Wind-estimate RMS error after t_det [m/s], median over seeds:** %s', ...
        strjoin(arrayfun(@(m) sprintf('%s %.2f', mt{m}, med_or_nan(W(isfinite(W(:, m)), m))), 1:nm, 'UniformOutput', false), ', '));
end
L{end + 1} = '';
L{end + 1} = '## Decision';
if isfield(S, 'main')
    if S.main.nn_wins
        L{end + 1} = '- **The NN is useful** (main case: TSE reduction CI above 0 against N0-N3 at 60 and 120 s).';
    else
        L{end + 1} = '- **The NN is not useful** by the criterion (main case: not significantly better than every other method at both 60 and 120 s).';
    end
    rob = all(cellfun(@(dc) isfield(S, dc) && S.(dc).nn_wins, n.drag_cases));
    L{end + 1} = sprintf('- Robust to the drag-model error (D-, D+ as well): %s.', yesno(rob));
end
S.lines = L;
fid = fopen(fullfile(root, 'results', [o.out '.md']), 'w');
fprintf(fid, '%s\n', L{:});
fclose(fid);
save(fullfile(root, 'results', [o.out '.mat']), 'S', '-v7');
fprintf('%s\n', L{:});
end

function [v, ci] = stat(x, B, pct)
% Percentile of x and its percentile-bootstrap 95% CI.
v = pctl(x, pct);
bs = zeros(1, size(B, 2));
for b = 1:size(B, 2)
    bs(b) = pctl(x(B(:, b)), pct);
end
ci = [pctl(bs, 2.5), pctl(bs, 97.5)];
end

function [rd, ci] = paired(a, b, B)
% 1 - med(a)/med(b) and its paired bootstrap 95% CI.
rd = 1 - median(a)/median(b);
bs = zeros(1, size(B, 2));
for k = 1:size(B, 2)
    bs(k) = 1 - median(a(B(:, k)))/median(b(B(:, k)));
end
ci = [pctl(bs, 2.5), pctl(bs, 97.5)];
end

function v = pctl(x, pct)
% Percentile by linear interpolation between order statistics (as PRCTILE, method 5).
x = sort(x(:));
nx = numel(x);
r = pct/100*nx + 0.5;
r = min(max(r, 1), nx);
lo = floor(r);
hi = ceil(r);
if x(hi) == x(lo)
    v = x(lo);
else
    v = x(lo) + (r - lo)*(x(hi) - x(lo));
end
end

function s = strjoin_or(c)
if isempty(c)
    s = 'none';
else
    s = strjoin(c, ', ');
end
end

function s = yesno(b)
if b
    s = 'yes';
else
    s = 'no';
end
end

function v = med_or_nan(x)
% Median, NaN for no data (a method without a wind estimate).
if isempty(x)
    v = NaN;
else
    v = median(x);
end
end

function o = fill(o, d)
% Default fields of d where o lacks them.
fd = fieldnames(d);
for i = 1:numel(fd)
    if ~isfield(o, fd{i})
        o.(fd{i}) = d.(fd{i});
    end
end
end

function runs = load_runs(root, tag, dc)
% All parts of one drag case, ordered by seed.
fs = dir(fullfile(root, 'results', sprintf('wpn_%s_%s_part*.mat', tag, dc)));
runs = struct([]);
for i = 1:numel(fs)
    S = load(fullfile(fs(i).folder, fs(i).name));
    if isempty(runs)
        runs = S.runs;
    else
        runs = [runs, S.runs]; %#ok<AGROW>
    end
end
if ~isempty(runs)
    [~, o] = sort([runs.seed]);
    runs = runs(o);
end
end
