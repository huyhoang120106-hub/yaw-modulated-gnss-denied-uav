function S = nm_summary(od, set, seeds)
%NM_SUMMARY Stage NM (analysis/staged/env/NM_criteria.md; development, no gate): only the final pass counts.
%   L*_W = the true distance from the loss point at the first 1 Hz error > W/2 after the final entry (censored:
%   the last distance), W = 20, 50 m. Per cell and W: median L* and entered share per flyer; E1hd / E1h, E1hdc / E1h,
%   E1hdc / E1hd (paired HL, 95 % CI); with step-2 files, each E1 variant / best competitor and / E0 (PX4). Logged:
%   figure-eight loops, the drag fit's success, rehearsals at the second loss, the accelerometer-bias error at the
%   final entry (truth for the log only).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'nm';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[~, s0, ~, cells, m1] = nm_cells(1);
[~, ~, ~, ~, m2] = nm_cells(2);
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
Wv = [20 50];                       % [m] CHECK: as G3d
Lfloor = 1;                         % [m] CHECK: as G3d
fl = [{m1.name}, {m2.name}];
names = {'E1h', 'E1hd', 'E1hdc', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E0 (PX4)'};
ours = 1:3;
cmp = 4:7;
ie0 = 8;
nm = numel(fl);
nc = numel(cells);
ns = numel(seeds);
L = NaN(nc, ns, nm, 2);
EN = NaN(nc, ns, nm);
LO = NaN(nc, ns, nm);               % figure-eight loops
CO = NaN(nc, ns, nm);               % drag fit ok
RN = NaN(nc, ns, nm);               % rehearsals at the second loss
BA = NaN(nc, ns, nm);               % |b_a error| at the final entry
FB = NaN(nc, ns, nm);               % the return went on back until GNSS returned (NM revision after step 1)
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
            if ~isfield(Z.r, 'mis') || ~isfield(Z.r.mis, 'mr')
                continue;
            end
            j = find(strcmp(Z.r.bank, fl{im}), 1);
            FB(ic, is, im) = 0;         % files flown before the revision had no fallback
            if isfield(Z.r.mis.mr, 'fallback')
                FB(ic, is, im) = any([Z.r.mis.mr.fallback]);
            end
            o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
            if isempty(o)
                EN(ic, is, im) = 0;     % not regained: no final pass
                continue;
            end
            EN(ic, is, im) = o.entered;
            LO(ic, is, im) = round(o.T_relearn/45);
            if o.entered && ~isempty(o.S)
                L(ic, is, im, :) = lfin(o, Z.r.t_loss, j, Wv);
                e = o.S.env;
                if isfield(e, 'e1cal') && ~isempty(e.e1cal)
                    CO(ic, is, im) = e.e1cal.ok;
                end
                if isfield(e, 'reh') && ~isempty(e.reh)
                    RN(ic, is, im) = e.reh.rn;
                end
                BA(ic, is, im) = o.err.ba;
            end
        end
    end
end
fprintf('NM: normal mission, fixed return, calibration and rehearsals only after the return; final pass only; seeds %d-%d\n', ...
    seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
has2 = any(Mi(cmp) < nc*ns);
for ic = 1:nc
    c = cells(ic);
    fprintf('\n%s_%s\n', c.wind, c.model);
    fprintf('  flyer      entered | back on to GNSS | loops | drag fit ok | rehearsals at 2nd loss | |b_a err| at entry [m/s^2]\n');
    for im = 1:nm
        if Mi(im) == nc*ns
            continue;
        end
        fprintf('  %-9s  %.2f | %.2f | %.1f | %.2f | %4.1f | %.3f\n', names{im}, nmean(EN(ic, :, im)), nmean(FB(ic, :, im)), ...
            nmedian(LO(ic, :, im).'), ...
            nmean(CO(ic, :, im)), nmedian(RN(ic, :, im).'), nmedian(BA(ic, :, im).'));
    end
    for q = 1:2
        fprintf('  W %d m: median L* (final pass) [m]:', Wv(q));
        for im = 1:nm
            if Mi(im) < nc*ns
                fprintf(' %s %.0f;', names{im}, nmedian(L(ic, :, im, q).'));
            end
        end
        fprintf('\n');
        pr = [2 1; 3 1; 3 2];
        for k = 1:size(pr, 1)
            R = hlr(L(ic, :, pr(k, 1), q).', L(ic, :, pr(k, 2), q).', Lfloor);
            fprintf('    %s / %s HL %.2f [%.2f, %.2f] (%d)\n', names{pr(k, 1)}, names{pr(k, 2)}, R.hl, R.lo, R.hi, R.n);
        end
        if has2
            md = arrayfun(@(m) nmedian(L(ic, :, m, q).'), cmp);
            [~, ib] = max(md);
            ib = cmp(ib);
            for a = ours
                R = hlr(L(ic, :, a, q).', L(ic, :, ib, q).', Lfloor);
                R0 = hlr(L(ic, :, a, q).', L(ic, :, ie0, q).', Lfloor);
                fprintf('    %s / best (%s) HL %.2f [%.2f, %.2f] (%d); / E0 (PX4) HL %.2f [%.2f, %.2f] (%d)\n', names{a}, ...
                    names{ib}, R.hl, R.lo, R.hi, R.n, R0.hl, R0.lo, R0.hi, R0.n);
            end
        end
    end
end
S = struct('L', L, 'entered', EN, 'fallback', FB, 'loops', LO, 'cal_ok', CO, 'reh_n', RN, 'ba', BA);
end

function L = lfin(o, t_loss, j, Wv)
% L* on the final pass (MR_SUMMARY's rule).
L = NaN(1, numel(Wv));
e2 = o.S.env;
k = e2.t > o.t_entry - t_loss;
dk = e2.d(k);
if isempty(dk)
    return;
end
for q = 1:numel(Wv)
    kk = find(e2.e(j + 1, k) > Wv(q)/2, 1);
    if isempty(kk)
        L(q) = dk(end);
    else
        L(q) = dk(kk);
    end
end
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

function m = nmean(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end
