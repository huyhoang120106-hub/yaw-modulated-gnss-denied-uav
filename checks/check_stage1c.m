function S = check_stage1c()
%CHECK_STAGE1C Staged validation, stage 1c (analysis/staged/stage1c.md): choice of E0-std.
%   Configurations (baseline truth, as stage 1): C0 = stage 1 E0; C1 = C0 + F2 (scale /
%   cross-axis consider states); C2 = C0 + F1 (coloured accelerometer-model error), set A only.
%   1) The stage 1 checks unchanged (CHECK_STAGE1, same thresholds) for C0 and C1 on set A
%      (92101-92120) and hold-out set B (92121-92140), and for C2 on set A.
%   2) Tilt NEES/dof (median over t > 30 s of the seed-mean tilt NEES / 2) and per-seed fixed
%      tilt offset after the take-off sweep (time mean of the tilt error, t > 53 s, over the
%      time-mean tilt sigma) for every run.
%   3) Selection rule (committed before the runs): E0-std = C0 or C1, the one with the lower
%      tilt NEES/dof on set A; the ordering on set B is reported as confirmed or not. The
%      choice follows set A either way.
%   Also: C0 on set A reproduces stage 1 exactly (information). Writes results/stage1c.mat.
root = add_project_paths();
A = 92101:92120;
B = 92121:92140;
runs = {'C0', 'A', A; 'C0', 'B', B; 'C1', 'A', A; 'C1', 'B', B; 'C2', 'A', A};
for k = 1:size(runs, 1)
    nm = sprintf('%s_%s', runs{k, 1}, runs{k, 2});
    fprintf('--- %s ---\n', nm);
    S.(nm).ok = check_stage1(sprintf('stage1c_%s_%s_part*.mat', runs{k, 1}, runs{k, 2}), runs{k, 3}, ['stage1c_' nm '.mat']);
    L = load(fullfile(root, 'results', ['stage1c_' nm '.mat']));
    S.(nm).stage1 = L.S;
    R = load_set(root, sprintf('stage1c_%s_%s_part*.mat', runs{k, 1}, runs{k, 2}));
    m = metrics(R, 53);
    S.(nm).tilt_dof = m.tilt_dof;
    S.(nm).off_rel = m.off_rel;
    S.(nm).seed = [R.seed];
end
fprintf('\n| config | set | T1.1 | T1.2 | T1.3 | 9-dof NEES median | NIS share in band | b_g within 2 sigma x/y/z | tilt NEES/dof | median |offset|/sigma | max |offset|/sigma |\n|---|---|---|---|---|---|---|---|---|---|---|\n');
for k = 1:size(runs, 1)
    nm = sprintf('%s_%s', runs{k, 1}, runs{k, 2});
    s1 = S.(nm).stage1;
    fprintf('| %s | %s | %s | %s | %s | %.1f | %.1f%% | %d/%d/%d | %.2f | %.2f | %.2f |\n', runs{k, 1}, runs{k, 2}, ...
        pf(s1.ok(1)), pf(s1.ok(2)), pf(s1.ok(3)), median(s1.nees_mean(s1.t > 30)), 100*s1.f2, s1.cnt, ...
        S.(nm).tilt_dof, median(S.(nm).off_rel), max(S.(nm).off_rel));
end
for k = 1:size(runs, 1)
    nm = sprintf('%s_%s', runs{k, 1}, runs{k, 2});
    fprintf('%s per seed |offset|/sigma: %s\n', nm, sprintf('%.1f ', S.(nm).off_rel));
end
% --- selection rule ---------------------------------------------------------------------------
if S.C1_A.tilt_dof < S.C0_A.tilt_dof
    S.choice = 'C1';
else
    S.choice = 'C0';
end
S.confirmed_B = (S.C1_B.tilt_dof < S.C0_B.tilt_dof) == strcmp(S.choice, 'C1');
fprintf('\nSelection: set A tilt NEES/dof C0 %.2f, C1 %.2f -> E0-std = %s; set B C0 %.2f, C1 %.2f -> ordering %s\n', ...
    S.C0_A.tilt_dof, S.C1_A.tilt_dof, S.choice, S.C0_B.tilt_dof, S.C1_B.tilt_dof, ...
    ternary(S.confirmed_B, 'confirmed', 'NOT confirmed'));
% --- C0 on A = stage 1 (information) -----------------------------------------------------------
R1 = load_set(root, 'stage1_part*.mat');
R0 = load_set(root, 'stage1c_C0_A_part*.mat');
f = {'seed', 't', 'x', 'P', 'xt', 't_nis', 'nis', 'wind_source'};
same = true;
for i = 1:numel(R1)
    for j = 1:numel(f)
        same = same && isequaln(R1(i).(f{j}), R0(i).(f{j}));
    end
end
S.c0_reproduces_stage1 = same;
fprintf('C0 on set A reproduces stage 1 exactly: %s\n', ternary(same, 'yes', 'NO'));
save(fullfile(root, 'results', 'stage1c.mat'), 'S', '-v7');
end

function m = metrics(R, t_sw)
N = numel(R);
t = R(1).t;
in30 = t > 30;
insw = t > t_sw;
Et = zeros(N, numel(t));
off = zeros(N, 2);
sg = zeros(N, 1);
for i = 1:N
    for j = 1:numel(t)
        e = R(i).xt(5:6, j) - R(i).x(5:6, j);
        Et(i, j) = e.'*(R(i).P(5:6, 5:6, j)\e);
    end
    et = R(i).xt(5:6, insw) - R(i).x(5:6, insw);
    off(i, :) = mean(et, 2).';
    sg(i) = mean(sqrt(0.5*(squeeze(R(i).P(5, 5, insw)) + squeeze(R(i).P(6, 6, insw)))));
end
m.tilt_dof = median(mean(Et(:, in30), 1))/2;
m.off_rel = sqrt(sum(off.^2, 2))./sg;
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

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end

function s = ternary(b, x, y)
if b
    s = x;
else
    s = y;
end
end
