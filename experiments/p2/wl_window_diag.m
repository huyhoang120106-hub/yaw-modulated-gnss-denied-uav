% WL_WINDOW_DIAG (script; WL_diag.md): E2 v2 law on the last 150 / 250 / 900 s of its observed-wind samples vs the true wind on the same samples (Octave flights wlpilot_*). Diagnosis only.
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); root = add_project_paths(); for d = {'wpr','wps','wpn','p2'}, addpath(fullfile('experiments', d{1})); end
p = params_default(); w = wpr_params(p); g = e1g_params(p, w);
Sw = load('data/s3_wind.mat'); fs = Sw.fs; [~, sall] = s3_cells();
seeds = [92796 92781 92793 92769 92707 92660 92701 92751];
R = NaN(numel(seeds), 9);
for is = 1:numel(seeds)
  Z = load(sprintf('results/env/wlpilot_seg_v5_tdb2a_Y0_cle2o_%d.mat', seeds(is))); o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm')); s = o.S.env.e2obs;
  i0 = find(sall == seeds(is), 1); wt = double(squeeze(Sw.segs_cms(i0, 1:2, :)))/100; Wt = wt(:, min(round(s.t*fs) + 1, size(wt, 2)));
  for jj = 1:3
    Tw = [150 250 900](jj); k = s.t >= s.t(end) - Tw;
    lo = e2_wind_law(s.t(k), s.W(:, k), g); lt = e2_wind_law(s.t(k), Wt(:, k), g);
    if ~isempty(lo) && ~isempty(lt), R(is, 3*jj - 2:3*jj) = [lo.sig/lt.sig, lo.T/lt.T, (lo.q + 1e-3)/(lt.q + 1e-3)]; end
  end
  printf('%d: entry-window ratios observed/true  last 150 s: sig %.2f T %.2f q %.2f | last 250 s: %.2f %.2f %.2f | 900 s: %.2f %.2f %.2f\n', seeds(is), R(is, :));
end
md = @(x) median(x(~isnan(x)));
printf('median: 150 s sig %.2f T %.2f q %.2f | 250 s %.2f %.2f %.2f | 900 s %.2f %.2f %.2f\n', arrayfun(@(c) md(R(:, c)), 1:9));
