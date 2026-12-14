1;
% DC_OFFSET_FIT (script; DC.md, DM_criteria.md): drag calibration with the filter's wind per fix PLUS a fitted constant
% offset (the filter's gusts kept, its drag-model bias removed), forms L, Q and mixed (>= 0), chosen by the same
% alternating-chunk holdout as E1G_DRAGFIT. Run on the stored calibration data (e1cal.dat) of the Octave pilot
% flights and compared with the truth drag. Diagnosis only.
function [c, b, ssr] = fitform(vb, A, form)
  s = sqrt(sum(vb.^2, 1)); n = size(vb, 2); c = zeros(2, 2); b = zeros(2, 1); ssr = 0;
  for i = 1:2
    switch form
      case 'L', M = [-vb(i, :).', ones(n, 1)];
      case 'Q', M = [-(s.*vb(i, :)).', ones(n, 1)];
      otherwise, M = [-vb(i, :).', -(s.*vb(i, :)).', ones(n, 1), -ones(n, 1)];
    end
    if form == 'M'
      x = lsqnonneg(M, A(i, :).'); c(i, :) = x(1:2).'; b(i) = x(3) - x(4); r = A(i, :).' - M*x;
    else
      x = M\A(i, :).'; r = A(i, :).' - M*x; b(i) = x(2);
      if form == 'L', c(i, 1) = x(1); else, c(i, 2) = x(1); end
    end
    ssr = ssr + sum(r.^2);
  end
endfunction
function vb = body(U, P, W, d)
  n = size(U, 2); vb = zeros(2, n);
  for j = 1:n
    R = [cos(P(j)) -sin(P(j)); sin(P(j)) cos(P(j))];
    vb(:, j) = R.'*(U(:, j) - W(:, j) - d);
  end
endfunction
function [c, d, ssr] = fitoff(U, P, A, W, form)
  f = @(d) nth(fitform_ssr(body(U, P, W, d(:)), A, form));
  best = Inf; d0 = [0; 0];
  for a = -4:1:4, for e = -4:1:4
    v = f([a; e]); if v < best, best = v; d0 = [a; e]; end
  end, end
  d = fminsearch(f, d0, optimset('Display', 'off', 'TolX', 1e-3));
  [c, ~, ssr] = fitform(body(U, P, W, d(:)), A, form);
endfunction
function v = fitform_ssr(vb, A, form)
  [~, ~, v] = fitform(vb, A, form);
endfunction
function v = nth(x)
  v = x;
endfunction
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); add_project_paths; for dd = {'wpr','wps','wpn','p2'}, addpath(fullfile('experiments', dd{1})); end
p = params_default(); w = wpr_params(p); g = e1g_params(p, w);
F = [dir('results/env/wlpilot_*.mat'); dir('results/env/v4pilot_*.mat'); dir('results/env/dmpilot_*.mat'); dir('results/env/v3pilot_*.mat')];
V = [5 8]; R = []; forms = 'LQM';
for i = 1:numel(F)
  Z = load(fullfile('results/env', F(i).name)); o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
  if isempty(o) || isempty(o.S) || isempty(o.S.env.e1cal), continue; end
  dt = o.S.env.e1cal.dat; Pp = Z.r.params; D1 = diag(Pp.truth_D1); D2 = diag(Pp.truth_D2); m = Pp.m_truth;
  n = size(dt.U, 2); ia = mod(floor((0:n - 1)/g.chunk), 2) == 0; ib = ~ia;
  rh = zeros(1, 3);
  for q = 1:3
    for sw = 1:2
      if sw == 1, tr = ia; te = ib; else, tr = ib; te = ia; end
      [c, d] = fitoff(dt.U(:, tr), dt.P(tr), dt.A(:, tr), dt.W(:, tr), forms(q));
      vb = body(dt.U(:, te), dt.P(te), dt.W(:, te), d(:)); s = sqrt(sum(vb.^2, 1));
      [~, bb] = fitform(body(dt.U(:, tr), dt.P(tr), dt.W(:, tr), d(:)), dt.A(:, tr), forms(q));
      pr = -(c(:, 1).*vb + c(:, 2).*(s.*vb)) + bb;
      rh(q) = rh(q) + sqrt(mean((dt.A(:, te) - pr).^2, 'all'))/2;
    end
  end
  [~, qb] = min(rh); [c, d] = fitoff(dt.U, dt.P, dt.A, dt.W, forms(qb));
  row = [];
  for v = V
    t = (D1(1:2)*v + D2(1:2)*v^2)/m; e = c(:, 1)*v + c(:, 2)*v^2; row = [row, e./t]; %#ok<AGROW>
  end
  R(:, :, end + 1) = row; %#ok<AGROW>
  printf('%-40s form %s offset [%5.2f %5.2f] m/s | ratio x,y @5 %.2f %.2f @8 %.2f %.2f\n', F(i).name, forms(qb), d, row(:, 1), row(:, 2));
end
R = R(:, :, 2:end);
for k = 1:2
  x = R(:, k, :); printf('offset method at %d m/s: median %.2f, share of axes in [0.8, 1.25] %.2f (n %d)\n', V(k), median(x(:)), mean(x(:) >= 0.8 & x(:) <= 1.25), numel(x));
end
