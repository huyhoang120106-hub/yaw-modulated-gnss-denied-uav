function S = rh_summary(mode, od, seeds, sets)
%RH_SUMMARY Stage RH (analysis/staged/env/RH_criteria.md): E1hr (E1h + rehearsed outages choosing its post-loss gust
%   model) against E1h and the four strongest competitors (IAE-R, IAE-R(s), VB, VB(s)).
%   mode 'dev' (default): E1hr from set 'rh', the others from G3f's files (set 'g3f'), G3f's seeds; development
%     only (checks i-iv, no decision). mode 'decide': everything from set 'rhg' on the new block G seeds
%     (RH_CELLS_G); DECISION RH as fixed in RH_criteria.md.
%   L*_W as G3F_SUMMARY (speed fault: L* = 0). Checks: (i) a flight in which E1hr kept candidate 1 equals E1h's
%   flight at every logged error and covariance value; (ii) completed rehearsals at the loss = floor((t_loss -
%   65) / 30) or one fewer; (iii) the choices per cell; (iv) E1hr / E1h and E1hr / best competitor, paired HL with
%   95 % CI. DECISION RH (mode 'decide'): PASS if in every cell E1hr / best has its CI above 1 at both W and no file
%   is missing.
if nargin < 1 || isempty(mode)
    mode = 'dev';
end
if nargin < 2 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
fl = {'iaer', 'iaert', 'vb', 'vbt', 'e1h', 'e1hr'};
names = {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1h', 'E1hr'};
switch mode
    case 'dev'
        [conds, s0, ~, cells] = rh_cells();
        sets0 = {'g3f', 'g3f', 'g3f', 'g3f', 'g3f', 'rh'};
    case 'decide'
        [conds, s0, ~, cells] = rh_cells_g();
        sets0 = repmat({'rhg'}, 1, 6);
    otherwise
        error('rh_summary:mode', 'unknown mode %s', mode);
end
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
if nargin < 4 || isempty(sets)
    sets = sets0;                   % sets (optional, pilot only): other set names per flyer
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: L* floor of the log ratio (as G3d)
reh_t0 = 65;                        % [s] CHECK: first rehearsal (E1G_PARAMS reh_t0 = t0)
reh_every = 30;                     % [s] CHECK: rehearsal period (E1G_PARAMS reh_every)
nc = numel(cells);
ns = numel(seeds);
nm = numel(fl);
ncmp = 4;
ie = 5;
ir = 6;
D = NaN(nc, ns, nm, 2);
T = NaN(nc, ns, nm, 2);
Mi = zeros(1, nm);
CH = NaN(nc, ns);
idn = [0 0];                        % check (i): [identical, kept candidate 1]
cnt = [0 0];                        % check (ii): [as expected, rehearsal flights]
tags = cell(1, nc);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:ns
        E = cell(1, nm);
        for im = 1:nm
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', sets{im}, tags{ic}, fl{im}, seeds(is)));
            if ~exist(f, 'file')
                Mi(im) = Mi(im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t)
                Mi(im) = Mi(im) + 1;
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            ks = e.t <= 30;
            vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
            if ~(isfinite(td) && td < 0) && abs(vg/c.speed - 1) > 0.5
                td = -1;                % speed fault (as G3f)
            end
            j = find(strcmp(Z.r.bank, fl{im}), 1);
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, e.e(j + 1, :), Wv/2, H, td);
            E{im} = struct('e', e.e(j + 1, :), 'Pp', e.Pp(3*j + (1:3), :), 'reh', [], 't_loss', Z.r.t_loss);
            if isfield(e, 'reh')
                E{im}.reh = e.reh;
            end
        end
        if ~isempty(E{ir}) && ~isempty(E{ir}.reh)
            rl = E{ir}.reh;
            CH(ic, is) = rl.choice;
            n_exp = floor((E{ir}.t_loss - reh_t0)/reh_every);
            cnt = cnt + [any(rl.rn == [n_exp, n_exp - 1]), 1];
            if rl.choice == 1 && ~isempty(E{ie})
                same = isequal(size(E{ie}.e), size(E{ir}.e)) && isequal(E{ie}.e, E{ir}.e) && isequal(E{ie}.Pp, E{ir}.Pp);
                idn = idn + [same, 1];
            end
        end
    end
end
fprintf('RH [%s]: E1hr against E1h and IAE-R / IAE-R(s) / VB / VB(s); seeds %d-%d\n', mode, seeds(1), seeds(end));
fprintf('missing / infeasible files per flyer %s: %s\n', strjoin(names, ' '), mat2str(Mi));
fprintf('check (i) E1hr = E1h when candidate 1 is kept: %d of %d flights identical\n', idn(1), idn(2));
fprintf('check (ii) completed rehearsals as expected: %d of %d flights\n', cnt(1), cnt(2));
fprintf('check (iii) choices per cell (candidates 1 measured, 2 middle, 3 nominal, 4 nominal x 2):\n');
for ic = 1:nc
    ch = CH(ic, :);
    fprintf('  %-26s %s\n', tags{ic}, mat2str(arrayfun(@(k) sum(ch == k), 1:4)));
end
pass = false(nc, 2);
nb = true(nc, 2);
for ic = 1:nc
    fprintf('%s\n', tags{ic});
    for q = 1:2
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:ncmp));
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L* [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        R = hlr(Dq(:, ir), Dq(:, ib), Tq(:, ir), Tq(:, ib), H, Lfloor);
        pass(ic, q) = R.lo > 1;
        nb(ic, q) = R.hi >= 1;
        fprintf('    E1hr / best (%s) HL %.2f [%.2f, %.2f] (%d)\n', names{ib}, R.hl, R.lo, R.hi, R.n);
        R = hlr(Dq(:, ir), Dq(:, ie), Tq(:, ir), Tq(:, ie), H, Lfloor);
        fprintf('    E1hr / E1h        HL %.2f [%.2f, %.2f] (%d)\n', R.hl, R.lo, R.hi, R.n);
        R = hlr(Dq(:, ie), Dq(:, ib), Tq(:, ie), Tq(:, ib), H, Lfloor);
        fprintf('    E1h / best        HL %.2f [%.2f, %.2f] (%d)\n', R.hl, R.lo, R.hi, R.n);
    end
end
fprintf('cells with E1hr above the best at W 20 / 50: %d / %d of %d; not below anywhere: %s\n', sum(pass(:, 1)), ...
    sum(pass(:, 2)), nc, ifelse(all(nb(:)), 'yes', 'no'));
dec = '';
if strcmp(mode, 'decide')
    ok = all(pass(:)) && sum(Mi) == 0;
    dec = ifelse(ok, 'PASS', 'FAIL');
    fprintf('DECISION RH: %s\n', dec);
end
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'choice', CH, 'pass', pass, 'decision', dec);
end

function R = hlr(a, b, ta, tb, H, Lf)
% As G3F_SUMMARY: paired HL ratio a / b with 95 % CI; pairs censored at H in both left out; floored at 1 m.
a(a < Lf) = Lf;
b(b < Lf) = Lf;
k = ~isnan(a) & ~isnan(b) & ~(ta >= H & tb >= H);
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

function [T, D] = t_eps(t, d, e, epsm, H, td)
% As G3F_SUMMARY: first crossing of eps (linear interpolation), censored at H; a divergence ends the branch.
t = [0, t];
d = [0, d];
e = [0, e];
T = NaN(1, numel(epsm));
D = NaN(1, numel(epsm));
for q = 1:numel(epsm)
    j = find(e > epsm(q), 1);
    if isempty(j) && isfinite(td)
        T(q) = max(td, 0);
        D(q) = d(find(isfinite(d) & t <= max(td, 0), 1, 'last'));
    elseif isempty(j)
        T(q) = H;
        D(q) = d(find(isfinite(d), 1, 'last'));
    else
        a = (epsm(q) - e(j - 1))/(e(j) - e(j - 1));
        T(q) = t(j - 1) + a*(t(j) - t(j - 1));
        D(q) = d(j - 1) + a*(d(j) - d(j - 1));
    end
end
end

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function s = ifelse(c, a, b)
if c
    s = a;
else
    s = b;
end
end
