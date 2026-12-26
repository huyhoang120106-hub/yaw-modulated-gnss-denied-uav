% TEST_E1_PIPELINE E1 analysis on a planted effect (analysis/staged/err/E1_criteria.md): fake
% result files where sweep sB gains 2x only for sigma_u <= 0.35 must give a scope box on sigma_u
% (dev mode) that is CONFIRMED on a held-out design drawn around it.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'err');
if ~exist(od, 'dir')
    mkdir(od);
end
rs = rand_stream(7);
sets = {'tstdev', 'tstconfirm'};
for st = {'tstdev', 'tstconfirm'}
    delete(fullfile(od, ['e1_' st{1} '_*.mat']));
end
D = e1_design(1:100, 11);
for k = 1:2
    for i = 1:numel(D)
        c = D(i);
        Lf = 40 + 10*stream_randn(rs, 1, 2);
        gain = 1 + (c.sigma <= 0.35);
        Lp = struct('fixed', Lf, 'sA', Lf.*exp(0.1*stream_randn(rs, 1, 2)), ...
            'sB', gain*Lf.*exp(0.1*stream_randn(rs, 1, 2)));
        for q = {'fixed', 'sA', 'sB'}
            r = struct('infeasible', false, 'cond', c, 'mis', struct('S0', struct('Lc', num2cell(Lp.(q{1})))));
            save(fullfile(od, sprintf('e1_%s_%s_%d.mat', sets{k}, q{1}, c.seed)), 'r', '-v7');
        end
    end
    if k == 1
        Rd = check_e1('tstdev', 'dev');
        assert(strcmp(Rd.scope, 'scope') && strcmp(Rd.best.pol, 'sB'), 'planted scope not found');
        assert(any(strcmp({Rd.best.box.field}, 'sigma')), 'scope box does not use sigma_u');
        D = e1_design(1001:1100, 12, Rd.best.box, 60);
    end
end
Rc = check_e1('tstconfirm', 'confirm');
assert(strcmp(Rc.verdict, 'CONFIRMED'), Rc.verdict);
for st = {'tstdev', 'tstconfirm'}
    delete(fullfile(od, ['e1_' st{1} '_*.mat']));
    delete(fullfile(root, 'results', ['e1_' st{1} '_summary.mat']));
end
delete(fullfile(root, 'results', 'e1_scope_tstdev.mat'));
disp('test_e1_pipeline: pass');
