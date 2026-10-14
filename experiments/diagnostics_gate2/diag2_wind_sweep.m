function res = diag2_wind_sweep(p, d, idx, out_file, verbose)
%DIAG2_WIND_SWEEP Wind non-stationarity sweep on the D2 setup (logged only, no gate decision).
%   res = DIAG2_WIND_SWEEP(p, d, idx, out_file, verbose), d = DIAG2_PARAMS(p),
%   runs the cells idx (default all) of DIAG2_WIND_CELLS, both policies, on
%   the seeds d.seeds (common random numbers: seed i is the same draw in every
%   cell and policy). Gate 2 and its thresholds are not used or changed.
%   Only what the summary needs is kept per run (slim logs):
%     res.cell(c).tse, .tilt_err, .nees   N x n_log x 2 (fixed, alternating)
%     res.cell(c).ba_resid_tloss          2 x N x 2
%     res.t                               log times [s]
%   res.cells (the cell definitions), res.idx, res.seeds, res.params, res.diag.
%   Saves res to out_file (results/*.mat) when given, after every cell; a
%   later call with the same out_file resumes, skipping the cells already in it
%   (res.done). DIAG2_WIND_MERGE joins files run over disjoint cells.
if nargin < 5
    verbose = true;
end
cells = diag2_wind_cells(p, d);
if nargin < 3 || isempty(idx)
    idx = 1:numel(cells);
end
res.params = p;
res.diag = d;
res.created = datestr(now, 'yyyy-mm-dd HH:MM:SS');
res.seeds = d.seeds;
res.cells = cells;
res.idx = idx;
res.done = [];
save_it = nargin > 3 && ~isempty(out_file);
if save_it && exist(out_file, 'file')
    S = load(out_file);
    if isequal(S.res.seeds, res.seeds) && isequal(S.res.idx, idx) && isequal(S.res.params, p)
        res = S.res;
        fprintf('Resuming %s: cells done %s\n', out_file, mat2str(res.done));
    end
end
pol = cells(1).policies;
N = numel(d.seeds);
t0 = tic;
for c = setdiff(idx, res.done, 'stable')
    cs = cells(c);
    for i = 1:N
        for j = 1:numel(pol)
            r = diag2_run(p, d, cs, pol{j}, d.seeds(i));
            if i == 1 && j == 1
                nl = numel(r.t);
                res.t = r.t;
                v.tse = zeros(N, nl, 2);
                v.tilt_err = zeros(N, nl, 2);
                v.nees = zeros(N, nl, 2);
                v.ba_resid_tloss = zeros(2, N, 2);
            end
            v.tse(i, :, j) = r.tse;
            v.tilt_err(i, :, j) = r.tilt_err;
            v.nees(i, :, j) = r.nees;
            v.ba_resid_tloss(:, i, j) = r.ba_resid_tloss;
        end
        if verbose
            k = find(res.t >= p.outage.t_loss + p.proto2d.t_gate - 1e-9, 1, 'first');
            fprintf('  %-20s seed %5d | TSE at 60 s fixed %.1f alt %.1f m (%.0f s)\n', ...
                cs.name, d.seeds(i), v.tse(i, k, 1), v.tse(i, k, 2), toc(t0));
        end
    end
    res.cell(c) = v;
    res.done = [res.done, c];
    if save_it
        save(out_file, 'res', '-v7');
        fprintf('Saved %s (cells done %s)\n', out_file, mat2str(res.done));
    end
end
end
