function S = env1b_summary(set)
%ENV1B_SUMMARY Stage ENV1b summary and the pre-registered selection (analysis/staged/env/ENV1b_criteria.md)
%   from results/env/<set>_*. Writes results/env/<set>_summary.mat and <set>_tables.md; prints the
%   selected variant. set defaults to 'env1b'.
if nargin < 1
    set = 'env1b';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[conds, bank, seeds, e_stop] = env1b_cells();
nm = [{'E0'}, bank];
nr = numel(nm);
epsm = [25 50 100];             % [m] CHECK: ENV1b criteria
nc = numel(conds);
ns = numel(seeds);
D = NaN(nc, ns, nr, numel(epsm));
Cn = false(nc, ns, nr, numel(epsm));
Ee = NaN(nc, ns, nr);           % deviation at the end of the branch, e_stop where a member stopped beyond it
Kd = NaN(nc, ns, nr, 3);        % mean of the two drag scales at 60 / 300 / 600 s after the loss
Gf = NaN(nc, ns);               % kdnis: share of the 1 Hz samples with the drag scale released
stat = zeros(nc, 3);
tag = cell(nc, 1);
tk = [60 300 600];              % [s] CHECK: k_d log times
for ic = 1:nc
    c = conds(ic);
    tag{ic} = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        f = fullfile(od, sprintf('%s_%s_%d.mat', set, tag{ic}, seeds(is)));
        if ~exist(f, 'file')
            stat(ic, 3) = stat(ic, 3) + 1;
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            stat(ic, 2) = stat(ic, 2) + 1;
            continue;
        end
        stat(ic, 1) = stat(ic, 1) + 1;
        e = Z.r.mis.S0(1).env;
        m = env_metrics(e, epsm, 0, e_stop);
        D(ic, is, :, :) = reshape(m.D, [1 1 nr numel(epsm)]);
        Cn(ic, is, :, :) = reshape(m.cens, [1 1 nr numel(epsm)]);
        for ir = 1:nr
            v = e.e(ir, :);
            v(isnan(v)) = e_stop;   % stopped beyond e_stop
            Ee(ic, is, ir) = min(v(end), e_stop);
            for j = 1:3
                q = find(abs(e.t - tk(j)) < 1e-6, 1);
                if ~isempty(q)
                    Kd(ic, is, ir, j) = mean(e.kd(2*ir - 1:2*ir, q));
                end
            end
        end
        ig = find(strcmp(bank, 'kdnis'));
        if ~isempty(ig)
            Gf(ic, is) = mean(e.gate(ig, :));
        end
    end
end
% paired HL ratios of every member against E0 (dimension: cell x member x [eps..., end deviation])
R = struct('hl', NaN(nc, nr, numel(epsm) + 1), 'lo', NaN(nc, nr, numel(epsm) + 1), 'hi', NaN(nc, nr, numel(epsm) + 1));
for ic = 1:nc
    for ir = 2:nr
        for q = 1:numel(epsm) + 1
            if q <= numel(epsm)
                a = D(ic, :, ir, q); b = D(ic, :, 1, q);
                k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(Cn(ic, :, ir, q) & Cn(ic, :, 1, q) & abs(a - b) < 1e-9);
            else
                a = Ee(ic, :, ir); b = Ee(ic, :, 1);
                k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(a >= e_stop & b >= e_stop);
            end
            if sum(k) >= 5
                [~, ~, hl, ci] = wsr_hl(log(a(k)./b(k)));
                R.hl(ic, ir, q) = exp(hl); R.lo(ic, ir, q) = exp(ci(1)); R.hi(ic, ir, q) = exp(ci(2));
            end
        end
    end
end
% timing question (reported): kd against kdall, same layout
ik = find(strcmp(nm, 'kd'));
ia = find(strcmp(nm, 'kdall'));
T = struct('hl', NaN(nc, numel(epsm) + 1), 'lo', NaN(nc, numel(epsm) + 1), 'hi', NaN(nc, numel(epsm) + 1));
for ic = 1:nc
    for q = 1:numel(epsm) + 1
        if q <= numel(epsm)
            a = D(ic, :, ik, q); b = D(ic, :, ia, q);
            k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(Cn(ic, :, ik, q) & Cn(ic, :, ia, q) & abs(a - b) < 1e-9);
        else
            a = Ee(ic, :, ik); b = Ee(ic, :, ia);
            k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(a >= e_stop & b >= e_stop);
        end
        if sum(k) >= 5
            [~, ~, hl, ci] = wsr_hl(log(a(k)./b(k)));
            T.hl(ic, q) = exp(hl); T.lo(ic, q) = exp(ci(1)); T.hi(ic, q) = exp(ci(2));
        end
    end
end
% pre-registered selection among the candidates
cand = {'kd', 'kdwin', 'kdbnd', 'kdnis'};
sel = struct('name', cand, 'harm', 0, 'primary', NaN, 'longrange', NaN, 'admissible', false);
for j = 1:numel(cand)
    ir = find(strcmp(nm, cand{j}));
    hi25 = R.hi(:, ir, 1);
    hi50 = R.hi(:, ir, 2);
    sel(j).harm = sum(hi25 < 1 | hi50 < 1);     % cells where it is significantly worse than E0
    sel(j).primary = nmedian(R.hl(:, ir, 2));   % median over cells of HL D_50 / E0
    sel(j).longrange = nmedian(R.hl(:, ir, 4)); % median over cells of HL end deviation / E0
    sel(j).admissible = sel(j).harm == 0;
end
adm = find([sel.admissible]);
if isempty(adm)
    chosen = 'kd';
    why = 'no candidate without a significantly harmful cell; kd kept (rule 3)';
else
    best = max([sel(adm).primary]);
    near = adm([sel(adm).primary] >= 0.95*best);   % CHECK: within 5 % of the best primary score
    [~, j] = min([sel(near).longrange]);
    chosen = sel(near(j)).name;
    why = sprintf('admissible, primary within 5 %% of the best (%.3f), lowest long-range ratio', best);
end
S = struct('conds', {conds}, 'tag', {tag}, 'names', {nm}, 'eps', epsm, 'D', D, 'cens', Cn, 'Ee', Ee, ...
    'Kd', Kd, 'tk', tk, 'gate_frac', Gf, 'stat', stat, 'R', R, 'timing', T, 'sel', sel, 'chosen', chosen, ...
    'why', why, 'seeds', seeds);
save(fullfile(od, [set '_summary.mat']), 'S', '-v7');
write_tables(S, fullfile(od, [set '_tables.md']));
fprintf('%s: %d flights present, %d infeasible, %d missing\n', set, sum(stat(:, 1)), sum(stat(:, 2)), sum(stat(:, 3)));
for j = 1:numel(sel)
    fprintf('candidate %-6s harm %d  primary (median HL D50/E0) %.3f  long-range (median HL e_end/E0) %.3f\n', ...
        sel(j).name, sel(j).harm, sel(j).primary, sel(j).longrange);
end
fprintf('SELECTED: %s (%s)\n', chosen, why);
end

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function write_tables(S, f)
fid = fopen(f, 'w');
fprintf(fid, '# ENV1b tables (dev, seeds %d-%d, heading held; generated by env1b_summary)\n\n', S.seeds(1), S.seeds(end));
fprintf(fid, '**Selected: %s** (%s)\n\n', S.chosen, S.why);
fprintf(fid, '| candidate | harmful cells | primary: median HL D50 / E0 | long range: median HL e_end / E0 |\n|---|---|---|---|\n');
for j = 1:numel(S.sel)
    fprintf(fid, '| %s | %d | %.3f | %.3f |\n', S.sel(j).name, S.sel(j).harm, S.sel(j).primary, S.sel(j).longrange);
end
lab = {'D25', 'D50', 'D100', 'e_end'};
for q = 1:4
    fprintf(fid, '\n## HL ratio vs E0 [95 %% CI], %s\n\n| cell | n |', lab{q});
    fprintf(fid, ' %s |', S.names{2:end});
    fprintf(fid, '\n|---|---|%s\n', repmat('---|', 1, numel(S.names) - 1));
    for ic = 1:numel(S.tag)
        fprintf(fid, '| %s | %d |', S.tag{ic}, S.stat(ic, 1));
        for ir = 2:numel(S.names)
            fprintf(fid, ' %.2f [%.2f, %.2f] |', S.R.hl(ic, ir, q), S.R.lo(ic, ir, q), S.R.hi(ic, ir, q));
        end
        fprintf(fid, '\n');
    end
end
fprintf(fid, '\n## Timing: kd / kdall (released at the loss vs estimated over the whole flight), HL [95 %% CI]\n\n| cell | D25 | D50 | D100 | e_end |\n|---|---|---|---|---|\n');
for ic = 1:numel(S.tag)
    fprintf(fid, '| %s |', S.tag{ic});
    for q = 1:4
        fprintf(fid, ' %.2f [%.2f, %.2f] |', S.timing.hl(ic, q), S.timing.lo(ic, q), S.timing.hi(ic, q));
    end
    fprintf(fid, '\n');
end
fprintf(fid, '\n## Drag scale (mean of x, y), median over seeds at 60 / 300 / 600 s after the loss; kdnis release share\n\n| cell |');
fprintf(fid, ' %s |', S.names{:});
fprintf(fid, ' kdnis released |\n|---|%s---|\n', repmat('---|', 1, numel(S.names)));
for ic = 1:numel(S.tag)
    fprintf(fid, '| %s |', S.tag{ic});
    for ir = 1:numel(S.names)
        v = squeeze(S.Kd(ic, :, ir, :));
        fprintf(fid, ' %s |', strjoin(arrayfun(@(j) sprintf('%.2f', nmedian(v(:, j))), 1:3, 'UniformOutput', false), ' / '));
    end
    fprintf(fid, ' %.0f %% |\n', 100*nmedian(S.gate_frac(ic, :)));
end
fclose(fid);
end
