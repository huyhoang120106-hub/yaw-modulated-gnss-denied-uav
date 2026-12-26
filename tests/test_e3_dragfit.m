% TEST_E3_DRAGFIT Stage S5, ticket T-C: drag calibration in 3D (E3_DRAGFIT_SM, E3_DRAGFIT, E3_DRAGFIT_RES; S5_design.md Section 7 C).
%   The 3D fits replace the heading rotation R(psi)' of the 2D fits by the filter's R_hat at the fix, with the
%   body x, y air velocity v = R_hat' (u3 - [w; 0]) (the vertical wind taken as 0 in the fit).
%   U2   RB = Rz(psi) and U(3, :) = 0: every field of cal equals E1G_DRAGFIT_SM / E1G_DRAGFIT on the planted data of the two 2D tests (<= 1e-10)
%   T    synthetic tilted data (tilt 10-25 deg, vertical speed up to 4 m/s) with known L, Q and M laws (quadratic part with the
%        3D norm): the right form, c within 5 % for L and Q; for M the EFFECTIVE drag at the cruise velocity within 5 %
%        (the linear and quadratic terms of M are nearly collinear over the flown speeds, so their split is not identified)
%   RES  the whole-series residuals equal an independent evaluation of the law (full R_hat, 3D norm), <= 1e-12
%   JC1  the residual Jacobian of the whole-series fit vs central differences, <= 1e-6 relative
% Random draws: dev block 92801-92850 (S5 unit and mechanics checks only), this file takes 92850 downward (92845-92850). No flight.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
ww = wpr_params(p);
g = e1g_params(p, ww);
% largest difference over the fields of two cal structs (strings by equality, NaN positions must agree)
fd = @(x, y) ischar(x)*double(~strcmp(x, y)) + (~ischar(x))*(double(~isequal(size(x), size(y))) + ...
    double(~isequal(isnan(x), isnan(y))) + max([0, reshape(abs(x(isfinite(x) & isfinite(y)) - y(isfinite(x) & isfinite(y))), 1, [])]));
caldiff = @(a, b) max(cellfun(@(f) fd(a.(f), b.(f)), fieldnames(a)));
% Shared by several sections, set here because every %% section runs alone under runtests (bug L14): the batch-fit settings and the
% bias of U2b and T, the tilted attitudes of T and JC1 (RBt; the sections T and JC1 read the other variables of this block as well).
gb = struct('n_min_cal', 100, 'chunk', 25, 'wmax', 15, 'wstep', 1, 'wtol', 1e-3, 'maxfev', 400, 'sig_floor_rel', 0.02);
b = [0.04; -0.03];
n = 300;
tt = (0:n - 1)*0.2;
U = 2.8*[sin(2*pi*tt/45); sin(4*pi*tt/45)];
u3 = 4.0*sin(2*pi*tt/30);                          % vertical ground speed [m/s] (large enough that the 3D and the 2D norm differ)
psi = (pi/2)*sin(2*pi*2*tt/45);
tilt = deg2rad(10 + 15*(0.5 + 0.5*sin(2*pi*tt/17)));   % 10 to 25 deg
dirn = 2*pi*tt/23;                                 % tilt direction (roll / pitch mix)
w = [3; -2];
cases = {'L', [0.30; 0.25], [0; 0], 92848; 'Q', [0; 0], [0.02; 0.016], 92847; 'M', [0.20; 0.18], [0.006; 0.005], 92846};
Vc = [7; -1];
RBt = zeros(3, 3, n);
for j = 1:n
    ph = tilt(j)*cos(dirn(j));
    th = tilt(j)*sin(dirn(j));
    Rx = [1 0 0; 0 cos(ph) -sin(ph); 0 sin(ph) cos(ph)];
    Ry = [cos(th) 0 sin(th); 0 1 0; -sin(th) 0 cos(th)];
    Rz = [cos(psi(j)) -sin(psi(j)) 0; sin(psi(j)) cos(psi(j)) 0; 0 0 1];
    RBt(:, :, j) = Rz*Ry*Rx;
end

%% U2a whole-series fit (the planted data of tests/test_e1g_dragfit_sm.m, seed 92850)
rs = rand_stream(92850);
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
law = struct('sig', 0.6, 'T', 4, 'q', 0.03);
RB = zeros(3, 3, n);
for j = 1:n
    RB(:, :, j) = [cos(psi(j)) -sin(psi(j)) 0; sin(psi(j)) cos(psi(j)) 0; 0 0 1];
end
cal2 = e1g_dragfit_sm(vg, psi, A, g, law, t(end), [5; 0], 0.1);
cal3 = e3_dragfit_sm([vg; zeros(1, n)], RB, A, g, law, t(end), [5; 0], 0.1);
d = caldiff(cal2, cal3);
fprintf('test_e3_dragfit U2a (sm): max field difference %.2e (form %s)\n', d, cal3.form);
assert(cal2.ok && cal3.ok && d <= 1e-10);

%% U2b batch fit (the planted data of tests/test_e1g_dragfit.m, seed 92849): free wind, quadratic law, too few fixes, filter wind
rs = rand_stream(92849);
n = 300;
tt = (0:n - 1)*0.2;
U = 2.8*[sin(2*pi*tt/45); sin(4*pi*tt/45)];
PSI = (pi/2)*sin(2*pi*2*tt/45);
w = [3; -2];
z = stream_randn(rs, 2, n);
c1 = [0.20; 0.18]; c2 = [0.006; 0.005];
RB = zeros(3, 3, n);
for j = 1:n
    RB(:, :, j) = [cos(PSI(j)) -sin(PSI(j)) 0; sin(PSI(j)) cos(PSI(j)) 0; 0 0 1];
end
U3 = [U; zeros(1, n)];
A = zeros(2, n);
Aq = zeros(2, n);
Ah = zeros(2, n);
for j = 1:n
    cp = cos(PSI(j)); sp = sin(PSI(j));
    v = [cp, sp; -sp, cp]*(U(:, j) - w);
    A(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.03*z(:, j);
    Aq(:, j) = -(0.02*norm(v)*v) + b + 0.03*z(:, j);
    v = U(:, j) - w;
    Ah(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.03*z(:, j);
end
RB0 = repmat(eye(3), [1 1 n]);
Wf = w + [0.5; -0.3] + 0.1*stream_randn(rs, 2, n);
dd = [caldiff(e1g_dragfit(U, PSI, A, gb), e3_dragfit(U3, RB, A, gb)), ...
      caldiff(e1g_dragfit(U, PSI, Aq, gb), e3_dragfit(U3, RB, Aq, gb)), ...
      caldiff(e1g_dragfit(U(:, 1:50), PSI(1:50), A(:, 1:50), gb), e3_dragfit(U3(:, 1:50), RB(:, :, 1:50), A(:, 1:50), gb)), ...
      caldiff(e1g_dragfit(U, zeros(1, n), Ah, gb, Wf), e3_dragfit(U3, RB0, Ah, gb, Wf))];
gM = gb;
gM.forms = 'LQM';
dd(end + 1) = caldiff(e1g_dragfit(U, PSI, A, gM), e3_dragfit(U3, RB, A, gM));
fprintf('test_e3_dragfit U2b (batch): max field differences %s\n', mat2str(dd, 3));
assert(all(dd <= 1e-10));

%% T synthetic tilted data, known laws (seeds 92848 / 92847 / 92846; TEST ONLY values)
U3 = [U; u3];
for ic = 1:3
    rs = rand_stream(cases{ic, 4});
    z = stream_randn(rs, 2, n);
    cl = cases{ic, 2};
    cq = cases{ic, 3};
    At = zeros(2, n);
    for j = 1:n
        vb = RBt(:, :, j).'*(U3(:, j) - [w; 0]);
        v = vb(1:2);
        At(:, j) = -(cl.*v + cq.*(norm(vb)*v)) + b + 0.03*z(:, j);   % |vb|: the 3D body airspeed, as E3X_DRAG
    end
    gt = gb;
    if cases{ic, 1} == 'M'
        gt.forms = 'LQM';
    end
    cal = e3_dragfit(U3, RBt, At, gt);
    dtrue = cl.*Vc + cq.*(norm(Vc)*Vc);
    switch cal.form
        case 'Q', dc = cal.c.*(norm(Vc)*Vc);
        case 'M', dc = cal.c(:, 1).*Vc + cal.c(:, 2).*(norm(Vc)*Vc);
        otherwise, dc = cal.c.*Vc;
    end
    fprintf('test_e3_dragfit T %s: form %s, drag at cruise / truth %s, c %s\n', cases{ic, 1}, cal.form, mat2str(dc./dtrue, 4), mat2str(cal.c(:).', 3));
    assert(cal.ok && cal.form == cases{ic, 1}, 'form %s for law %s', cal.form, cases{ic, 1});
    assert(all(abs(dc./dtrue - 1) < 0.05));
    if cases{ic, 1} == 'L'
        assert(all(abs(cal.c./cl - 1) < 0.05));
    elseif cases{ic, 1} == 'Q'
        assert(all(abs(cal.c./cq - 1) < 0.05));
    end
end

%% JC1 residual Jacobian of the whole-series fit vs central differences (seed 92845)
rs = rand_stream(92845);
nj = 40;
Uj = [2*stream_randn(rs, 2, nj) + [4; 0]; stream_randn(rs, 1, nj)];
RBj = RBt(:, :, 1:nj);
Aj = 0.3*stream_randn(rs, 2, nj);
blk = min(floor((0:nj - 1)*0.2/g.sm_blk) + 1, 4);
K = max(blk);
sw = 0.5;
sa = [0.1; 0.15];
emax = 0;
for form = 'LQM'
    nc = 2*(1 + (form == 'M'));
    th = [log(0.3*ones(nc, 1)) + 0.1*stream_randn(rs, nc, 1); 0.02; -0.03; 0.5*stream_randn(rs, 2*K, 1)];
    use = true(1, nj);
    use(7) = false;
    [r0, J] = e3_dragfit_res(th, Uj, RBj, Aj, blk, K, form, sw, use, sa, g.sm_eps);
    % RES: the residuals equal an independent evaluation of the law with the full R_hat' (u - [w; 0]) and the 3D norm
    wk = reshape(th(nc + 3:end), 2, K);
    cck = reshape(exp(th(1:nc)), 2, []);
    eexp = zeros(2, nj);
    for j = 1:nj
        if use(j)
            vb = RBj(:, :, j).'*(Uj(:, j) - [wk(:, blk(j)); 0]);
            vxy = vb(1:2);
            sn = norm(vb) + g.sm_eps;
            switch form
                case 'L', pr = -cck(:, 1).*vxy;
                case 'Q', pr = -cck(:, 1).*(sn*vxy);
                otherwise, pr = -(cck(:, 1).*vxy + cck(:, 2).*(sn*vxy));
            end
            eexp(:, j) = (Aj(:, j) - pr - th(nc + (1:2)))./sa;
        end
    end
    assert(max(abs(r0(1:2*nj) - eexp(:))) <= 1e-12, 'RES form %s', form);
    Jn = zeros(size(J));
    ep = 1e-6;
    for k = 1:numel(th)
        dth = zeros(size(th));
        dth(k) = ep;
        Jn(:, k) = (e3_dragfit_res(th + dth, Uj, RBj, Aj, blk, K, form, sw, use, sa, g.sm_eps) - ...
                    e3_dragfit_res(th - dth, Uj, RBj, Aj, blk, K, form, sw, use, sa, g.sm_eps))/(2*ep);
    end
    em = max(abs(J(:) - Jn(:)))/max(1, max(abs(J(:))));
    fprintf('test_e3_dragfit JC1 form %s: max relative Jacobian error %.2e\n', form, em);
    emax = max(emax, em);
end
assert(emax <= 1e-6);
disp('test_e3_dragfit: pass');
