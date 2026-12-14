1;
% DC_SMOOTH_FIT (script; DM_criteria.md, user 2026-12-01 "do bang ca chuoi so online"): drag calibration over the WHOLE
% series, with the wind a time-varying unknown (one value per 2 s block) held together by its own law (E2's sigma, T, q:
% the wind's change over one 2 s block has variance 2 sig^2 (1 - exp(-2/T)) + 2 q^2), jointly with the drag (forms L, Q, mixed;
% coefficients kept positive) and the accelerometer bias, by Levenberg-Marquardt. No filter wind (no circularity).
% Form by the same alternating-chunk holdout as E1G_DRAGFIT (held-out fixes predicted with the smoothed wind).
% Run on the stored calibration data (e1cal.dat) of the Octave pilot flights against the truth drag. Diagnosis only.
function r = resid(th, U, P, A, blk, K, form, sa, sw, use)
  nc = 2*(1 + (form == 'M')); c = reshape(exp(th(1:nc)), 2, []); b = th(nc + (1:2)); w = reshape(th(nc + 3:end), 2, K);
  u = U - w(:, blk); cp = cos(P); sp = sin(P);
  va = [cp.*u(1, :) + sp.*u(2, :); -sp.*u(1, :) + cp.*u(2, :)];
  s = sqrt(sum(va.^2, 1));
  switch form
    case 'L', pr = -c(:, 1).*va;
    case 'Q', pr = -c(:, 1).*(s.*va);
    otherwise, pr = -(c(:, 1).*va + c(:, 2).*(s.*va));
  end
  e = (A - pr - b)/sa; e(:, ~use) = 0;
  dw = diff(w, 1, 2)/sw;
  r = [e(:); dw(:)];
endfunction
function th = lm(f, th)
  lam = 1e-2; r = f(th); J0 = r.'*r;
  for it = 1:25
    J = zeros(numel(r), numel(th)); h = 1e-5;
    for k = 1:numel(th)
      t2 = th; t2(k) = t2(k) + h; J(:, k) = (f(t2) - r)/h;
    end
    while true
      dth = -(J.'*J + lam*diag(diag(J.'*J) + 1e-9))\(J.'*r);
      r2 = f(th + dth);
      if r2.'*r2 < r.'*r, th = th + dth; r = r2; lam = lam/3; break; end
      lam = lam*4; if lam > 1e8, return; end
    end
    if abs(J0 - r.'*r) < 1e-8*J0, return; end
    J0 = r.'*r;
  end
endfunction
function [c, rh] = fitsm(d, form, law, use, sa)
  n = size(d.U, 2); tt = linspace(0, d.t(2) - d.t(1), n); blk = min(floor(tt/2) + 1, floor(tt(end)/2) + 1); K = max(blk);
  sw = sqrt(2*law.sig^2*(1 - exp(-2/law.T)) + 2*law.q^2);   % change over one 2 s block
  w0 = repmat(mean(d.W, 2), 1, K);
  nc = 2*(1 + (form == 'M'));
  if form == 'Q', c0 = 0.04*ones(2, 1); elseif form == 'L', c0 = 0.35*ones(2, 1); else, c0 = [0.3 0.01; 0.3 0.01]; end
  th = [log(c0(:)); 0; 0; w0(:)];
  f = @(th) resid(th, d.U, d.P, d.A, blk, K, form, sa, sw, use);
  th = lm(f, th);
  c = reshape(exp(th(1:nc)), 2, []);
  if form == 'L', c = [c, zeros(2, 1)]; elseif form == 'Q', c = [zeros(2, 1), c]; end
  r = f(th); e = reshape(r(1:2*n), 2, n)*sa;
  % held-out RMSE: the same model on the unused fixes (wind there from the smoothness chain)
  ff = @(t) resid(t, d.U, d.P, d.A, blk, K, form, sa, sw, ~use); r2 = ff(th); e2 = reshape(r2(1:2*n), 2, n)*sa;
  rh = sqrt(mean(e2(:, ~use).^2, 'all'));
endfunction
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); add_project_paths; for dd = {'wpr','wps','wpn','p2'}, addpath(fullfile('experiments', dd{1})); end
p = params_default(); w = wpr_params(p); g = e1g_params(p, w);
F = [dir('results/env/wlpilot_*.mat'); dir('results/env/v4pilot_*.mat')];
sel = getenv('DC_FILE');
if ~isempty(sel), F = F(strcmp({F.name}, sel)); end
V = [5 8]; R = []; forms = 'LQM';
for i = 1:numel(F)
  Z = load(fullfile('results/env', F(i).name)); o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
  if isempty(o) || isempty(o.S) || isempty(o.S.env.e1cal), continue; end
  d = o.S.env.e1cal.dat; law = o.S.env.e2law; Pp = Z.r.params; D1 = diag(Pp.truth_D1); D2 = diag(Pp.truth_D2); m = Pp.m_truth;
  n = size(d.U, 2); ia = mod(floor((0:n - 1)/g.chunk), 2) == 0;
  sa = o.S.env.e1cal.rmse_hold(2);
  rh = zeros(1, 3);
  for q = 1:3
    [~, r1] = fitsm(d, forms(q), law, ia, sa); [~, r2] = fitsm(d, forms(q), law, ~ia, sa); rh(q) = (r1 + r2)/2;
  end
  [~, qb] = min(rh); c = fitsm(d, forms(qb), law, true(1, n), sa);
  row = [];
  for v = V
    t = (D1(1:2)*v + D2(1:2)*v^2)/m; row = [row, (c(:, 1)*v + c(:, 2)*v^2)./t]; %#ok<AGROW>
  end
  R(:, :, end + 1) = row; %#ok<AGROW>
  printf('%-40s holdout L/Q/M %.3f %.3f %.3f -> %s | ratio x,y @5 %.2f %.2f @8 %.2f %.2f\n', F(i).name, rh, forms(qb), row(:, 1), row(:, 2));
end
R = R(:, :, 2:end);
for k = 1:2
  x = R(:, k, :); printf('smoothed-wind method at %d m/s: median %.2f, share of axes in [0.8, 1.25] %.2f (n %d)\n', V(k), median(x(:)), mean(x(:) >= 0.8 & x(:) <= 1.25), numel(x));
end
