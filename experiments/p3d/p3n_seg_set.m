function S = p3n_seg_set(set, root)
%P3N_SEG_SET Segment table and guards of a wind-bank set ('s3' dev, 's7' calibration, 's8' test); ticket T3.
%   S = P3N_SEG_SET(set, root): S.set, S.tab (P3N_SEG_TABLE of the set's segment file), S.dir, S.cfg (P3N_SETS entry).
%   Refuses (error id p3n_seg_set:unknown) an unknown set and (p3n_seg_set:not_released) a set whose release file
%   (config/p3n_sets.m; for 's8' data/s8/RELEASED) is absent, BEFORE any file of the set is opened, so no test segment can be
%   flown by accident. Pure file read, no truth, no parameters.
sets = p3n_sets();
assert(ischar(set) && isfield(sets, set), 'p3n_seg_set:unknown', 'unknown wind set "%s"', num2str(set));
cs = sets.(set);
d = fullfile(root, cs.dir);
if ~isempty(cs.release)
    assert(exist(fullfile(d, cs.release), 'file') == 2, 'p3n_seg_set:not_released', ...
        'set %s is not released: %s is missing (test segments are flown only in S8)', set, fullfile(cs.dir, cs.release));
end
S = struct('set', set, 'dir', d, 'cfg', cs, 'tab', p3n_seg_table(fullfile(d, cs.seg), cs.kind));
end
