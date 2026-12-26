function S = rc_summary(od)
%RC_SUMMARY Stage RC (analysis/staged/env/RC_criteria.md; room check): does any of five process-noise settings of
%   E1h (mean wind and / or velocity, standard deviation x 3 or x 10) give a longer L* on the NM final pass than E1h?
%   L*_W as NM_SUMMARY (W = 20, 50 m; floor 1 m). Paired HL ratio setting / E1h per (cell, W).
%   Rule (fixed before the run): on half A (seeds 92601-92625) the setting with the largest median HL over the 12
%   (cell, W) points is chosen; on half B (92626-92650) there is ROOM if its HL > 1 in at least 8 of the 12 points
%   and the median of its 12 HL is >= 1.10; otherwise NO ROOM.
%   Logged (all 50 seeds): every setting / E1h, the chosen setting / E1hd and / the best competitor (NM step 2),
%   and its consistency rho(60) (OC_SUMMARY's ratio).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[~, seeds, ~, cells, mr] = rc_cells();
[~, ~, ~, ~, m2] = nm_cells(2);
Wv = [20 50];                       % [m] CHECK: as NM
Lfloor = 1;                         % [m] CHECK: as NM
hA = seeds <= 92625;                % CHECK: selection half (RC_criteria.md)
hB = ~hA;
k_min = 8;                          % [-] CHECK: points of 12 with HL > 1 on half B
hl_min = 1.10;                      % [-] CHECK: median HL on half B
fl = [{'e1h', 'e1hd'}, {mr.name}, {m2.name}];
names = [{'E1h', 'E1hd'}, {mr.name}, {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E0 (PX4)'}];
iv = 3:2 + numel(mr);
cmp = iv(end) + (1:4);
nm = numel(fl);
nc = numel(cells);
ns = numel(seeds);
L = NaN(nc, ns, nm, 2);
N60 = NaN(nc, ns, nm);
Mi = zeros(1, nm);
for ic = 1:nc
    c = cells(ic);
    tag = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:ns
        for im = 1:nm
            f = fullfile(od, sprintf('nm_%s_Y0_cl%s_%d.mat', tag, fl{im}, seeds(is)));
            if ~exist(f, 'file')
                Mi(im) = Mi(im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || ~isfield(Z.r.mis, 'mr')
                continue;
            end
            o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
            if isempty(o) || ~o.entered || isempty(o.S)
                continue;
            end
            j = find(strcmp(Z.r.bank, fl{im}), 1);
            L(ic, is, im, :) = lfin(o, Z.r.t_loss, j, Wv);
            if isfield(o.S.env, 'Pp')
                q = oc_nees(o.S.env, j, o.t_entry - Z.r.t_loss, 60);
                N60(ic, is, im) = q.nees;
            end
        end
    end
end
fprintf('RC: room check, E1h process noise (wind / velocity) on the NM final pass; seeds %d-%d\n', seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
if any(Mi([1 iv]) == nc*ns)
    fprintf('RC: E1h or a setting has no files: no verdict\n');
    S = struct('L', L);
    return;
end
H = NaN(numel(iv), nc, 2, 3);       % [half A, half B, all] HL setting / E1h
for a = 1:numel(iv)
    for ic = 1:nc
        for q = 1:2
            x = L(ic, :, iv(a), q).';
            y = L(ic, :, 1, q).';
            H(a, ic, q, 1) = hlr(x(hA), y(hA), Lfloor).hl;
            H(a, ic, q, 2) = hlr(x(hB), y(hB), Lfloor).hl;
            H(a, ic, q, 3) = hlr(x, y, Lfloor).hl;
        end
    end
end
fprintf('\nHL setting / E1h per (cell, W) [half A | half B | all 50]; median over the 12 points\n');
scA = NaN(1, numel(iv));
for a = 1:numel(iv)
    hA12 = reshape(H(a, :, :, 1), 1, []);
    scA(a) = median(hA12(~isnan(hA12)));
    fprintf('  %-8s A median %.2f | B median %.2f | all median %.2f\n', names{iv(a)}, scA(a), ...
        nmedian(reshape(H(a, :, :, 2), [], 1)), nmedian(reshape(H(a, :, :, 3), [], 1)));
end
[~, ab] = max(scA);
fprintf('\nChosen on half A: %s (median HL %.2f)\n', names{iv(ab)}, scA(ab));
for ic = 1:nc
    c = cells(ic);
    fprintf('  %s_%s: W 20 A %.2f B %.2f all %.2f | W 50 A %.2f B %.2f all %.2f\n', c.wind, c.model, ...
        H(ab, ic, 1, 1), H(ab, ic, 1, 2), H(ab, ic, 1, 3), H(ab, ic, 2, 1), H(ab, ic, 2, 2), H(ab, ic, 2, 3));
end
hB12 = reshape(H(ab, :, :, 2), 1, []);
nup = sum(hB12 > 1);
mB = median(hB12(~isnan(hB12)));
fprintf('\nRule (RC_criteria.md): on half B, HL > 1 in >= %d of 12 points and median HL >= %.2f\n', k_min, hl_min);
if nup >= k_min && mB >= hl_min
    fprintf('RC ROOM: %s, half B: HL > 1 in %d of 12, median %.2f\n', names{iv(ab)}, nup, mB);
else
    fprintf('RC NO ROOM: %s, half B: HL > 1 in %d of 12, median %.2f\n', names{iv(ab)}, nup, mB);
end
fprintf('\nLogged (all 50 seeds), chosen setting %s:\n', names{iv(ab)});
has2 = all(Mi(cmp) < nc*ns) && Mi(2) < nc*ns;
for ic = 1:nc
    c = cells(ic);
    fprintf('  %s_%s: median L* E1h %.0f / %.0f, chosen %.0f / %.0f m (W 20 / 50); rho(60) E1h %.2f, chosen %.2f', ...
        c.wind, c.model, nmedian(L(ic, :, 1, 1).'), nmedian(L(ic, :, 1, 2).'), nmedian(L(ic, :, iv(ab), 1).'), ...
        nmedian(L(ic, :, iv(ab), 2).'), nmedian(N60(ic, :, 1).')/1.386, nmedian(N60(ic, :, iv(ab)).')/1.386);
    if has2
        for q = 1:2
            md = arrayfun(@(m) nmedian(L(ic, :, m, q).'), cmp);
            [~, ib] = max(md);
            Rb = hlr(L(ic, :, iv(ab), q).', L(ic, :, cmp(ib), q).', Lfloor);
            Rd = hlr(L(ic, :, iv(ab), q).', L(ic, :, 2, q).', Lfloor);
            fprintf('; W %d: / best (%s) %.2f [%.2f, %.2f], / E1hd %.2f [%.2f, %.2f]', Wv(q), names{cmp(ib)}, ...
                Rb.hl, Rb.lo, Rb.hi, Rd.hl, Rd.lo, Rd.hi);
        end
    end
    fprintf('\n');
end
S = struct('L', L, 'H', H, 'chosen', names{iv(ab)}, 'n60', N60);
end

function L = lfin(o, t_loss, j, Wv)
% L* on the final pass (NM_SUMMARY's rule).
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
