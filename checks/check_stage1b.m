function S = check_stage1b()
%CHECK_STAGE1B Staged validation, stage 1b (analysis/staged/stage1b.md): E0 with F1 (coloured
%   accelerometer-model error) and F2 (scale / cross-axis consider states).
%   1) The stage 1 checks unchanged (CHECK_STAGE1, same thresholds) on
%      set A = 92101-92120 (results/stage1b_F_A_part*.mat) and set B = hold-out 92121-92140
%      (results/stage1b_F_B_part*.mat).
%   2) For A and B: tilt NEES/dof (median over t > 30 s of the seed-mean tilt NEES / 2) and the
%      per-seed fixed tilt offset after the take-off sweep (time mean of the tilt error over
%      t > end of the sweeps, over the time-mean tilt sigma).
%   3) Diagnosis runs, reported when present (only if T1.1 fails; truth D4 = no scale /
%      cross-axis, 10 s mean wind, exact estimator drag): F_D4 (set A), F_D5 (60 s mean wind,
%      set A), F_D6 (sweeps at 10 deg/s, set A), F_D7 (= F_D4 on seeds 92151-92190): the same
%      tilt metrics, the 9-dof NEES/dof, and the T1.1 statistic for that set (share of steps
%      with t > 30 s inside the two-sided 95% band of N x 9 dof).
%   Writes results/stage1b.mat.
root = add_project_paths();
A = 92101:92120;
B = 92121:92140;
S.okA = check_stage1('stage1b_F_A_part*.mat', A, 'stage1b_A.mat');
S.okB = check_stage1('stage1b_F_B_part*.mat', B, 'stage1b_B.mat');
sets = {'F', 'A', 53; 'F', 'B', 53; 'F_D4', 'A', 53; 'F_D5', 'A', 53; 'F_D6', 'A', 5 + 2*4*180/10; 'F_D4', 'C', 53};
names = {'F set A', 'F set B', 'F_D4 set A', 'F_D5 set A', 'F_D6 set A', 'F_D7 (F_D4, 92151-92190)'};
fields = {'F_A', 'F_B', 'F_D4_A', 'F_D5_A', 'F_D6_A', 'F_D7_C'};
fprintf('\n| run | N | tilt NEES/dof | 9-dof NEES/dof | T1.1 share in band | median |offset|/sigma | max |offset|/sigma |\n|---|---|---|---|---|---|---|\n');
for k = 1:size(sets, 1)
    R = load_set(root, sprintf('stage1b_%s_%s_part*.mat', sets{k, 1}, sets{k, 2}));
    if isempty(R)
        continue;
    end
    m = metrics(R, sets{k, 3});
    S.(fields{k}) = m;
    fprintf('| %s | %d | %.2f | %.2f | %.1f%% | %.2f | %.2f |\n', names{k}, numel(R), m.tilt_dof, m.all_dof, ...
        100*m.f11, median(m.off_rel), max(m.off_rel));
    if k <= 2
        fprintf('  per seed |offset|/sigma: %s\n', sprintf('%d %.1f; ', [[R.seed]; m.off_rel.']));
    end
end
save(fullfile(root, 'results', 'stage1b.mat'), 'S', '-v7');
end

function m = metrics(R, t_sw)
N = numel(R);
t = R(1).t;
in30 = t > 30;
insw = t > t_sw;
Et = zeros(N, numel(t));
Ea = Et;
off = zeros(N, 2);
sg = zeros(N, 1);
for i = 1:N
    for j = 1:numel(t)
        e = R(i).xt(:, j) - R(i).x(:, j);
        Pj = R(i).P(:, :, j);
        Ea(i, j) = e.'*(Pj\e);
        Et(i, j) = e(5:6).'*(Pj(5:6, 5:6)\e(5:6));
    end
    et = R(i).xt(5:6, insw) - R(i).x(5:6, insw);
    off(i, :) = mean(et, 2).';
    sg(i) = mean(sqrt(0.5*(squeeze(R(i).P(5, 5, insw)) + squeeze(R(i).P(6, 6, insw)))));
end
m.tilt_dof = median(mean(Et(:, in30), 1))/2;
m.all_dof = median(mean(Ea(:, in30), 1))/9;
band = [2*gammaincinv(0.025, N*9/2), 2*gammaincinv(0.975, N*9/2)]/N;
ma = mean(Ea(:, in30), 1);
m.f11 = mean(ma >= band(1) & ma <= band(2));
m.off = off;
m.off_rel = sqrt(sum(off.^2, 2))./sg;
m.seed = [R.seed];
end

function R = load_set(root, pat)
fs = dir(fullfile(root, 'results', pat));
R = struct([]);
for i = 1:numel(fs)
    L = load(fullfile(root, 'results', fs(i).name));
    if isempty(R)
        R = L.runs;
    else
        R = [R, L.runs]; %#ok<AGROW>
    end
end
if ~isempty(R)
    [~, o] = sort([R.seed]);
    R = R(o);
end
end
