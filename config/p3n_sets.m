function S = p3n_sets()
%P3N_SETS Wind-bank sets that P3N_RUN can fly (ticket T3, stage S7 prerequisites): file layout, seed range, guards.
%   S.<set> has fields: dir (under data/), seg (segment table), win (wind file; one %s = the class name when by_class),
%   by_class, guards (files with a 0/1 pass flag in column 4, keyed by seed), seeds ([lo hi] allowed seeds), release
%   (file that must exist before the set may be read; '' = none), kind ('calibration' | 'test': the split every row must have). Pure data, no parameters of the flight.
S.s3 = struct('dir', 'data', 'seg', 's3_segments.csv', 'win', 's3_wind.mat', 'by_class', false, ...
    'guards', {{'s3_qc.csv'}}, 'seeds', [92651 92800], 'release', '', 'kind', 'calibration');   % SOURCE: data/s3_segments.csv (dev bank, S5)
S.s7 = struct('dir', fullfile('data', 's7'), 'seg', 's7_segments.csv', 'win', 's7_wind_%s.mat', 'by_class', true, ...
    'guards', {{'s7_qc.csv', 's7_fly.csv'}}, 'seeds', [94001 94600], 'release', '', 'kind', 'calibration');   % SOURCE: analysis/staged/env/S7_data.md (calibration 94001-94600, PLAN_v5 Section 6)
S.s8 = struct('dir', fullfile('data', 's8'), 'seg', 's8_segments.csv', 'win', 's8_wind_%s.mat', 'by_class', true, ...
    'guards', {{'s8_qc.csv', 's8_fly.csv'}}, 'seeds', [93201 93800], 'release', 'RELEASED', 'kind', 'test');   % SOURCE: PLAN_v5 Section 6 (test seeds, S8 only; RELEASED is written by the job of sim.yml after ci/s8_guard.sh passed, S78_criteria.md Section 20 item 4)
end
