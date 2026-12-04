% test_rn3_cells: stage RN revisions 3-4 (analysis/staged/env/RN_criteria.md) - the 2 x 2 flyers e2c / e2c60 / e2cm20 /
% e2cm and the ablation e0cm are in s3_cells('rn') on the YC mission with the stated figure-eight half widths, the
% competitors and e2o fly NM, and the sweep flies e2cm. Revision 5 / 5b: s3_cells('rnw') flies the same competitors and
% e2o on our flight path (60 m figure-eight with heading changes) and nothing else changed (no all-loop calibration).
% Revision 10: rnq / rnqw differ from their rn / rnw flights only in the wind random walk q (PX4's 0.05).
% Script-based (runs in Octave with run). Run: addpath('checks'); add_project_paths; runtests('tests/test_rn3_cells.m')
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
[conds, seeds] = s3_cells('rn');
nm = {conds.main};
want = {'e2c', 20; 'e2c60', 60; 'e2cm', 60; 'e0cm', 60};   % revision 4: + e0cm (ablation); revision 11: e2cm20 dropped
for i = 1:size(want, 1)
    k = find(strcmp(nm, want{i, 1}));
    assert(numel(k) == 1, 'test_rn3_cells: %s not exactly once in s3_cells(''rn'')', want{i, 1});
    c = conds(k);
    assert(isfield(c, 'relearn') && isfield(c.relearn, 'f8_yaw') && c.relearn.f8_yaw, ...
        'test_rn3_cells: %s not on the YC mission', want{i, 1});
    assert(c.relearn.f8_amp == want{i, 2}, 'test_rn3_cells: %s half width %g, want %g', want{i, 1}, ...
        c.relearn.f8_amp, want{i, 2});
    assert(~isfield(c, 'e1over') || isempty(c.e1over), 'test_rn3_cells: %s uses a diagnosis switch', want{i, 1});
end
assert(numel(nm) == 10, 'test_rn3_cells: RN has %d flyers, want 10 (revision 11)', numel(nm));
assert(~any(ismember({'e2k1', 'e2k8', 'e2bc', 'e2cm20'}, nm)), 'test_rn3_cells: revision 11 dropped e2k1, e2k8, e2bc, e2cm20');
% revision 4: the competitors and e2o fly the SAME mission (NM, the competitors' as published): e2o is METHOD's flyer
for f = {'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e2o'}
    c = conds(strcmp(nm, f{1}));
    assert(~isfield(c, 'relearn') || ~isfield(c.relearn, 'f8_yaw') || isempty(c.relearn.f8_yaw) || ~c.relearn.f8_yaw, ...
        'test_rn3_cells: %s must fly NM', f{1});
end
assert(numel(seeds) == 150, 'test_rn3_cells: %d segments, want 150', numel(seeds));
[cw, sw] = s3_cells('rnw');
fw = {'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e2o'};
assert(isequal(sort({cw.main}), sort(fw)), 'test_rn3_cells: rnw flies the competitors and e2o');
assert(isequal(sw, seeds), 'test_rn3_cells: rnw on the same segments and seeds');
for f = fw
    a = cw(strcmp({cw.main}, f{1}));
    b = conds(strcmp(nm, f{1}));
    assert(a.relearn.f8_amp == 60, 'test_rn3_cells: rnw %s half width %g, want 60', f{1}, a.relearn.f8_amp);
    assert(a.relearn.f8_yaw, 'test_rn3_cells: rnw %s must change heading in the figure-eight', f{1});
    assert(~isfield(a.relearn, 'cal_all') || ~a.relearn.cal_all, 'test_rn3_cells: rnw %s keeps its own calibration', f{1});
    a.relearn = rmfield(a.relearn, 'f8_yaw');
    if isfield(b.relearn, 'f8_yaw')
        b.relearn = rmfield(b.relearn, 'f8_yaw');
    end
    if isfield(b.relearn, 'f8_amp')
        a.relearn.f8_amp = b.relearn.f8_amp;
    else
        a.relearn = rmfield(a.relearn, 'f8_amp');   % NM's default half width (the trajectory's, 10 m)
    end
    assert(isequal(a, b), 'test_rn3_cells: rnw %s differs from its NM flight in more than the path', f{1});
end
% revision 7: the noise-adaptive competitors on our path with memory x 0.5 / x 2, otherwise as their rnw flight
for st = {'rnt05', 'rnt2'}
    [ct, stt] = s3_cells(st{1});
    assert(isequal(sort({ct.main}), sort({'iaer', 'iaert', 'vb', 'vbt'})) && isequal(stt, seeds), ...
        'test_rn3_cells: %s flies iaer, iaert, vb, vbt on RN''s seeds', st{1});
    for k = 1:numel(ct)
        a = ct(k);
        assert(a.akf_mem == str2double(strrep(st{1}(4:end), '05', '0.5')), 'test_rn3_cells: %s memory', st{1});
        b = cw(strcmp({cw.main}, a.main));
        a = rmfield(a, 'akf_mem');
        assert(isequal(a, b), 'test_rn3_cells: %s %s differs from its rnw flight in more than the memory', st{1}, a.main);
    end
end
% revision 10: e0p / e0cm (rnq) and e0p on our path (rnqw) with PX4's wind q 0.05, otherwise as their rn / rnw flights
for st = {'rnq', 'rnqw'}
    [cq, sq] = s3_cells(st{1});
    fc = {'e0p', 'iaer', 'iaert', 'vb', 'vbt'};   % revision 11: every competitor at q 0.05
    if strcmp(st{1}, 'rnq'), fq = [fc, {'e0cm'}]; ref = conds; else, fq = fc; ref = cw; end
    assert(isequal(sort({cq.main}), sort(fq)) && isequal(sq, seeds), 'test_rn3_cells: %s flyers or seeds', st{1});
    for k = 1:numel(cq)
        a = cq(k);
        assert(a.q_wbar == 0.05, 'test_rn3_cells: %s %s q %g, want 0.05', st{1}, a.main, a.q_wbar);
        b = ref(strcmp({ref.main}, a.main));
        assert(isequal(rmfield(a, 'q_wbar'), b), 'test_rn3_cells: %s %s differs from its flight in more than q', st{1}, a.main);
    end
end
assert(~isfield(conds, 'q_wbar') && ~isfield(cw, 'q_wbar'), 'test_rn3_cells: rn / rnw keep the base q');
% revision 8: every RN flyer flies 4 loops (same entry time on a segment, same wind)
for st = {'rn', 'rnw', 'rnt05', 'rnt2', 'rns', 'rnc', 'rnq', 'rnqw'}
    cc = s3_cells(st{1});
    for k = 1:numel(cc)
        assert(isequal(cc(k).relearn.loops, [4 4]), 'test_rn3_cells: %s %s flies %s loops, want [4 4]', st{1}, ...
            cc(k).main, mat2str(cc(k).relearn.loops));
    end
end
cs = s3_cells('rns');
assert(isequal(sort({cs.main}), sort({'e2cm', 'vbt'})), 'test_rn3_cells: the sweep flies e2cm and vbt');
assert(cs(strcmp({cs.main}, 'e2cm')).relearn.f8_amp == 60, 'test_rn3_cells: sweep e2cm half width');
k = strcmp({cs.main}, 'vbt');
assert(~isfield(cs(k), 'relearn') || ~isfield(cs(k).relearn, 'f8_yaw') || isempty(cs(k).relearn.f8_yaw) ...
    || ~cs(k).relearn.f8_yaw, 'test_rn3_cells: vbt must fly NM as published');
disp('test_rn3_cells: pass');
