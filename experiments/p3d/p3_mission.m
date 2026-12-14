function out = p3_mission(p, p3, mp, seed, opt)
%P3_MISSION Stage B3 3D flight (B3a / B3b criteria): SK8-X truth (P3_TRUTH_STEP, RK4 at mp.h),
%   mean + 3-axis Dryden wind (one gust step per controller step), P3_CONTROLLER at mp.dt fed
%   the state of opt.mode.
%   out = P3_MISSION(p, p3, mp, seed, opt)
%   opt.T      flight duration [s]
%   opt.wind   struct mean (3x1 NED, blowing toward), sigma_u [m/s] (0: no gust); or series
%              (2 x N N-E toward, at fs [Hz]) for the horizontal wind, with Dryden only for the
%              vertical gust (sigma_w = sigma_u x the MIL ratio)
%   opt.ref    function handle ref(t) -> struct p, v, a (3x1 NED), psi; default P3_MISSION_REF
%   opt.mode   'truth' (B3a: the controller sees the truth state and the mean wind), 'e0'
%              (B3b: sensors, E0-3D in the loop; GNSS denied from t_loss) or 'lg' (B3c: Lg-3D
%              in the loop from t_s = 60 s, E0-3D underneath; out.L_lg)
%   opt.h      truth step override [s]
%   opt.W      corridors [m] for L* (mode 'e0'); opt.horizon [s] after t_loss (default 300)
%   opt.c, opt.wind_nom: SK8_PX4_PARAMS and the flight's nominal wind (mean, sigma) for E0
%   out.log: 1 Hz t, p, p_ref, v, R, tilt, wind (+ p_e0, v_e0 in mode 'e0'); out.frac_sat,
%   out.frac_clamp; mode 'e0': out.t_loss, out.L_e0 (per W, true depth at the first 1 Hz
%   horizontal violation |p - p_e0| > W/2, censored at the horizon), out.e0_tloss (state and
%   covariance diagonal at t_loss); out.wall.
t0w = tic;
g = p.g;
pl = mp.pl;
h = mp.h;
if isfield(opt, 'h')
    h = opt.h;
end
dt = mp.dt;
ns = round(dt/h);
h = dt/ns;
if ~isfield(opt, 'ref') || isempty(opt.ref)
    opt.ref = @(t) p3_mission_ref(t, p, mp);
end
mode = 'truth';
if isfield(opt, 'mode')
    mode = opt.mode;
end
est = ~strcmp(mode, 'truth');
D = p3_draw_run(p, p3, seed, opt.T + 10);
% wind
wd = p3.wind;
rw = wd.sigma_w/wd.sigma_u;             % MIL ratio sigma_w / sigma_u at the altitude (P3_WIND_CASE)
wd.sigma_u = opt.wind.sigma_u;
wd.sigma_v = opt.wind.sigma_u;
wd.sigma_w = opt.wind.sigma_u*rw;
if isfield(opt.wind, 'sw_mult')
    wd.sigma_w = wd.sigma_w*opt.wind.sw_mult;   % stage B3d C2: vertical gust x sw_mult (truth only)
end
ser = [];
kT = 1;
if isfield(opt.wind, 'series') && ~isempty(opt.wind.series)
    % measured series: horizontal (2 rows, light class as the 2D runs) + vertical Dryden, or
    % 3D (3 rows, stage B3e: no Dryden); opt.wind.rate = Taylor read rate k (default 1)
    ser = opt.wind.series;
    fs = opt.wind.fs;
    wm = [mean(ser(1:2, :), 2); 0];
    if size(ser, 1) == 3
        ser(3, :) = ser(3, :) - mean(ser(3, :));
    end
    if isfield(opt.wind, 'rate')
        kT = opt.wind.rate;
    end
else
    wm = opt.wind.mean(:);
end
Rw = dryden3_frame(wm);
gust_on = opt.wind.sigma_u > 0 && ~(~isempty(ser) && size(ser, 1) == 3);
xg = zeros(5, 1);
Vd = NaN;
% initial state: hover trim in the mean wind at the reference start
r0 = opt.ref(0);
x = p3_trim(pl, g, wm, r0.psi);
x(1:3) = r0.p;
nk = round(opt.T/dt);
nl = ceil(opt.T/mp.log_dt - 1e-9);
L = struct('t', zeros(1, nl), 'p', zeros(3, nl), 'p_ref', zeros(3, nl), 'v', zeros(3, nl), ...
    'R', zeros(3, 3, nl), 'tilt', zeros(1, nl), 'wind', zeros(3, nl));
if est
    % sensors and estimator (B3b)
    rs2 = rand_stream(seed + 500000);   % NUMERIC: second stream of the run (estimator draws, heading noise)
    u_drag = 2*stream_rand(rs2, 3, 1) - 1;
    u_gust = 2*stream_rand(rs2, 2, 1) - 1;
    Nh = stream_randn(rs2, 1, nk);
    em = e3_model(p, opt.c, p3, u_drag, u_gust, opt.wind_nom.mean, opt.wind_nom.sigma);
    ie = D.ie;
    a_gm = exp(-dt/p3.imu.bg_gm_tau);
    s_gm = p3.imu.bg_gm_sigma*sqrt(1 - a_gm^2);
    bgm = D.bgm0;
    b_bar = D.b_baro/(p3.baro.rho*g);
    s_bar = p3.baro.noise_pa/(p3.baro.rho*g);
    a_b = exp(-1/(p3.gnss.rate*p3.gnss.tau));
    s_b = p3.gnss.sigma_h*[1; 1; p3.gnss.vert]*sqrt(1 - a_b^2);
    beta = D.beta0;
    gw = p3.gnss.white*[1; 1; p3.gnss.vert];
    ib = 0;
    igs = 0;
    t_loss = D.t_loss;
    k_loss = round(t_loss/dt);
    [~, f0] = p3_deriv(x, x(14:17), wm, pl, g);
    acc0 = f0 + ie.Sa*f0 + ie.ba0;
    xe = [];
    L.p_e0 = zeros(3, nl);
    L.v_e0 = zeros(3, nl);
    if ~isfield(opt, 'W')
        opt.W = [20 50];
    end
    if ~isfield(opt, 'horizon')
        opt.horizon = 300;
    end
    Le = NaN(1, numel(opt.W));
    s_e = NaN;
    out_e0 = struct();
    lg = strcmp(mode, 'lg');
    Ll = NaN(1, numel(opt.W));
    LG = struct('on', false);
    if lg
        % stage B3c: Lg-3D in the loop from t_s (B3c_criteria.md)
        base = a3_params(p, p3, mp, zeros(3, 1), p.wind.sigma_u, zeros(3), zeros(3));
        base.V_gust = max(p.wind.mean_speed, p3.wind.V_min);   % SOURCE: nominal gust statistics (as the 2D Lg)
        CL = struct('base', base, 'share', [0.80; 0.75; 0.75], 'V_ref', 10, 'rD1', 0.25, 'rD2', 0.55, ...
            'n_l', round(base.dt/dt), 'em', em, 'mp', mp);
        t_s = 60;                       % [s] SOURCE: A1d / B1g start of the linear filter
        L.p_lg = NaN(3, nl);
    end
end
nsat = 0;
om_e = zeros(3, 1);
ncl = 0;
kg = 0;
j = 0;
wg = zeros(3, 1);
f = zeros(3, 1);
for k = 0:nk - 1
    t = k*dt;
    R = quat2rot_hamilton(x(7:10));
    if est && k == 0
        % first sample: initialise E0 at the hover trim (truth at rest, as the 2D runs)
        zb0 = -x(3) + b_bar + s_bar*D.Nbaro(1);
        zg0 = x(1:3) + beta + gw.*D.Ngw(:, 1);
        hd0 = atan2(R(2, 1), R(1, 1)) + p3.mag.heading_noise*Nh(1);
        [xe, Pe] = e3_init(acc0, hd0, zb0, zg0, em);
    end
    if mod(k, round(mp.log_dt/dt)) == 0
        j = j + 1;
        rr = opt.ref(t);
        L.t(j) = t;
        L.p(:, j) = x(1:3);
        L.p_ref(:, j) = rr.p;
        L.v(:, j) = x(4:6);
        L.R(:, :, j) = R;
        L.tilt(j) = acos(min(R(3, 3), 1));
        L.wind(:, j) = wm + wg;
        if est
            L.p_e0(:, j) = xe(1:3);
            L.v_e0(:, j) = xe(4:6);
            if lg && LG.on
                L.p_lg(:, j) = LG.ref_p + LG.x(1:3);
            end
            if k >= k_loss
                if isnan(s_e)
                    s_e = x(1);
                    out_e0 = struct('x', xe, 'Pd', diag(Pe), 'xt', x);
                end
                dviol = norm(x(1:2) - xe(1:2));
                cens = t >= t_loss + opt.horizon - mp.log_dt;
                for iW = 1:numel(opt.W)
                    if isnan(Le(iW)) && (dviol > opt.W(iW)/2 || cens)
                        Le(iW) = x(1) - s_e;
                    end
                end
                if lg
                    pl_ = LG.ref_p + LG.x(1:3);
                    dl = norm(x(1:2) - pl_(1:2));
                    for iW = 1:numel(opt.W)
                        if isnan(Ll(iW)) && (dl > opt.W(iW)/2 || cens)
                            Ll(iW) = x(1) - s_e;
                        end
                    end
                end
                if all(~isnan(Le)) && (~lg || all(~isnan(Ll)))
                    break;
                end
            end
        end
    end
    rr = opt.ref(t);
    if est
        Re = quat2rot_hamilton(xe(7:10));
        st = struct('p', xe(1:3), 'v', xe(4:6), 'R', Re, 'om', om_e, ...
            'wind', [xe(17:18); 0] + xe(19:21), 'dm', struct('d0', zeros(3, 1), 'D1', zeros(3), ...
            'D2', em.D2*diag(xe(29:31))));
    else
        st = struct('p', x(1:3), 'v', x(4:6), 'R', R, 'om', x(11:13), 'wind', wm, 'dm', pl);
    end
    if k == 0 && est
        st.om = zeros(3, 1);
    end
    if est && lg && LG.on
        % the controller follows Lg-3D's position, velocity and wind (attitude, rates and drag
        % model from E0-3D, the same inner loop for both filters)
        st.p = rr.p + LG.x(1:3);
        st.v = LG.v0 + LG.x(4:6);
        st.wind = LG.w0 + LG.Mpre.W*LG.x(19:25);
    end
    [w_cmd, info] = p3_controller(st, rr, mp.c, pl, g);
    nsat = nsat + info.tilt_sat;
    ncl = ncl + info.clamp;
    if gust_on
        kg = kg + 1;
        V = max(norm(x(4:6) - wm), wd.V_min);
        if isnan(Vd) || abs(V - Vd) > p3.wind.V_rel_step*Vd
            Dd = dryden3_disc(V, dt, wd);
            Vd = V;
        end
        xg = Dd.Phi*xg + Dd.L*D.Ngust(:, kg);
        wg = Rw*(Dd.C*xg);
    end
    if ~isempty(ser)
        i_s = min(floor((t + dt)*fs*kT) + 1, size(ser, 2));
        wg(1:2) = ser(1:2, i_s) - wm(1:2);  % horizontal: the measured series
        if size(ser, 1) == 3
            wg(3) = ser(3, i_s);            % B3e: measured vertical gust (else Dryden)
        end
    end
    for i = 1:ns
        if i < ns || ~est
            x = p3_truth_step(x, w_cmd, wm + wg, pl, g, h);
        else
            [x, f] = p3_truth_step(x, w_cmd, wm + wg, pl, g, h);
        end
    end
    if est
        t1 = t + dt;
        kk = k + 1;
        dT = p.imu.temp.dT*min(max((t1 - t_loss)/p.outage.duration, 0), 1);
        om = x(11:13);
        gyro = om + ie.Sg*om + ie.bg0 + ie.cg*dT + bgm + p.imu.gyro.noise_density*sqrt(p.imu.rate)*D.Ngyro(:, kk);
        bgm = a_gm*bgm + s_gm*D.Ngm(:, kk);
        acc = f + ie.Sa*f + ie.ba0 + ie.ca*dT + p.imu.acc.noise_density*sqrt(p.imu.rate)*D.Nacc(:, kk);
        Rt = quat2rot_hamilton(x(7:10));
        hd = atan2(Rt(2, 1), Rt(1, 1)) + p3.mag.heading_noise*Nh(kk);
        zb = [];
        if mod(kk, em.baro_every) == 0
            ib = ib + 1;
            zb = -x(3) + b_bar + s_bar*D.Nbaro(ib);
        end
        zg = [];
        if mod(kk, em.gnss_every) == 0
            igs = igs + 1;
            beta = a_b*beta + s_b.*D.Nbeta(:, igs);
            if kk < k_loss
                zg = x(1:3) + beta + gw.*D.Ngw(:, igs);
            end
        end
        [xe, Pe] = e3_ekf_step(xe, Pe, gyro, acc, hd, zb, zg, em);
        [~, ~, om_e] = e3_dyn(xe, gyro, acc, em);
        if lg && t1 >= t_s
            rr1 = opt.ref(t1);
            if ~LG.on
                LG = p3_lin3(LG, 'init', kk, t1, xe, rr1, [], CL);
            else
                sens = struct('gyro', gyro, 'acc', acc, 'head', hd, 'zb', zb, 'zg', zg, 'post', kk > k_loss);
                LG = p3_lin3(LG, 'step', kk, t1, xe, rr1, sens, CL);
            end
        end
    end
end
out = struct('seed', seed, 'log', L, 'frac_sat', nsat/max(k, 1), 'frac_clamp', ncl/max(k, 1), 't_loss', D.t_loss, ...
    'wall', toc(t0w));
if est
    out.L_e0 = Le;
    if lg
        out.L_lg = Ll;
    end
    out.e0_tloss = out_e0;
    out.u_drag = u_drag;
    out.airspeed = norm([mp.v; 0; 0] - wm);
end
end
