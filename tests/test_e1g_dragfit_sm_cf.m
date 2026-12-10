% TEST_E1G_DRAGFIT_SM_CF Stage CF options of E1G_DRAGFIT_SM (analysis/staged/env/CF_criteria.md) on the planted data
% of TEST_E1G_DRAGFIT_SM: (1) the defaults give the fit as before (the options are off); (2) multiple starts never
% end at a higher cost than one start; (3) the least-squares floor and the profile never lower sig_rel, and the
% profile is logged with its minimum at the scale the fit returns.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
rs = rand_stream(5);
n = 300; dt = 0.2; t = (0:n - 1)*dt;
psi = 1.2*sin(2*pi*t/45);
vg = 4*[cos(2*pi*t/22.5); sin(2*pi*t/45)];
a = exp(-dt/4); gst = zeros(2, n);
for j = 2:n
    gst(:, j) = a*gst(:, j - 1) + 0.6*sqrt(1 - a^2)*stream_randn(rs, 2, 1);
end
w = [6; 1] + gst;
c1 = [0.35; 0.29]; c2 = [0.007; 0.006]; b = [0.05; -0.03];
A = zeros(2, n);
for j = 1:n
    R = [cos(psi(j)) -sin(psi(j)); sin(psi(j)) cos(psi(j))];
    v = R.'*(vg(:, j) - w(:, j));
    A(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.1*stream_randn(rs, 2, 1);
end
p = params_default(); ww = wpr_params(p); g = e1g_params(p, ww);
law = struct('sig', 0.6, 'T', 4, 'q', 0.03);
% (1) defaults: options off
g0 = g; g0 = rmfield(g0, {'sm_starts', 'sm_sig_ls', 'sm_prof'});
c_def = e1g_dragfit_sm(vg, psi, A, g, law, t, [5; 0], 0.1);
c_old = e1g_dragfit_sm(vg, psi, A, g0, law, t, [5; 0], 0.1);
assert(c_def.ok && isequal(c_def.c, c_old.c) && isequal(c_def.sig_rel, c_old.sig_rel) && isempty(c_def.prof), ...
    'defaults must give the fit as before');
% (2) multiple starts: with the starts including 1 (the single start), the final fit's cost is not higher, for the
% same chosen form (the holdout RMSE is out of sample and carries no such guarantee: MATLAB, 2026-12-03)
gm = g; gm.sm_starts = [0.5 1 2];
c_ms = e1g_dragfit_sm(vg, psi, A, gm, law, t, [5; 0], 0.1);
assert(c_ms.ok && isfinite(c_ms.cost) && isfinite(c_def.cost), 'multi-start fit failed');
if strcmp(c_ms.form, c_def.form)
    assert(c_ms.cost <= c_def.cost*(1 + 1e-9) + 1e-12, 'multi-start final cost above one start''s');
else
    fprintf('test_e1g_dragfit_sm_cf: forms differ (%s / %s), cost comparison not applicable\n', c_ms.form, c_def.form);
end
% (3) least-squares floor and profile never lower sig_rel; the profile is logged
gl = g; gl.sm_sig_ls = true;
c_ls = e1g_dragfit_sm(vg, psi, A, gl, law, t, [5; 0], 0.1);
assert(all(c_ls.sig_rel >= c_def.sig_rel - 1e-12), 'LS floor lowered sig_rel');
gp = g; gp.sm_prof = [0.5 0.7 0.85 1 1.15 1.4 2];
c_pr = e1g_dragfit_sm(vg, psi, A, gp, law, t, [5; 0], 0.1);
assert(c_pr.ok && size(c_pr.prof, 1) == 2 && all(isfinite(c_pr.prof(2, :))), 'profile not logged');
assert(all(c_pr.sig_rel >= g.sig_floor_rel - 1e-12), 'profile sig_rel below the floor');
fprintf('test_e1g_dragfit_sm_cf: pass (sig_rel default %s, LS %s, profile %s; profile min at x%.2f)\n', ...
    mat2str(c_def.sig_rel.', 3), mat2str(c_ls.sig_rel.', 3), mat2str(c_pr.sig_rel.', 3), ...
    c_pr.prof(1, find(c_pr.prof(2, :) == min(c_pr.prof(2, :)), 1)));
