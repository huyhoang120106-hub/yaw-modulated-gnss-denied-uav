function S = yr_summary(od, set, seeds)
%YR_SUMMARY Stage YR (analysis/staged/env/YR_criteria.md; development, no gate): how far each flyer goes after an
%   unforeseen GNSS loss and still comes back, per return manoeuvre (0 nose held, flown backwards; 1 nose turned by
%   180 deg). Per flight, W and manoeuvre: the latest safe turn tau* (the last success before the first failure on
%   the grid), the depth reached = the true distance from the loss at tau* (straight branch), "lost" if tau = 0
%   fails. Per cell and W: median depths and lost shares; manoeuvre 1 / 0 per flyer and E1hd / best competitor
%   (each flyer on its better manoeuvre in that cell by median depth), paired HL with 95 % CI; the heading check.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'yr';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[~, s0, ~, cells, mains] = yr_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
Wv = [20 50];                       % [m] CHECK: as G3d
Lfloor = 1;                         % [m] CHECK: as G3d
fl = {mains.name};
names = {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1hd'};
nm = numel(fl);
nc = numel(cells);
ns = numel(seeds);
DP = NaN(nc, ns, nm, 2, 2);         % depth reached [m]: cell, seed, flyer, W, manoeuvre (1: nose held, 2: turned)
LO = false(nc, ns, nm, 2, 2);       % lost (even tau = 0 fails)
HD = cell(1, 2);                    % heading change at the trial's end per manoeuvre
Mi = zeros(1, nm);
for ic = 1:nc
    c = cells(ic);
    tag = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:ns
        for im = 1:nm
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', set, tag, fl{im}, seeds(is)));
            if ~exist(f, 'file')
                Mi(im) = Mi(im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t)
                continue;
            end
            e = Z.r.mis.S0(1).env;
            tr = Z.r.mis.S0(1).trials;
            for q = 1:2
                for y = 0:1
                    r = tr(tr(:, 1) == Wv(q) & tr(:, 2) == y, :);
                    if isempty(r)
                        continue;
                    end
                    HD{y + 1}(end + 1) = r(end, 6);
                    kf = find(r(:, 4) == 0, 1);
                    if isempty(kf)
                        ts = r(end, 3);
                    else
                        ks = find(r(1:kf - 1, 4) == 1, 1, 'last');
                        if isempty(ks)
                            LO(ic, is, im, q, y + 1) = true;
                            DP(ic, is, im, q, y + 1) = 0;
                            continue;
                        end
                        ts = r(ks, 3);
                    end
                    DP(ic, is, im, q, y + 1) = depth(e.t, e.d, ts);
                end
            end
        end
    end
end
fprintf('YR: return capability and manoeuvre (0 nose held, flown backwards; 1 nose turned by 180 deg); seeds %d-%d\n', ...
    seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
fprintf('heading check, median |true heading change| at the trial''s end: manoeuvre 0 %.2f rad, manoeuvre 1 %.2f rad\n', ...
    nmedian(HD{1}(:)), nmedian(HD{2}(:)));
for ic = 1:nc
    c = cells(ic);
    fprintf('\n%s_%s\n', c.wind, c.model);
    for q = 1:2
        fprintf('  W %d m: median depth reached [m] (lost share), manoeuvre 0 / 1:\n', Wv(q));
        md = NaN(nm, 2);
        for im = 1:nm
            for y = 1:2
                md(im, y) = nmedian(DP(ic, :, im, q, y).');
            end
            R = hlr(DP(ic, :, im, q, 2).', DP(ic, :, im, q, 1).', Lfloor);
            fprintf('    %-9s %5.0f (%.2f) / %5.0f (%.2f)   turned / held HL %.2f [%.2f, %.2f] (%d)\n', names{im}, ...
                md(im, 1), mean(LO(ic, :, im, q, 1)), md(im, 2), mean(LO(ic, :, im, q, 2)), R.hl, R.lo, R.hi, R.n);
        end
        [~, yb] = max(md, [], 2);   % each flyer's better manoeuvre in this cell (by median depth)
        bm = arrayfun(@(m) md(m, yb(m)), 1:nm);
        [~, ib] = max(bm(1:nm - 1));
        R = hlr(DP(ic, :, nm, q, yb(nm)).', DP(ic, :, ib, q, yb(ib)).', Lfloor);
        fprintf('    E1hd (manoeuvre %d) / best %s (manoeuvre %d): HL %.2f [%.2f, %.2f] (%d)\n', yb(nm) - 1, names{ib}, ...
            yb(ib) - 1, R.hl, R.lo, R.hi, R.n);
    end
end
S = struct('depth', DP, 'lost', LO);
end

function d = depth(t, dd, ts)
% True distance from the loss at time ts on the straight branch (0 at ts = 0).
if ts <= 0
    d = 0;
    return;
end
[tt, iu] = unique([0, t]);
dv = [0, dd];
d = interp1(tt, dv(iu), min(ts, t(end)));
end

function R = hlr(a, b, Lf)
% Paired HL ratio a / b with 95 % CI (WSR_HL on log ratios), floored at Lf.
a(a < Lf) = Lf;
b(b < Lf) = Lf;
k = ~isnan(a) & ~isnan(b);
lr = log(a(k)./b(k));
R = struct('hl', NaN, 'lo', NaN, 'hi', NaN, 'n', sum(k));
if R.n >= 5 && any(lr ~= 0)
    [~, ~, hl, ci] = wsr_hl(lr(:).');
    R.hl = exp(hl);
    R.lo = exp(ci(1));
    R.hi = exp(ci(2));
elseif R.n >= 5
    R.hl = 1;
    R.lo = 1;
    R.hi = 1;
end
end

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end
