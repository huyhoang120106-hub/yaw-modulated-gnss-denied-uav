function ci_run(set, flyers, seeds, part, nparts, prefix)
%CI_RUN One worker of a GitHub Actions simulation run (.github/workflows/sim.yml, skill gh-sim): the cells of
%   S3_CELLS(set) whose flyer (cond field main) is in FLYERS, on SEEDS, worker PART of NPARTS, through ENV_RUN with
%   file prefix PREFIX (results/env/<prefix>_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat). Same files and order of
%   work as the user's runs; only the cells and the prefix are chosen here. Octave and MATLAB.
%   flyers: cell list, or {} for every flyer of the set. seeds: numeric, or 'rn_pre' (RN_PRE_SEEDS), or 'all'.
[conds, all_seeds, e_stop] = s3_cells(set);
if ~isempty(flyers)
    k = ismember({conds.main}, flyers);
    assert(any(k), 'ci_run:flyers', 'no flyer of %s in set %s', strjoin(flyers, ' '), set);
    conds = conds(k);
end
if ischar(seeds)
    switch seeds
        case 'rn_pre'
            seeds = rn_pre_seeds();
        case 'all'
            seeds = all_seeds;
        otherwise
            error('ci_run:seeds', 'unknown seed list %s', seeds);
    end
end
assert(all(ismember(seeds, all_seeds)), 'ci_run:seeds', 'seeds outside set %s', set);
fprintf('ci_run: set %s, %d flyer(s) %s, %d seed(s), part %d of %d, prefix %s\n', set, numel(conds), ...
    strjoin({conds.main}, ' '), numel(seeds), part, nparts, prefix);
env_run(part, nparts, prefix, conds, seeds, {}, e_stop, [], []);
end
