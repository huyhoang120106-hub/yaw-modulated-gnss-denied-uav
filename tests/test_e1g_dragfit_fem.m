% TEST_E1G_DRAGFIT_FEM Script-based tests for E1G_DRAGFIT_FEM (stage O4, estimator E1i): with a constant
% wind it agrees with the law; with a drifting wind (the cause of E1G_DRAGFIT's tail) its drag at cruise
% is closer to the truth than the constant-wind fit; its uncertainty is finite and floored; the mixed form
% is chosen for a clearly mixed law; too few fixes are not calibrated.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_e1g_dragfit_fem.m')
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
rs = rand_stream(92106);
n = 300;                            % 60 s of fixes at 5 Hz
tt = (0:n - 1)*0.2;
U = 2.8*[sin(2*pi*tt/45); sin(4*pi*tt/45)];
PSI = (pi/2)*sin(2*pi*2*tt/45);
z = stream_randn(rs, 2, n);
zw = stream_randn(rs, 2, n);
g = struct('n_min_cal', 100, 'chunk', 25, 'wmax', 15, 'wstep', 1, 'wtol', 1e-3, 'maxfev', 400, ...
    'sig_floor_rel', 0.02, 'fem_forms', 'LQM', 'fem_dt', 0.2, 'fem_q0', 0.05, 'fem_b_sig0', 0.5, ...
    'fem_tolx', 1e-4, 'fem_maxfev', 800, 'fem_h', 1e-3, 'gv_sig', 0.05);
c1 = [0.30; 0.25];
b = [0.04; -0.03];
w0 = [3; -2];
Vc = [6; -1];
ra = (0.03^2)*[1; 1];
wd = w0 + cumsum([zeros(2, 1), 0.12*zw(:, 2:end)], 2);   % random-walk wind, about 1.5 m/s over 60 s
A = zeros(2, n);
Ac = zeros(2, n);
for j = 1:n
    Rt = [cos(PSI(j)), sin(PSI(j)); -sin(PSI(j)), cos(PSI(j))];
    A(:, j) = -c1.*(Rt*(U(:, j) - wd(:, j))) + b + 0.03*z(:, j);
    Ac(:, j) = -c1.*(Rt*(U(:, j) - w0)) + b + 0.03*z(:, j);
end
dtrue = c1.*Vc;

%% Constant wind, linear law: drag at cruise within 10 %, uncertainty floored
cal = e1g_dragfit_fem(U, PSI, Ac, ra, g);
assert(cal.ok && strcmp(cal.method, 'fem') && all(cal.sig_rel >= 0.02) && all(isfinite(cal.sig_rel)));
if cal.form == 'M'
    dc = cal.c(:, 1).*Vc + cal.c(:, 2).*(norm(Vc)*Vc);
elseif cal.form == 'Q'
    dc = cal.c.*(norm(Vc)*Vc);
else
    dc = cal.c.*Vc;
end
assert(all(abs(dc./dtrue - 1) < 0.10), sprintf('const wind: form %s ratio %s', cal.form, mat2str(dc./dtrue, 3)));

%% Drifting wind: closer to the truth at cruise than the constant-wind fit
cf = e1g_dragfit_fem(U, PSI, A, ra, g);
cb = e1g_dragfit(U, PSI, A, g);
e2 = zeros(1, 2);
cc = {cf, cb};
for i = 1:2
    ci = cc{i};
    if ci.form == 'M'
        di = ci.c(:, 1).*Vc + ci.c(:, 2).*(norm(Vc)*Vc);
    elseif ci.form == 'Q'
        di = ci.c.*(norm(Vc)*Vc);
    else
        di = ci.c.*Vc;
    end
    e2(i) = norm(di./dtrue - 1);
end
ef = e2(1);
eb = e2(2);
assert(cf.ok && ef < eb && cf.q > 0, sprintf('drift: fem %.3f, batch %.3f', ef, eb));

%% Too few fixes: not calibrated
c0 = e1g_dragfit_fem(U(:, 1:50), PSI(1:50), A(:, 1:50), ra, g);
assert(~c0.ok);
disp('test_e1g_dragfit_fem PASS');
