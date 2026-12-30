% TEST_E1G_DRAGFIT_SM_ONEWIND Stage CF V7 / flyer e2cmw (analysis/staged/env/CF_criteria.md, revision 4): E1G_DRAGFIT_SM
% with the wind held as one unknown for the window (g.sm_blk = g.sm_blk_one). On planted data with a constant wind
% (no gusts) and a figure-eight-like ground velocity, the drag at 5 m/s and the mean wind are recovered; the setting is
% longer than the window, so the fit has one wind block.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default(); ww = wpr_params(p); g = e1g_params(p, ww);
assert(isfield(g, 'sm_blk_one') && g.sm_blk_one > g.sm_blk, 'test_e1g_dragfit_sm_onewind: sm_blk_one missing or short');
rs = rand_stream(7);
n = 500; dt = 0.2; t = (0:n - 1)*dt;
assert(g.sm_blk_one > t(end), 'test_e1g_dragfit_sm_onewind: one block must span the window');
psi = 1.2*sin(2*pi*t/45);
vg = 7*[cos(2*pi*t/22.5); sin(2*pi*t/45)];          % a wide loop: own speed comparable to the wind
w = [6; 1]*ones(1, n);                               % constant wind, no gusts
c1 = [0.35; 0.29]; c2 = [0.007; 0.006]; b = [0.05; -0.03];
A = zeros(2, n);
for j = 1:n
    R = [cos(psi(j)) -sin(psi(j)); sin(psi(j)) cos(psi(j))];
    v = R.'*(vg(:, j) - w(:, j));
    A(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.05*stream_randn(rs, 2, 1);
end
law = struct('sig', 0.6, 'T', 4, 'q', 0.03);
g1 = g; g1.sm_blk = g.sm_blk_one;
cal = e1g_dragfit_sm(vg, psi, A, g1, law, t, [5; 0], 0.05);
assert(cal.ok, 'test_e1g_dragfit_sm_onewind: fit failed');
V = 5;
tr = c1*V + c2*V^2;
switch cal.form
    case 'Q', es = cal.c(:)*V^2;
    case 'L', es = cal.c(:)*V;
    otherwise, es = cal.c(:, 1)*V + cal.c(:, 2)*V^2;
end
assert(all(abs(es./tr - 1) < 0.05), sprintf('test_e1g_dragfit_sm_onewind: drag at 5 m/s off: %s', mat2str(es./tr, 3)));
assert(norm(cal.w - [6; 1]) < 0.3, sprintf('test_e1g_dragfit_sm_onewind: wind off: %s', mat2str(cal.w, 3)));
fprintf('test_e1g_dragfit_sm_onewind: pass (drag %s, wind %s)\n', mat2str(es./tr, 3), mat2str(cal.w.', 3));
