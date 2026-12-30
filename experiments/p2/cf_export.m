function n = cf_export(od, fout, prefix)
%CF_EXPORT Stage CF (analysis/staged/env/CF_criteria.md): the drag calibration's full input and result from every
%   E2 YC flight (flyer e2c) of a run set, with the truth drag law, for offline re-fits (CF_REFIT). No flight.
%   od: results folder (default results/env); fout: .mat file (default results/env/cf_dump.mat); prefix: the run set
%   (default 'rn'). Saves struct array D: seed, cls, dat (U, P, A, W, t, Tc, sa, law), cal (form, c, b, sig_rel,
%   sig_b, w), truth (D1, D2 diagonal 2 x 1, m).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(fout)
    fout = fullfile(od, 'cf_dump.mat');
end
if nargin < 3 || isempty(prefix)
    prefix = 'rn';
end
add_project_paths();
[conds, seeds] = s3_cells('rn');
tab = conds(1).seg_table;   % one row per seed, in the order of seeds (as DC_EXPORT)
D = struct('seed', {}, 'cls', {}, 'dat', {}, 'cal', {}, 'truth', {});
for is = 1:numel(seeds)
    f = fullfile(od, sprintf('%s_seg_v5_tdb2a_Y0_cle2c_%d.mat', prefix, seeds(is)));
    if ~exist(f, 'file')
        continue;
    end
    Z = load(f);
    o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
    if isempty(o) || isempty(o.S) || ~isfield(o.S.env, 'e1cal') || isempty(o.S.env.e1cal) || ~isfield(o.S.env.e1cal, 'dat')
        continue;
    end
    c = o.S.env.e1cal;
    assert(isfield(c.dat, 'Tc'), 'cf_export:old', '%s: flown before stage CF (no Tc / sa / law in the calibration data)', f);
    P = Z.r.params;
    cl = tab(is).cls;
    D(end + 1) = struct('seed', seeds(is), 'cls', cl, 'dat', c.dat, ...
        'cal', rmfield(c, intersect(fieldnames(c), {'dat'})), ...
        'truth', struct('D1', diag(P.truth_D1(1:2, 1:2)), 'D2', diag(P.truth_D2(1:2, 1:2)), 'm', P.m_truth)); %#ok<AGROW>
end
n = numel(D);
save(fout, 'D', '-v7');
fprintf('CF export: %d E2 YC calibrations to %s\n', n, fout);
end
