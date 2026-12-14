% WL_TRUTH_LAW (script; analysis/staged/env/WL_diag.md): the same wind-law fit as E2 (E2_WIND_LAW, E1G_PARAMS settings)
% applied to the TRUE wind of S3's 150 segments (data/s3_wind.mat, 1 Hz), windows 200-1100 s and 1100-1600 s. Diagnosis only.
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); add_project_paths; for d = {'wpr','wps','wpn','p2'}, addpath(fullfile('experiments', d{1})); end
S = load('data/s3_wind.mat'); fs = S.fs; printf('fs %g, components %s, duration %.0f s\n', fs, S.components, size(S.segs_cms, 3)/fs);
p = params_default(); w = wpr_params(p); g = e1g_params(p, w);
T = textscan(fileread('data/s3_segments.csv'), '%f %f %s %s %s %s %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
cls = T{3};
out = NaN(150, 8);
for i = 1:150
  w = double(squeeze(S.segs_cms(i, 1:2, :)))/100;      % N, E [m/s]
  n1 = round(fs);
  w1 = w(:, 1:n1:end);                                  % 1 Hz
  t1 = 0:size(w1, 2) - 1;
  a = find(t1 >= 200 & t1 < 1100); b = find(t1 >= 1100 & t1 < min(2000, numel(t1)));
  la = e2_wind_law(t1(a), w1(:, a), g); lb = e2_wind_law(t1(b), w1(:, b), g);
  if ~isempty(la), out(i, 1:4) = [la.sig la.T la.q la.sn]; end
  if ~isempty(lb), out(i, 5:8) = [lb.sig lb.T lb.q lb.sn]; end
end
save('results/env/wl_truth_law.mat', 'out');
md = @(x) median(x(~isnan(x)));
for c = {'light', 'moderate', 'strong'}
  k = strcmp(cls, c{1});
  printf('%-8s truth law before (200-1100 s): sig %.2f T %.1f q %.3f | after (1100-): sig %.2f T %.1f q %.3f | share q after > 1.5 x before %.2f\n', c{1}, ...
    md(out(k,1)), md(out(k,2)), md(out(k,3)), md(out(k,5)), md(out(k,6)), md(out(k,7)), mean(out(k,7) > 1.5*out(k,3)));
end
save('results/env/wl_truth_law.mat', 'out');
