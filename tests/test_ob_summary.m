% TEST_OB_SUMMARY Stage OB (analysis/staged/env/OB_criteria.md): OB_SUMMARY on planted files. Every flyer's true error
% grows linearly from the entry at a rate a0/g, so L*_W = v (W/2) g / a0: the best competitor (VB(s)) has g = 1, the
% other competitors 0.8, E2 v2 1.2, O-init 2.5, O-full 15 (censored at W 50). Expected: R1 about 2.5, R2 about 2.08,
% label B at all 6 points (C, A, D at none), decision B; O-full censored at W 50 only; the oracles' wind error read.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
addpath(fullfile(root, 'checks'));
od = fullfile(tempdir, 'ob_tst');
if ~exist(od, 'dir')
    mkdir(od);
end
delete(fullfile(od, '*.mat'));
[~, seeds] = s3_cells();
fl = {'e2oi', 'e2of', 'e2o', 'e0p', 'iaer', 'iaert', 'vb', 'vbt'};
g = [2.5, 15, 1.2, 0.8, 0.8, 0.8, 0.8, 1];
rs = rand_stream(11);
t = 1:300;
v = 5;
a0 = 1;
for is = 1:numel(seeds)
    u = exp(0.05*stream_randn(rs, 1, numel(fl)));   % per-flight scatter, the same order of flyers kept
    for im = 1:numel(fl)
        env = struct('t', t, 'd', v*t, 'e', [zeros(1, numel(t)); a0/(g(im)*u(im))*t]);
        if im <= 2
            env.ewf0 = 0.3*(im == 1);
            env.ewfmax = 0.5*(im == 1);
        end
        mr = struct('leg', 'nm', 'entered', true, 't_entry', 100, 'S', struct('env', env));
        r = struct('mis', struct('mr', mr), 'bank', {fl(im)}, 't_loss', 100);
        save(fullfile(od, sprintf('s3_seg_v5_tdb2a_Y0_cl%s_%d.mat', fl{im}, seeds(is))), 'r', '-v7');
    end
end
S = ob_summary(od);
assert(all(reshape(abs(S.R1(:, :, 1) - 2.5) < 0.15, [], 1)), 'R1 should be about 2.5');   % scalar condition (MATLAB)
assert(all(reshape(abs(S.R2(:, :, 1) - 2.5/1.2) < 0.15, [], 1)), 'R2 should be about 2.08');
assert(isequal(S.labels(:).', [0 6 0 0]), 'labels C B A D should be 0 6 0 0');
assert(strncmp(S.decision, 'B:', 2), 'decision should be B');
assert(all(S.censored(:, 2, 1) == 0) && all(S.censored(:, 2, 2) == 1), 'O-full censored at W 50 only');
assert(abs(median(S.ew(:, 1, 1)) - 0.3) < 1e-12 && median(S.ew(:, 2, 2)) == 0, 'oracle wind error read');
delete(fullfile(od, '*.mat'));
disp('test_ob_summary: pass');
