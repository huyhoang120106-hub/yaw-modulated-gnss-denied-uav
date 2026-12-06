1;
% DC_OFFLINE_FIT (script; DC.md): refit the stored drag-calibration data (e1cal.dat) of the Octave pilot flights with
% four methods and compare with the truth drag: (a) filter wind, LQ; (b) filter wind, mixed >= 0; (c) free constant
% wind, LQ; (d) free constant wind, mixed >= 0. Diagnosis only.
function e = ev(c, v)
  switch c.form
    case 'Q', e = c.c(:)*v^2;
    case 'L', e = c.c(:)*v;
    otherwise, e = c.c(:, 1)*v + c.c(:, 2)*v^2;
  end
endfunction
function c = nnm(U, P, A, W)
  % per body axis: A_i = -(c1 v_i + c2 |v| v_i) + b_i, c1, c2 >= 0 (lsqnonneg), b free (b = bp - bn)
  n = size(U, 2); vb = zeros(2, n);
  for j = 1:n
    R = [cos(P(j)) -sin(P(j)); sin(P(j)) cos(P(j))];
    vb(:, j) = R.'*(U(:, j) - W(:, j));
  end
  s = sqrt(sum(vb.^2, 1));
  c = zeros(2, 2);
  for i = 1:2
    M = [-vb(i, :).', -(s.*vb(i, :)).', ones(n, 1), -ones(n, 1)];
    x = lsqnonneg(M, A(i, :).');
    c(i, :) = x(1:2).';
  end
endfunction
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); add_project_paths; for d = {'wpr','wps','wpn','p2'}, addpath(fullfile('experiments', d{1})); end
p = params_default(); w = wpr_params(p); g = e1g_params(p, w);
F = [dir('results/env/wlpilot_*.mat'); dir('results/env/v4pilot_*.mat'); dir('results/env/dmpilot_*.mat'); dir('results/env/v3pilot_*.mat')];
V = [5 8];
R = [];
for i = 1:numel(F)
  Z = load(fullfile('results/env', F(i).name)); o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
  if isempty(o) || isempty(o.S) || isempty(o.S.env.e1cal), continue; end
  d = o.S.env.e1cal.dat; P = Z.r.params; D1 = diag(P.truth_D1); D2 = diag(P.truth_D2); m = P.m_truth;
  tr = @(v) (D1(1:2)*v + D2(1:2)*v^2)/m;
  row = [];
  % (a) as now: filter wind, forms LQ
  ga = g; ga.forms = 'LQ'; ca = e1g_dragfit(d.U, d.P, d.A, ga, d.W);
  % (b) filter wind, nonnegative mixed form (own LS)
  % (c) free constant wind, forms LQ ; (d) free constant wind, nonnegative mixed
  gc = g; gc.forms = 'LQ'; cc = e1g_dragfit(d.U, d.P, d.A, gc);
  cb = nnm(d.U, d.P, d.A, d.W);
  wc = cc.w; if any(~isfinite(wc)), wc = mean(d.W, 2); end
  cd = nnm(d.U, d.P, d.A, repmat(wc, 1, size(d.U, 2)));
  for v = V
    t = tr(v);
    ra = ev(ca, v)./t; rb = (cb(:,1)*v+cb(:,2)*v^2)./t; rc = ev(cc, v)./t; rd = (cd(:,1)*v+cd(:,2)*v^2)./t;
    row = [row, [ra; rb; rc; rd]]; %#ok<AGROW>
  end
  R(:, :, end + 1) = row; %#ok<AGROW>
  printf('%-40s a:%s c:%s | ratio x,y @5: a %.2f %.2f  b %.2f %.2f  c %.2f %.2f  d %.2f %.2f\n', F(i).name, ca.form, cc.form, row(1,1), row(2,1), row(3,1), row(4,1), row(5,1), row(6,1), row(7,1), row(8,1));
end
R = R(:, :, 2:end);
md = @(x) median(x(:));
for k = 1:2
  printf('median at %d m/s: (a) filter wind LQ %.2f | (b) filter wind, mixed >=0 %.2f | (c) free wind LQ %.2f | (d) free wind, mixed >=0 %.2f\n', V(k), ...
    md(R(1:2, k, :)), md(R(3:4, k, :)), md(R(5:6, k, :)), md(R(7:8, k, :)));
end
for k = 1:2
  sh = @(x) mean(x(:) >= 0.8 & x(:) <= 1.25);
  printf('share of axes within [0.8, 1.25] at %d m/s: (a) %.2f (b) %.2f (c) %.2f (d) %.2f  (n axes %d)\n', V(k), sh(R(1:2,k,:)), sh(R(3:4,k,:)), sh(R(5:6,k,:)), sh(R(7:8,k,:)), numel(R(1:2,k,:)));
end
