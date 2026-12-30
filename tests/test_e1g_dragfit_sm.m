% NOTE (2026-12-01): work in progress for stage DS; it does not pass yet (DM_criteria.md). Kept so the next fix runs on it.
% DIAGNOSIS (code review 2026-12-02, AUDIT_2026-12-02.md): not a code defect but a weakness of the fit. The wind's
% smoothness prior penalises only block-to-block changes, so a CONSTANT wind offset is free; with a +-69 deg heading
% sweep the drag data barely pin it, and the solver lands in degenerate minima (wind 14 m/s for 6, bias -0.8 to -1.3
% for 0.05, drag 0.2x) on some seeds and in good ones (1.2x) on others. A fix (a prior on the mean wind or the bias,
% multiple starts) is a method change with its own criteria.
% TEST_E1G_DRAGFIT_SM Stage DS: the whole-series drag calibration on planted data. A figure-eight-like heading sweep at
% 5 Hz for 60 s, a wind of 6 m/s plus a Gauss-Markov gust (sigma 0.6 m/s, T 4 s), a LINEAR truth drag (0.35 / 0.29 1/s)
% plus a small quadratic part, accelerometer noise 0.1 m/s^2 and a bias. The fit must pick a form whose effective drag
% at 5 and 8 m/s is within 15 % of the truth on both axes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
rs = rand_stream(5);
n = 300; dt = 0.2; t = (0:n - 1)*dt;
psi = 1.2*sin(2*pi*t/45);
vg = 4*[cos(2*pi*t/22.5); sin(2*pi*t/45)];          % ground velocity of a figure-eight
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
cal = e1g_dragfit_sm(vg, psi, A, g, law, t(end), [5; 0], 0.1);
assert(cal.ok, 'fit failed');
for v = [5 8]
    tr = c1*v + c2*v^2;
    switch cal.form
        case 'L', es = cal.c(:, 1)*v;
        case 'Q', es = cal.c(:, 1)*v^2;
        otherwise, es = cal.c(:, 1)*v + cal.c(:, 2)*v^2;
    end
    assert(all(abs(es./tr - 1) < 0.15), sprintf('drag at %d m/s off: %s', v, mat2str(es./tr, 3)));
end
fprintf('test_e1g_dragfit_sm: pass (form %s, rmse_hold %s)\n', cal.form, mat2str(cal.rmse_hold, 3));
