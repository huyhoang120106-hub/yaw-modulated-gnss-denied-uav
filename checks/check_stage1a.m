function S = check_stage1a()
%CHECK_STAGE1A Staged validation, stage 1a: diagnosis of the stage 1 tilt inconsistency
%   (analysis/staged/stage1a.md). E0 unchanged; one truth factor removed at a time
%   (STAGE1_RUN variants D0-D4, development seeds 92101-92120, GNSS on for 600 s).
%   Check C1a.0: D0 reproduces stage 1 exactly (results/stage1_part*.mat; every logged field
%   except the wall time) -> PASS / FAIL. Reported per variant (no thresholds; diagnosis):
%     - tilt NEES/dof: the seed-mean tilt NEES / 2 at each 1 Hz step, median over t > 30 s;
%     - the 9-dof NEES/dof (same median), and the share of GNSS NIS epochs in the stage 1 band;
%     - per-seed fixed tilt offset after the take-off sweep: time mean of the tilt error over
%       53 < t <= 600 s (N, E), its magnitude in mrad and over the time-mean tilt sigma.
%   Wind segment of every seed (the D0 / measured series): mean and std of the speed, max speed,
%   max gust (max speed - mean), turbulence intensity std/mean. Writes results/stage1a.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpn'));
V = {'D0', 'D1', 'D2', 'D3', 'D4'};
t_sw = 53;                          % s, end of the two take-off sweep cycles (5 + 2 x 24 s)
S = struct();
for v = 1:numel(V)
    R = load_set(root, sprintf('stage1a_%s_part*.mat', V{v}));
    assert(numel(R) == 20 && isequal([R.seed], 92101:92120), '%s: needs seeds 92101-92120', V{v});
    S.(V{v}) = metrics(R, t_sw);
    S.(V{v}).R = R;
end
% --- C1a.0: D0 = stage 1 -------------------------------------------------------------------
R1 = load_set(root, 'stage1_part*.mat');
f = {'seed', 't', 'x', 'P', 'xt', 't_nis', 'nis', 'wind_source'};
same = true;
for i = 1:20
    for k = 1:numel(f)
        same = same && isequaln(R1(i).(f{k}), S.D0.R(i).(f{k}));
    end
end
fprintf('C1a.0 D0 reproduces stage 1 exactly (20 seeds, all logged fields but wall time): %s\n', pf(same));
S.reproduced = same;
% --- per-variant table --------------------------------------------------------------------
fprintf('\n| variant | tilt NEES/dof (median, t > 30 s) | 9-dof NEES/dof | NIS in band | |offset| RMS over seeds [mrad] | median |offset|/sigma |\n|---|---|---|---|---|---|\n');
for v = 1:numel(V)
    m = S.(V{v});
    fprintf('| %s | %.2f | %.2f | %.1f%% | %.2f | %.2f |\n', V{v}, m.tilt_dof, m.all_dof, 100*m.nis_in, ...
        1e3*sqrt(mean(m.off_mag.^2)), median(m.off_rel));
end
fprintf('\nPer-seed |offset| [mrad] (|offset|/sigma), D0 ... D4:\n');
for i = 1:20
    fprintf('%d:', S.D0.R(i).seed);
    for v = 1:numel(V)
        fprintf(' %.1f (%.1f)', 1e3*S.(V{v}).off_mag(i), S.(V{v}).off_rel(i));
    end
    fprintf('; tilt NEES/dof D0 %.1f\n', S.D0.tilt_seed(i));
end
% --- wind segments ------------------------------------------------------------------------
n = wpn_params(params_default());
mf = fullfile(root, 'results', 'wpn_motus');
W = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
nseg = round(600*W.fs) + 2;
ws = zeros(20, 5);
for i = 1:20
    src = S.D0.R(i).wind_source;
    id = find(strcmp(W.files, src.file));
    seg = W.w{id}(:, src.start:src.start + nseg - 1);
    sp = sqrt(sum(seg.^2, 1));
    ws(i, :) = [mean(sp), std(sp), max(sp), max(sp) - mean(sp), std(sp)/mean(sp)];
end
S.wind = ws;
k = find([S.D0.R.seed] == 92107);
o = setdiff(1:20, k);
fprintf('\nWind segment (speed): mean, std, max, max gust (max - mean) [m/s], TI\n');
fprintf('92107 (%s): %.2f, %.2f, %.2f, %.2f, %.2f\n', S.D0.R(k).wind_source.file(end - 18:end), ws(k, :));
fprintf('other 19, median [min, max]: ');
for c = 1:5
    fprintf('%.2f [%.2f, %.2f]  ', median(ws(o, c)), min(ws(o, c)), max(ws(o, c)));
end
fprintf('\n');
for i = 1:20
    fprintf('  %d %s: %.2f %.2f %.2f %.2f %.2f\n', S.D0.R(i).seed, S.D0.R(i).wind_source.file(end - 18:end - 10), ws(i, :));
end
S = rmfield_R(S, V);
save(fullfile(root, 'results', 'stage1a.mat'), 'S', '-v7');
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
m.tilt_seed = mean(Et(:, in30), 2)/2;
Z = reshape([R.nis], [], N).';
band = [2*gammaincinv(0.025, N), 2*gammaincinv(0.975, N)]/N;
mz = mean(Z, 1);
m.nis_in = mean(mz >= band(1) & mz <= band(2));
m.off = off;
m.off_mag = sqrt(sum(off.^2, 2));
m.off_rel = m.off_mag./sg;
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

function S = rmfield_R(S, V)
for v = 1:numel(V)
    S.(V{v}) = rmfield(S.(V{v}), 'R');
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
