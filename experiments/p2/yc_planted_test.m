1;
% YC_PLANTED_TEST (script; DM_criteria.md stopping rule): drag recovery on 10 planted NM figure-eights (3 loops, half
% width 10 m, 45 s), heading held vs heading changes (90 deg, 2 cycles per loop); free constant wind (E1G_DRAGFIT, LQM)
% vs whole series (E1G_DRAGFIT_SM). Passed if within 15 % on both axes at 5 and 8 m/s in >= 8 of 10 seeds.
function e = ev(c, v)
  if ~c.ok, e = [NaN; NaN]; return; end
  switch c.form
    case 'Q', e = c.c(:, 1)*v^2;
    case 'L', e = c.c(:, 1)*v;
    otherwise, e = c.c(:, 1)*v + c.c(:, 2)*v^2;
  end
endfunction
cd('/home/user/yaw-modulated-gnss-denied-uav'); addpath('checks'); root = add_project_paths(); for d = {'wpr','wps','wpn','p2'}, addpath(fullfile(root, 'experiments', d{1})); end
warning('off', 'all');
p = params_default(); ww = wpr_params(p); g = e1g_params(p, ww);
res = [];
for sd = 1:10
  rs = rand_stream(100 + sd); dt = 0.2; T8 = 45; nl = 3; n = round(nl*T8/dt); t = (0:n - 1)*dt;
  u = mod(t, T8)/T8; phi = 2*pi*u - sin(2*pi*u); dphi = 2*pi*(1 - cos(2*pi*u))/T8;
  vg = 10*[-cos(phi); cos(2*phi)].*dphi;                     % the NM figure-eight (Gerono, half width 10 m, 45 s)
  wm = (4 + 8*stream_rand(rs, 1, 1))*[cos(2*pi*stream_rand(rs, 1, 1)); sin(2*pi*stream_rand(rs, 1, 1))];
  sg = 0.4 + 0.8*stream_rand(rs, 1, 1); Tg = 3 + 6*stream_rand(rs, 1, 1);
  a = exp(-dt/Tg); gst = zeros(2, n); for j = 2:n, gst(:, j) = a*gst(:, j - 1) + sg*sqrt(1 - a^2)*stream_randn(rs, 2, 1); end
  w = wm + gst;
  c1 = 0.29 + 0.1*stream_rand(rs, 2, 1); c2 = 0.006 + 0.004*stream_rand(rs, 2, 1); b = 0.05*stream_randn(rs, 2, 1);
  for yaw = [0 1]
    psi = yaw*(pi/2)*sin(2*pi*2*u);                         % 90 deg, 2 cycles per loop (q.traj yaw_amp / yaw_cycles)
    A = zeros(2, n);
    for j = 1:n, R = [cos(psi(j)) -sin(psi(j)); sin(psi(j)) cos(psi(j))]; v = R.'*(vg(:, j) - w(:, j)); A(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.1*stream_randn(rs, 2, 1); end
    gf = g; gf.forms = 'LQM';
    cf = e1g_dragfit(vg, psi, A, gf);                         % free constant wind
    cs = e1g_dragfit_sm(vg, psi, A, g, struct('sig', sg, 'T', Tg, 'q', 0.03), t(end), wm + 1, 0.12);   % whole series
    for v = [5 8]
      tr = c1*v + c2*v^2;
      res(end + 1, :) = [sd, yaw, v, max(abs(ev(cf, v)./tr - 1)), max(abs(ev(cs, v)./tr - 1))]; %#ok<SAGROW>
    end
  end
end
for yaw = [0 1]
  for v = [5 8]
    k = res(:, 2) == yaw & res(:, 3) == v;
    printf('heading sweep %d, %d m/s: seeds within 15 %% on both axes: free constant wind %d / 10, whole series %d / 10 | median worst-axis error %.2f / %.2f\n', ...
      yaw, v, sum(res(k, 4) <= 0.15), sum(res(k, 5) <= 0.15), median(res(k, 4)), median(res(k, 5)));
  end
end
