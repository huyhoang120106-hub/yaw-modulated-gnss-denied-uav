function diag_l31d_replay(file, tmax, outcsv, varlist)
% L31d diagnosis (analysis/staged/env/L31d_diag.md) parts 2-3: OPEN-LOOP replay of the flyer's own recorded sensor stream of the final outage (the sensor stream and the
% flyer state at the entry were recorded by the p3n_flyer_step shadow of the MATLAB flight) through the E2 step with ONE switch changed at a time, and the TRUE error of each
% variant at 1 Hz (truth read only from the 1 Hz record, after the flight; CLAUDE.md rule 5). The estimator step is analysis/diag_l31/shadow_d/e3x_step_v2.m (a copy of the repo step,
% every difference behind em.dd; variant 'base' must reproduce the recorded estimate). The flight itself is not changed (the closed loop would have flown another path).
% Row: file, variant, t after the entry [s], position error N, E (estimate - truth, m), velocity error N, E (m/s), straight-line distance flown from the entry [m] (truth path), own r95 [m].
% Variants (NUMERIC: switches / scale factors on the flyer's own settings; none is tuned on the result):
%   base; nomeas (drag measurement rows dropped); ins (IMU-only horizontal channel, strapdown); ins_g (ins + PX4-style gravity measurement, the E0P settings of P3N_PARAMS n3.e3p);
%   rk2 .. rk100 (the accelerometer variance R_acc times 2 .. 100);
%   ins_c (ins with a constant nav-frame acceleration correction fitted on the 20 s before the entry: ORACLE-LIKE ceiling, the fit uses the truth acceleration of the record, which a GNSS velocity
%   differencing would give to ~0.01 m/s^2), insm_c10 (ins_c with the drag measurement kept, R_acc x 10); ins_cg (ins_c plus the PX4-style gravity measurement of ins_g); ins_e / ins_eg (the same correction from the flyer's own quantities only: mean strapdown acceleration minus the change of its own GNSS-aided velocity estimate over the 20 s, no truth acceleration; the accelerometer reading is rebuilt from the record as f + S_a f + b_t, noise averaged out); owt (ORACLE: the true wind of the 1 Hz record written into the wind states every step).
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'analysis', 'diag_l31', 'shadow'), '-begin');
addpath(fullfile(root, 'analysis', 'diag_l31', 'shadow_d'), '-begin');   % the e3x_step_v2 copy with em.dd must come first
Z = load(file);
r = Z.r; o = Z.rec{end}; lg = Z.lg; m = lg.meta;
F0 = o.F0; sn = o.sens;
dt = m.dt; ix = F0.em.ix; te = r.events.t_entry;
ks = cellfun(@(s) s.k, lg.s);
kmap = zeros(1, max(ks) + 1);
kmap(ks) = 1:numel(ks);
pt = cell2mat(cellfun(@(s) s.x(1:3), lg.s, 'UniformOutput', false));
vt = cell2mat(cellfun(@(s) s.x(4:6), lg.s, 'UniformOutput', false));
t_s = ks*dt;
k0 = find(t_s <= te, 1, 'last');
[~, nm] = fileparts(file);
p0 = params_default(); c = sk8_px4_params(p0); pw = wpn_sk8px4(p0, wpr_params(p0), c, 'WORST'); p3 = p3_sk8px4(p3_params(pw), c); n3 = p3n_params(pw, p3);
g3 = n3.e3p;                                   % SOURCE: the PX4 gravity-fusion settings of the repo (grav_noise, grav_lo, grav_hi)
vars = {'base', 'nomeas', 'ins', 'ins_g', 'rk2', 'rk4', 'rk8', 'rk16', 'rk32', 'rk100'};
if nargin > 3, vars = varlist; end
fid = fopen(outcsv, 'a');
for iv = 1:numel(vars)
    F = F0;
    dd = struct();
    v = vars{iv};
    switch v
        case 'base'
        case 'nomeas', dd.nomeas = true;
        case 'ins', dd.ins = true;
        case 'ins_g', dd.ins = true; dd.grav = true; dd.R_grav = max(g3.grav_noise, n3.e3p.r_floor)^2; dd.lo = g3.grav_lo; dd.hi = g3.grav_hi;
        case {'ins_e', 'ins_eg'}
            dd.ins = true;
            dd.dacc = lfit2(lg, m, te, 20);
            if strcmp(v, 'ins_eg'), dd.grav = true; dd.R_grav = max(g3.grav_noise, n3.e3p.r_floor)^2; dd.lo = g3.grav_lo; dd.hi = g3.grav_hi; end
        case 'ins_cg'
            dd.ins = true; dd.grav = true; dd.R_grav = max(g3.grav_noise, n3.e3p.r_floor)^2; dd.lo = g3.grav_lo; dd.hi = g3.grav_hi;
            dd.dacc = lfit(lg, m, te, 20);
        case {'ins_c', 'insm_c10'}
            dd.ins = true;
            dd.dacc = lfit(lg, m, te, 20);
            if strcmp(v, 'insm_c10'), dd.keepmeas = true; dd.rk = 10; end
        case 'owt'
        otherwise
            if strncmp(v, 'rk', 2)
                dd.rk = str2double(v(3:end));      % NUMERIC: variant name carries the factor
            else
                error('diag_l31d_replay:var', 'unknown variant %s', v);
            end
    end
    F.em.dd = dd;
    for i = 1:numel(sn)
        k = sn{i}.k;
        if k*dt - te > tmax, break; end
        if strcmp(v, 'owt')
            jw = find(ks <= k, 1, 'last');
            wq = lg.s{jw}.wtot(:);            % ORACLE: truth wind (1 Hz record, zero-order hold) written into the wind states
            F.x(ix.wbar + 1) = wq(1:2); F.x(ix.wg + 1) = zeros(3, 1); F.x(ix.nwz) = wq(3);
            ii = [ix.wbar, ix.wg, ix.wz];
            F.P(ii, :) = 0; F.P(:, ii) = 0; F.P(sub2ind(size(F.P), ii, ii)) = 1e-4;   % NUMERIC: wind known to 0.01 m/s
        end
        F = p3n_flyer_step_orig(F, sn{i}, []);
        if k <= numel(kmap) - 1 && kmap(k) > 0 && k*dt >= te - 1
            j = kmap(k);
            ph = F.x(ix.np);
            er = ph(1:2) - pt(1:2, j);
            ev = F.x(ix.nv); ev = ev(1:2) - vt(1:2, j);
            dist = norm(pt(1:2, j) - pt(1:2, k0));
            lam = max(eig(F.P(ix.p(1:2), ix.p(1:2))));
            fprintf(fid, '%s,%s,%.2f,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g\n', nm, v, k*dt - te, er(1), er(2), ev(1), ev(2), dist, sqrt(5.991*lam));
        end
    end
end
fclose(fid);
end

function da = lfit(lg, m, te, w)
% mean over the w seconds before the entry of the strapdown-equivalent horizontal acceleration error (est - true, NED) of the flyer's own attitude and accelerometer-bias states:
% (R_hat - R_true) f_true + R_hat (S_a f_true + b_t - b_hat); truth only builds the hypothetical (CLAUDE.md rule 5), after the flight.
ie = m.ie; ix = m.ix; dt = m.dt;
acc = [];
for i = 1:numel(lg.s)
    si = lg.s{i};
    t = si.k*dt;
    if t > te - w && t <= te
        x = si.x; Fx = si.Fx(:);
        Rt = quat2rot_hamilton(x(7:10)); Rh = quat2rot_hamilton(Fx(ix.nq));
        dTc = m.dT*min(max((t - m.t_loss)/m.out_dur, 0), 1);
        ft = si.f(:);
        e = (Rh - Rt)*ft + Rh*(ie.Sa*ft + ie.ba0 + ie.ca*dTc - Fx(ix.ba + 1));
        acc = [acc, e(1:2)]; %#ok<AGROW>
    end
end
da = mean(acc, 2);
end

function da = lfit2(lg, m, te, w)
% estimator-side version of LFIT: dacc = mean over the w s before the entry of the strapdown horizontal acceleration [R_hat (acc - b_hat)](1:2) minus the change of the flyer's own
% velocity estimate over the same window / w (the filter is GNSS-aided there, so that change is its best acceleration estimate). The accelerometer reading is rebuilt as f + S_a f + b_t
% (the record has no noise on it; the real reading's white noise averages out over the 20 s); the truth enters only through that reading, which a real flyer has as a sensor value.
ie = m.ie; ix = m.ix; dt = m.dt;
acc = []; t0 = []; t1 = []; v0 = []; v1 = [];
for i = 1:numel(lg.s)
    si = lg.s{i};
    t = si.k*dt;
    if t > te - w && t <= te
        Fx = si.Fx(:);
        Rh = quat2rot_hamilton(Fx(ix.nq));
        dTc = m.dT*min(max((t - m.t_loss)/m.out_dur, 0), 1);
        ft = si.f(:);
        am = ft + ie.Sa*ft + ie.ba0 + ie.ca*dTc;
        e = Rh*(am - Fx(ix.ba + 1));
        acc = [acc, e(1:2)]; %#ok<AGROW>
        if isempty(t0), t0 = t; v0 = Fx(ix.nv); end
        t1 = t; v1 = Fx(ix.nv);
    end
end
da = mean(acc, 2) - (v1(1:2) - v0(1:2))/(t1 - t0);
end
