function r0_jobs(part, nparts)
%R0_JOBS Stage R0 (analysis/staged/err/R0_criteria.md) flights for worker part of nparts.
seeds = 92101:92120;
for s = [2 5]
    for sg = [0 0.5]
        for dT = [2 5]
            for pol = {'fixed', 'sweep'}
                cfg = struct('speed', s, 'sigma', sg, 'dT', dT, 'sweep', strcmp(pol{1}, 'sweep'));
                tag = sprintf('r0_s%d_g%02d_T%d_%s', s, round(10*sg), dT, pol{1});
                err_run(part, nparts, tag, seeds, cfg);
            end
        end
    end
end
end
