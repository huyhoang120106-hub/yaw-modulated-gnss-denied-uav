% DC_EXCITATION_DIAG (script; DC.md): heading range, ground speed and TRUE airspeed range in the stored drag-calibration
% data of the Octave pilot flights. Diagnosis only.
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); add_project_paths; addpath('experiments/p2');
Sw = load('data/s3_wind.mat'); fs = Sw.fs; [~, sall] = s3_cells();
F = dir('results/env/wlpilot_*.mat');
for i = 1:numel(F)
  Z = load(fullfile('results/env', F(i).name)); o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm')); d = o.S.env.e1cal.dat;
  sd = Z.r.seed; i0 = find(sall == sd, 1); wt = double(squeeze(Sw.segs_cms(i0, 1:2, :)))/100;
  tt = linspace(d.t(1), d.t(2), size(d.U, 2)); Wt = wt(:, min(round(tt*fs) + 1, size(wt, 2)));
  va = zeros(2, numel(tt)); for j = 1:numel(tt), R = [cos(d.P(j)) -sin(d.P(j)); sin(d.P(j)) cos(d.P(j))]; va(:, j) = R.'*(d.U(:, j) - Wt(:, j)); end
  s = sqrt(sum(va.^2, 1)); pr = prctile(s, [5 95]); gs = sqrt(sum(d.U.^2, 1));
  printf('%d: heading range %.0f deg | ground speed %.1f-%.1f m/s | TRUE airspeed 5-95 %% %.1f-%.1f m/s | body x airspeed %.1f..%.1f, y %.1f..%.1f\n', sd, rad2deg(range(unwrap(d.P))), min(gs), max(gs), pr, prctile(va(1,:),5), prctile(va(1,:),95), prctile(va(2,:),5), prctile(va(2,:),95));
end
