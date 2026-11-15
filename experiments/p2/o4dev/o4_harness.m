function R = o4_harness(variant, N, vib)
% Offline calibration harness (O4 diagnosis; development). variant: 'base' | 'constw' | 'lq' | 'fast' | 'nonoise'
root = pwd; addpath(fullfile(root, 'checks')); add_project_paths(); addpath(fullfile(root, 'experiments', 'p2'));
p = params_default(); q = p.proto2d;
m = p.uav.m; Mt = [0.36; 0.28]/m; Vref = 10;
g = struct('n_min_cal', 100, 'chunk', 25, 'wmax', 15, 'wstep', 1, 'wtol', 1e-3, 'maxfev', 400, 'sig_floor_rel', 0.02);
if strcmp(variant, 'lq'); g.forms = 'LQM'; end
od = fullfile(root, 'results', 'env');
L = [dir(fullfile(od, 'ti2v_light_v5_vp015_Y0_clstd_*.mat')); dir(fullfile(od, 'ti2v_moderate_v5_vp015_Y0_clstd_*.mat'))];
Ws = cell(numel(L), 1);
for i = 1:numel(L)
    Z = load(fullfile(od, L(i).name)); e = Z.r.mis.S0(1).env; t = e.tr(1, :);
    k = t >= 65 & t < Z.r.t_loss; Ws{i} = e.tr(18:19, k);   % truth wind (NED) at 50 Hz
end
Ws = Ws(cellfun(@(x) size(x, 2) > 3100 && all(isfinite(x(:))), Ws));
for i = []
end
tf = 5:0.2:64.8; vc = 5; if strcmp(variant, 'nocruise'); vc = 0; end                     % fixes of the calibration window (tc0 = 5 to t0 = 65)
amp = q.traj.amp; if strcmp(variant, 'fast'); q.traj.amp = 2.5*amp; end
U0 = zeros(2, numel(tf)); PS = zeros(1, numel(tf));
px4 = strncmp(variant, 'px4', 3);
vcal = 8;                           % PX4 manual: between rest and maximum speed (here the largest DR cruise speed)
dirs = [1 0; -1 0; 0 1; 0 -1].';
for j = 1:numel(tf)
    if px4                          % PX4 procedure: forwards / backwards / left / right legs, heading held
        tl = tf(j) - 5; leg = min(floor(tl/15), 3); tt = tl - 15*leg;
        if tt < 5, sp = mj(tt/5); elseif tt < 10, sp = 1; else, sp = 1 - mj((tt - 10)/5); end
        U0(:, j) = vcal*sp*dirs(:, leg + 1); PS(j) = 0;
        continue;
    end
    r = p2d_reference(tf(j), q, 'Y0', Inf, 0, 0); U0(:, j) = r(3:4); PS(j) = r(7);
    if tf(j) >= 50                  % wpr: minimum-jerk speed-up 50-55 s to the cruise speed, then cruise (heading 0)
        tau = min((tf(j) - 50)/5, 1); U0(:, j) = [vc*(10*tau^3 - 15*tau^4 + 6*tau^5); 0]; PS(j) = 0;
    end
end
E = NaN(N, 1); C = NaN(N, 1); F = blanks(N);
for s = 1:N
    rs = rand_stream(s);
    u = stream_rand(rs, 4, 1);
    sh = 0.68 + 0.30*u(1:2);
    D1 = sh.*Mt*Vref; D2 = (1 - sh).*Mt;
    W = Ws{1 + floor(u(3)*numel(Ws))};
    i0 = 1 + floor(u(4)*(size(W, 2) - 3001));
    Wf = W(:, i0 + (0:numel(tf) - 1)*10);            % 50 Hz -> the 5 Hz fixes
    wbar = mean(W(:, i0:i0 + 3000), 2);
    if strcmp(variant, 'constw') || strcmp(variant, 'femc'); Wf = repmat(wbar, 1, numel(tf)); end
    b = 0.05*stream_randn(rs, 2, 1);
    A = zeros(2, numel(tf));
    for j = 1:numel(tf)
        cp = cos(PS(j)); sp = sin(PS(j));
        v = [cp, sp; -sp, cp]*(U0(:, j) - Wf(:, j));
        A(:, j) = -(D1.*v + D2.*(norm(v)*v)) + b;
    end
    if ~strcmp(variant, 'nonoise')
        A = A + vib/sqrt(40)*stream_randn(rs, 2, numel(tf));
    end
    Ug = U0 + 0.05*stream_randn(rs, 2, numel(tf));
    if strcmp(variant, 'px4femM'); g.fem_forms = 'LQM'; end
    if any(strcmp(variant, {'fem', 'femc', 'px4fem', 'px4femM'}))
        cal = fem_fit(Ug, PS, A, vib^2/40 + 1e-4, g);
    else
        cal = e1g_dragfit(Ug, PS, A, g);
    end
    if ~cal.ok; continue; end
    Vt = [5; 0] - wbar;                % cruise 5 m/s north, heading 0: body = NED
    dt_ = D1.*Vt + D2.*(norm(Vt)*Vt);
    switch cal.form
        case 'Q', dc = cal.c.*(norm(Vt)*Vt);
        case 'L', dc = cal.c.*Vt;
        case 'M', dc = cal.c(:, 1).*Vt + cal.c(:, 2).*(norm(Vt)*Vt);
    end
    uu = Vt/norm(Vt);
    E(s) = (dc.'*uu)/(dt_.'*uu) - 1;
    F(s) = cal.form;
    if N <= 5; fprintf('  D1 %s D2 %s | form %s c %s q %.3g b %s w %s wbar %s Vt %s e %.3f\n', mat2str(D1',3), mat2str(D2',3), cal.form, mat2str(cal.c',3), getfield_q(cal), mat2str(cal.b',2), mat2str(cal.w',2), mat2str(wbar',2), mat2str(Vt',2), E(s)); end
    if size(cal.c, 2) == 1
        se = sqrt(sum((uu.^2.*abs(dc)).^2.*cal.sig_rel.^2))/abs(dt_.'*uu);
        C(s) = abs(E(s)) <= 2*se;
    end
end
e = E(isfinite(E));
fprintf('%-8s vib %.2f: n %d; |e| median %.3f p90 %.3f max %.3f; median %+.3f; form L %d Q %d M %d; 2s coverage %.2f\n', ...
    variant, vib, numel(e), median(abs(e)), qt(abs(e), 0.9), max(abs(e)), median(e), sum(F == 'L'), sum(F == 'Q'), sum(F == 'M'), mean(C(isfinite(C))));
R = struct('E', E, 'F', F);
end
function y = qt(x, p)
x = sort(x(:)); r = 1 + p*(numel(x) - 1); y = x(floor(r)) + (r - floor(r))*(x(min(floor(r) + 1, end)) - x(floor(r)));
end
function q = getfield_q(cal)
q = NaN; if isfield(cal, 'q'); q = cal.q; end
end
function y = mj(t)
t = min(max(t, 0), 1); y = 10*t^3 - 15*t^4 + 6*t^5;
end
