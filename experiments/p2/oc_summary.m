function S = oc_summary(od, set, seeds)
%OC_SUMMARY Stage OC (analysis/staged/env/OC_criteria.md; diagnosis on the NM files, no new flights): do the filters
%   know their own error on the final pass? Per cell, flyer and tau after the final entry (5, 30, 60, 120 s): the
%   consistency ratio rho = median NEES / 1.386 (median of chi2 with 2 dof; 1 if consistent), and logged: the share
%   of NEES(60) > 5.99, median |e| and sqrt(trace P) at 60 s. rho_G: the same ratio over every 1 Hz sample of the
%   GNSS phase 60-1 s before the entry (pooled over the flights). Rule (OC_criteria.md, reference revised after the
%   pilot, before any run): the claim holds if at least 4 of the 5 one-step learners (E1h, IAE-R, IAE-R(s), VB,
%   VB(s)) each have rho(60) >= 2 and rho(60) / rho_G >= 2 in at least 4 of the 6 cells.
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
taus = [5 30 60 120];               % [s] CHECK: OC_criteria.md
win = [-60 -1];                     % [s] CHECK: GNSS-phase reference window before the entry (OC_criteria.md)
med2 = 1.386;                       % [-] median of chi2 with 2 dof
chi95 = 5.99;                       % [-] 95 % point of chi2 with 2 dof
rho_min = 2;                        % [-] CHECK: OC_criteria.md rule
grow_min = 2;                       % [-] CHECK: OC_criteria.md rule
ncell_min = 4;                      % [-] CHECK: of 6 cells
nfly_min = 4;                       % [-] CHECK: of the 5 one-step learners
i60 = find(taus == 60);
fl = [{m1.name}, {m2.name}];
names = {'E1h', 'E1hd', 'E1hdc', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E0 (PX4)'};
judged = [1 4 5 6 7];
nm = numel(fl);
nc = numel(cells);
ns = numel(seeds);
N = NaN(nc, ns, nm, numel(taus));
E = NaN(nc, ns, nm);
Sg = NaN(nc, ns, nm);
G = cell(nc, nm);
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
            o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
            if isempty(o) || ~o.entered || isempty(o.S) || ~isfield(o.S.env, 'Pp')
                continue;
            end
            j = find(strcmp(Z.r.bank, fl{im}), 1);
            q = oc_nees(o.S.env, j, o.t_entry - Z.r.t_loss, taus, win);
            G{ic, im} = [G{ic, im}, q.ng];
            N(ic, is, im, :) = q.nees;
            E(ic, is, im) = q.e(i60);
            Sg(ic, is, im) = q.s(i60);
        end
    end
end
rho = NaN(nc, nm, numel(taus));
rhoG = NaN(nc, nm);
for ic = 1:nc
    for im = 1:nm
        rhoG(ic, im) = nmedian(G{ic, im}.')/med2;
        for it = 1:numel(taus)
            rho(ic, im, it) = nmedian(squeeze(N(ic, :, im, it)).')/med2;
        end
    end
end
fprintf('OC: consistency of each filter''s own position covariance on the final pass (NM files, seeds %d-%d)\n', ...
    seeds(1), seeds(end));
fprintf('rho = median NEES / 1.386 (1: consistent; 2: variance half of what the error needs)\n');
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
ok = false(nc, nm);
for ic = 1:nc
    c = cells(ic);
    fprintf('\n%s_%s\n', c.wind, c.model);
    fprintf('  flyer      n | rho_G | rho(5) rho(30) rho(60) rho(120) | rho60/rho_G | NEES60>5.99 | |e|60 [m] sqrtP60 [m]\n');
    for im = 1:nm
        if Mi(im) == nc*ns
            continue;
        end
        r = squeeze(rho(ic, im, :)).';
        n60 = squeeze(N(ic, :, im, i60));
        g = r(i60)/rhoG(ic, im);
        ok(ic, im) = r(i60) >= rho_min && g >= grow_min;
        fprintf('  %-9s %3d | %5.2f | %6.2f %6.2f %6.2f %7.2f | %6.2f | %5.2f | %6.1f %6.1f%s\n', names{im}, sum(~isnan(n60)), ...
            rhoG(ic, im), r, ...
            g, nmean(double(n60(~isnan(n60)) > chi95)), nmedian(squeeze(E(ic, :, im)).'), nmedian(squeeze(Sg(ic, :, im)).'), ...
            mark(ok(ic, im) && any(judged == im)));
    end
end
fprintf('\nRule (OC_criteria.md): rho(60) >= %g and rho(60)/rho_G >= %g in >= %d of %d cells, for >= %d of the %d one-step learners\n', ...
    rho_min, grow_min, ncell_min, nc, nfly_min, numel(judged));
nf = 0;
for im = judged
    nk = sum(ok(:, im));
    fprintf('  %-9s %d of %d cells\n', names{im}, nk, nc);
    nf = nf + (nk >= ncell_min);
end
avail = all(Mi(judged) < nc*ns);
if ~avail
    fprintf('OC: not all judged flyers have files: no verdict\n');
elseif nf >= nfly_min
    fprintf('OC PASS: %d of %d one-step learners overconfident and growing with the horizon\n', nf, numel(judged));
else
    fprintf('OC FAIL: %d of %d one-step learners meet the rule\n', nf, numel(judged));
end
lo = [1 2];
hi = [5 6];
fprintf('Logged (H1): rho(60) low vibration / high vibration, per flyer:');
for im = 1:nm
    if Mi(im) < nc*ns
        fprintf(' %s %.2f;', names{im}, nmean(squeeze(rho(lo, im, i60)))/nmean(squeeze(rho(hi, im, i60))));
    end
end
fprintf('\n');
S = struct('nees', N, 'rho', rho, 'rhoG', rhoG, 'taus', taus, 'ok', ok, 'names', {names});
end

function s = mark(b)
s = '';
if b
    s = '  *';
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
