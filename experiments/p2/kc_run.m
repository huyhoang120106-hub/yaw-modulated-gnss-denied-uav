function kc_run(set, seed)
%KC_RUN Stage KC (analysis/staged/env/KC_criteria.md; diagnosis): one flight of a KC variant on the YC mission.
%   set: 'kcs1' | 'kcs8' (E2 YC, claim 1 / 8 %, as KS) | 'kcn1' | 'kcn8' (the same with the drag-scale path cut from
%   the accelerometer measurement, diagnosis switch dbg_kdpath 'nomeas'). The diagnostic log is on. Skips a flight
%   whose file exists. File results/env/<set>_seg_v5_tdb2a_Y0_cl<e2k1|e2k8>_<seed>.mat.
fl = ['e2k', set(end)];
f = fullfile('results', 'env', sprintf('%s_seg_v5_tdb2a_Y0_cl%s_%d.mat', set, fl, seed));
if exist(f, 'file')
    return;
end
[conds, ~, e_stop] = s3_cells('ks');
c = conds(strcmp({conds.main}, fl));
c.e1over = struct('dbg_log', true);
if set(3) == 'n'
    c.e1over.dbg_kdpath = 'nomeas';
end
env_run(1, 1, set, c, seed, {}, e_stop, [], []);
end
