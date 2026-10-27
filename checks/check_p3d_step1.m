function ok = check_p3d_step1()
%CHECK_P3D_STEP1 Phase 3D Step 1: hover trim, Dryden PSD, sensor statistics.
%   ok = CHECK_P3D_STEP1() prints PASS / FAIL per check (thresholds fixed in
%   analysis/decision_criterion_p3d_step1.md, amendment 3; values in P3_PARAMS) and saves
%   results/p3d_step1.mat. Errors (non-zero exit of matlab -batch) if any check fails.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p3d'));
p = params_default();
p3 = p3_params(p);
c = p3.check;
res = struct();

% --- C1 hover trim ---------------------------------------------------------------------
c1 = true;
for i = 1:numel(p3.plat)
    pl = p3.plat(i);
    [x, w, u] = p3_trim(pl, p.g);
    xd = p3_deriv(x, w, zeros(3, 1), pl, p.g);
    r0 = norm(xd(4:6)) + norm(xd(11:13));
    x1 = x;
    for k = 1:round(c.hold_T/p.sim.dt_truth)
        x1 = p3_truth_step(x1, w, zeros(3, 1), pl, p.g, p.sim.dt_truth);
    end
    dp = norm(x1(1:3) - x(1:3));
    datt = 2*acos(min(1, abs(x1(7:10).'*x(7:10))));
    [xw, ww, uw] = p3_trim(pl, p.g, p3.wind.mean, 0);
    xdw = p3_deriv(xw, ww, p3.wind.mean, pl, p.g);
    rw = norm(xdw(4:6)) + norm(xdw(11:13));
    pass = r0 < c.trim_tol && all(w > 0) && all(w < c.w_frac_max*pl.w_max) && dp < c.hold_dp && ...
        datt < c.hold_datt && rw < c.trim_wind_tol && all(ww > 0) && all(ww < c.w_frac_max*pl.w_max);
    thr = '';
    if ~isempty(pl.tab)
        % table platform: still-air and wind trim throttles inside the bench table
        pass = pass && all([u; uw] >= pl.tab.u(1)) && all([u; uw] <= pl.tab.u(end));
        thr = sprintf(', throttle %s / wind %s (table %.0f-%.0f%%)', mat2str(100*u.', 4), mat2str(100*uw.', 4), 100*pl.tab.u(1), 100*pl.tab.u(end));
    end
    fprintf('C1 %-5s trim residual %.2e, rotor speeds %s rad/s (max %.0f); 10 s hold |dp| %.2e m, d att %.2e rad; wind trim residual %.2e, tilt %.2f deg%s: %s\n', ...
        pl.name, r0, mat2str(w.', 5), pl.w_max, dp, datt, rw, 2*acos(min(1, abs(xw(7))))*180/pi, thr, pf(pass));
    res.c1(i) = struct('name', pl.name, 'resid', r0, 'w', w, 'u', u, 'dp', dp, 'datt', datt, 'resid_wind', rw, 'w_wind', ww, 'u_wind', uw, 'pass', pass);
    c1 = c1 && pass;
end

% --- C2 Dryden PSD ---------------------------------------------------------------------
c2 = true;
wd = p3.wind;
names = {'u', 'v', 'w'};
sig = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
Ls = [wd.L_u, wd.L_v, wd.L_w];
for iv = 1:numel(c.psd_V)
    V = c.psd_V(iv);
    for a = 1:3
        fc = V/(2*pi*Ls(a));
        fhi = min(10*fc, c.psd_f_hi);
        dt = 1/(c.psd_fs_mult*fhi);
        nseg = round(c.psd_seg_fc/fc/dt);
        n = round(c.psd_nseg*nseg);
        y = p3_dryden_samples(wd, V, a, dt, n, c.psd_runs, c.psd_seed + 10*a + iv);
        [f, S] = p3_welch(y, 1/dt, nseg);
        St = dryden3_psd(f, V, sig(a), Ls(a), names{a});
        edges = logspace(log10(0.1*fc), log10(fhi), c.psd_bands + 1);
        ratio = zeros(1, c.psd_bands);
        for b = 1:c.psd_bands
            in = f >= edges(b) & f < edges(b + 1);
            ratio(b) = mean(S(in)./St(in));
        end
        vr = mean(y(:).^2)/sig(a)^2;
        pass = all(abs(ratio - 1) <= c.psd_tol) && abs(vr - 1) <= c.psd_tol;
        fprintf('C2 V = %.0f m/s, %s: band PSD ratios %s, variance ratio %.3f: %s\n', V, names{a}, mat2str(ratio, 3), vr, pf(pass));
        res.c2(iv, a) = struct('V', V, 'axis', names{a}, 'ratio', ratio, 'var_ratio', vr, 'pass', pass);
        c2 = c2 && pass;
    end
end

% --- C3 sensor statistics --------------------------------------------------------------
pl = p3.plat(1);
ns = numel(c.sens_seeds);
r = sqrt(p.imu.rate);
model = struct('gyro', p.imu.gyro.noise_density*r, 'acc', p.imu.acc.noise_density*r, ...
    'baro', p3.baro.noise_pa/(p3.baro.rho*p.g));
dstd = struct('gyro', [], 'acc', [], 'baro', []);
mag_ok = true;
bounds_ok = true;
bg1 = [];
bgn = [];
gm_h = [];
gw_h = [];
no_fix_after = true;
for i = 1:ns
    o = p3_sensor_static(p, p3, pl, c.sens_seeds(i), c.sens_T);
    for nm = {'gyro', 'acc', 'baro'}
        x = o.(nm{1});
        dstd.(nm{1}) = [dstd.(nm{1}), diff(x, 1, 2)/sqrt(2)];
    end
    D = o.D;
    ie = D.ie;
    bounds_ok = bounds_ok && all(abs(ie.ba0) <= p.imu.acc.bias_bound) && all(abs(ie.bg0) <= p.imu.gyro.bias_bound) && ...
        all(abs(diag(ie.Sa)) <= p.imu.acc.scale_bound) && all(abs(diag(ie.Sg)) <= p.imu.gyro.scale_bound) && ...
        all(abs(ie.Sa(~eye(3))) <= p.imu.acc.cross_axis_bound) && all(abs(ie.Sg(~eye(3))) <= p.imu.gyro.cross_axis_bound) && ...
        all(abs(D.S_si(:)) <= p3.mag.soft) && isequal(D.S_si, D.S_si.') && all(abs(D.b_hi) <= p3.mag.hard_true) && ...
        abs(norm(D.k_mc) - p3.mag.mc_frac(p3.mag.mc_case)*p3.mag.B) < 1e-9 && abs(D.b_baro) <= p3.baro.bias_pa;
    % magnetometer: IST8310 quantization, and linear motor interference
    q = o.mag/p3.mag.lsb;
    [~, ma] = p3_mag(eye(3), 0.2, D, p3);
    [~, mb] = p3_mag(eye(3), 0.8, D, p3);
    krec = (mb - ma)/0.6;
    mag_ok = mag_ok && all(abs(q(:) - round(q(:))) < 1e-9) && all(abs(o.mag(:) - o.mag0(:)) <= p3.mag.lsb/2 + 1e-12) && ...
        norm(krec - D.k_mc) < c.mc_tol*norm(D.k_mc);
    b1 = o.bgm(:, p.imu.rate:p.imu.rate:end);
    bg1 = [bg1, b1]; %#ok<AGROW>
    bgn = [bgn; b1(:, 1:end - 1).*b1(:, 2:end)]; %#ok<AGROW>
    fix = ~isnan(o.gnss(1, :));
    no_fix_after = no_fix_after && ~any(fix & o.tg >= D.t_loss) && all(fix(o.tg < D.t_loss));
    e = o.gnss(1:2, fix);
    nf = floor(size(e, 2)/p3.gnss.rate)*p3.gnss.rate;
    if nf > 0
        gm_h = [gm_h, squeeze(mean(reshape(e(:, 1:nf), 2, p3.gnss.rate, []), 2))]; %#ok<AGROW>
        gw_h = [gw_h, diff(e(:, 1:nf), 1, 2)/sqrt(2)]; %#ok<AGROW>
    end
end
c3 = bounds_ok && no_fix_after && mag_ok;
fprintf('C3 drawn errors within their priors / bounds in every seed: %s; no GNSS fix at or after t_loss: %s\n', pf(bounds_ok), pf(no_fix_after));
fprintf('C3 magnetometer: samples on the 0.3 uT grid, within half an LSB of the model, interference linear (k_mc recovered to %g): %s\n', c.mc_tol, pf(mag_ok));
for nm = {'gyro', 'acc', 'baro'}
    sr = std(dstd.(nm{1})(:))/model.(nm{1});
    pass = abs(sr - 1) <= c.white_tol;
    fprintf('C3 %-4s white noise std / model %.3f: %s\n', nm{1}, sr, pf(pass));
    res.c3.white.(nm{1}) = sr;
    c3 = c3 && pass;
end
gstd = std(bg1(:))/p3.imu.bg_gm_sigma;
a1 = sum(bgn(:))/sum(sum(bg1(:, 1:end - 1).^2));
tau = -1/log(a1);
pass = abs(gstd - 1) <= c.gm_std_tol && abs(tau/p3.imu.bg_gm_tau - 1) <= c.gm_tau_tol;
fprintf('C3 gyro Gauss-Markov bias: std / sigma %.3f, tau %.1f s (model %.0f s): %s\n', gstd, tau, p3.imu.bg_gm_tau, pf(pass));
c3 = c3 && pass;
gs = std(gm_h(:))/p3.gnss.sigma_h;
gw = std(gw_h(:))/p3.gnss.white;
pass = abs(gs - 1) <= c.gm_std_tol && abs(gw - 1) <= c.gnss_white_tol;
fprintf('C3 GNSS horizontal: 1 s mean std / sigma_GM %.3f, white std / sigma %.3f: %s\n', gs, gw, pf(pass));
c3 = c3 && pass;
tl = zeros(1, numel(c.loss_seeds));
for i = 1:numel(c.loss_seeds)
    D = p3_draw_run(p, p3, c.loss_seeds(i), 0);
    tl(i) = D.t_loss;
end
u = sort((tl - p3.loss.range(1))/diff(p3.loss.range));
nl = numel(u);
ks = max(max((1:nl)/nl - u), max(u - (0:nl - 1)/nl));
pass = ks < c.ks_crit/sqrt(nl) && all(tl >= p3.loss.range(1) & tl <= p3.loss.range(2));
fprintf('C3 t_loss over %d seeds: KS distance %.3f (critical %.3f), range [%.1f, %.1f] s: %s\n', nl, ks, c.ks_crit/sqrt(nl), min(tl), max(tl), pf(pass));
c3 = c3 && pass;
res.c3.gm = struct('std_ratio', gstd, 'tau', tau);
res.c3.gnss = struct('gm_ratio', gs, 'white_ratio', gw);
res.c3.ks = ks;
res.c3.t_loss = tl;

ok = c1 && c2 && c3;
fprintf('Phase 3D Step 1: C1 %s, C2 %s, C3 %s -> %s\n', pf(c1), pf(c2), pf(c3), pf(ok));
res.pass = [c1 c2 c3];
save(fullfile(root, 'results', 'p3d_step1.mat'), 'res', '-v7');
if ~ok
    error('check_p3d_step1:fail', 'Phase 3D Step 1 FAIL.');
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
