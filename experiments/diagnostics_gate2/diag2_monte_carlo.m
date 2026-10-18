function res = diag2_monte_carlo(p, d, seeds, out_file, verbose)
%DIAG2_MONTE_CARLO Gate 2 diagnostics: every case in d.cases, its policies, each seed.
%   res = DIAG2_MONTE_CARLO(p, d, seeds, out_file, verbose), d = DIAG2_PARAMS(p).
%   Common random numbers: run i uses seeds(i) in every case and policy. Same
%   layout as PHASE2_MONTE_CARLO (res.config(c).runs{j}), so PHASE2_MERGE joins
%   results run over disjoint seed sets; res.diag = d. Saves res to out_file
%   (results/*.mat) when given. Logged only: no gate decision.
if nargin < 5
    verbose = true;
end
res.params = p;
res.diag = d;
res.created = datestr(now, 'yyyy-mm-dd HH:MM:SS');
res.seeds = seeds(:).';
for c = 1:numel(d.cases)
    res.config(c).name = d.cases(c).name;
    res.config(c).policies = d.cases(c).policies;
    res.config(c).runs = cell(1, numel(d.cases(c).policies));
end
t0 = tic;
for i = 1:numel(seeds)
    line = sprintf('  seed %5d', seeds(i));
    for c = 1:numel(d.cases)
        cs = d.cases(c);
        for j = 1:numel(cs.policies)
            r = diag2_run(p, d, cs, cs.policies{j}, seeds(i));
            if i == 1
                res.config(c).runs{j} = r;
            else
                res.config(c).runs{j}(i) = r;
            end
            k = find(r.t >= p.outage.t_loss + p.proto2d.t_gate - 1e-9, 1, 'first');
            line = [line, sprintf(' | %s %s %.1f', cs.name, cs.policies{j}(1:3), r.tse(k))]; %#ok<AGROW>
        end
    end
    if verbose
        fprintf('%s m  (%.0f s)\n', line, toc(t0));
    end
end
if nargin > 3 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
    fprintf('Saved %s\n', out_file);
end
end
