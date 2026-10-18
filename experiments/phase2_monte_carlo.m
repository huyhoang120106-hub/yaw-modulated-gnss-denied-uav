function res = phase2_monte_carlo(p, seeds, out_file, verbose)
%PHASE2_MONTE_CARLO Phase 2 Monte Carlo of the 2D prototype.
%   res = PHASE2_MONTE_CARLO(p, seeds, out_file, verbose) runs P2D_RUN for every
%   configuration in p.proto2d.configs, each of its policies and each seed.
%   Common random numbers: run i uses seeds(i) for every policy and
%   configuration (CLAUDE.md rule 4). Saves res to out_file (results/*.mat)
%   when given. verbose (default true) prints one line per seed.
%
%   res.params              p
%   res.created             time stamp
%   res.seeds               seeds (1 x N)
%   res.config(c).name, .gyro_scale, .policies
%   res.config(c).runs{j}   struct array (1 x N) of P2D_RUN results, policy j
if nargin < 4
    verbose = true;
end
q = p.proto2d;
res.params = p;
res.created = datestr(now, 'yyyy-mm-dd HH:MM:SS');
res.seeds = seeds(:).';
t0 = tic;
for c = 1:numel(q.configs)
    cfg = q.configs(c);
    res.config(c).name = cfg.name;
    res.config(c).gyro_scale = cfg.gyro_scale;
    res.config(c).policies = cfg.policies;
    res.config(c).runs = cell(1, numel(cfg.policies));
end
for i = 1:numel(seeds)
    line = sprintf('  seed %5d', seeds(i));
    for c = 1:numel(q.configs)
        cfg = q.configs(c);
        for j = 1:numel(cfg.policies)
            r = p2d_run(p, cfg.policies{j}, seeds(i), cfg);
            if i == 1
                res.config(c).runs{j} = r;
            else
                res.config(c).runs{j}(i) = r;
            end
            k = find(r.t >= p.outage.t_loss + q.t_gate - 1e-9, 1, 'first');
            line = [line, sprintf(' | %s %s TSE60 %.1f m', cfg.name, cfg.policies{j}, r.tse(k))]; %#ok<AGROW>
        end
    end
    if verbose
        fprintf('%s  (%.0f s)\n', line, toc(t0));
    end
end
if nargin > 2 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
    fprintf('Saved %s\n', out_file);
end
end
