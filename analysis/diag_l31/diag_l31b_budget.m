function diag_l31b_budget(file, outcsv, te_override)
% L31b diagnosis (analysis/staged/env/L31b_diag.md) part (c): the error budget of one flight, AFTER the flight, from the 1 Hz record of the p3n_log shadow
% (truth + flyer state, read only here). One CSV row per sample after the final entry (t_after_entry >= -40 s).
% Horizontal velocity-error rate decomposed EXACTLY (sums to the total, verified by col 'a_err_n/e' = sum of terms):
%   a_hat = R_hat*[fd_hat(1:2)/m; fz_hat], a_true = R_t*f_t   (the flyer's horizontal specific force is its drag MODEL, the vertical one the accelerometer; E3X_DYN)
%   a_hat - a_true = (R_hat - R_t) f_t                                    -> att   (attitude error times the true specific force, mostly thrust)
%                  + R_hat*[(fd_hat - fd_t)(1:2)/m; 0; 0] split in sequence -> law (drag law at truth state, kd = 1), kd (kd estimate), wind (wind estimate), vel (velocity estimate), attd (attitude inside the drag)
%                  + R_hat*[0; 0; dfz]                                     -> ba    (accelerometer z bias, systematic scale part; noise excluded)
% NUMERIC: all in NED, m/s^2; angles in rad inside, deg in the CSV.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
Z = load(file);
r = Z.r; lg = Z.lg; m = lg.meta; s = lg.s; ix = m.ix;
n = numel(s); dt = m.dt;
te = r.events.t_entry;
if nargin > 2, te = te_override; end      % TEST of this script on a shortened flight only
dme = r.env.dm_entry;
if isempty(dme), dme = struct('d0', m.em_dm.d0, 'D1', m.em_dm.D1, 'D2', m.em_dm.D2, 'm', m.em_m); end      % no entry (shortened test flight): the drag model at the loss
pl = m.pl; ie = m.ie;
I3 = eye(3);
jf = 1e-3;      % NUMERIC: floor of |v_b| below which E3X_DRAG drops the D2 term of its Jacobian (only the Jacobian Ab uses it, never the drag force fd)
T = zeros(n, 1); K = zeros(n, 1);
E = NaN(n, 53);
for i = 1:n
    si = s{i};
    t = si.k*dt; T(i) = t - te;
    x = si.x; Fx = si.Fx(:);
    Rt = quat2rot_hamilton(x(7:10)); Rh = quat2rot_hamilton(Fx(ix.nq));
    pt = x(1:3); vt = x(4:6); ph = Fx(ix.np); vh = Fx(ix.nv);
    Dr = Rt*Rh.' - I3;
    th = -[Dr(3, 2) - Dr(2, 3); Dr(1, 3) - Dr(3, 1); Dr(2, 1) - Dr(1, 2)]/2;   % est - truth: R_t = (I - [th]x) R_hat, th the attitude error of the estimate (NED)
    dTc = m.dT*min(max((t - m.t_loss)/m.out_dur, 0), 1);
    ba_t = ie.ba0 + ie.ca*dTc; ba_h = Fx(ix.ba + 1);
    wh = [Fx(ix.wbar + 1); Fx(ix.nwz)] + Fx(ix.wg + 1);          % est total wind, NED
    kdh = Fx(ix.kd + 1);
    em1 = struct('d0', dme.d0, 'D1', dme.D1, 'D2', dme.D2); sx0 = [1 0 0; 0 1 0; 0 0 0]; em1m = dme.m;
    ft = si.f(:); wt = si.wtot(:);
    pls = struct('d0', pl.d0, 'D1', pl.D1, 'D2', pl.D2);
    fd0 = e3x_drag(vt, Rt, wt, pls, ones(3, 1), jf);            % truth drag at the truth state
    fd1 = e3x_drag(vt, Rt, wt, em1, ones(3, 1), jf);            % est law, truth state, kd = 1
    fd2 = e3x_drag(vt, Rt, wt, em1, kdh, jf);                   % + kd estimate
    fd3 = e3x_drag(vt, Rt, wh, em1, kdh, jf);                   % + wind estimate
    fd4 = e3x_drag(vh, Rt, wh, em1, kdh, jf);                   % + velocity estimate
    [fd5, Ab5] = e3x_drag(vh, Rh, wh, em1, kdh, jf);            % + attitude estimate (= the flyer's drag); Ab5 its Jacobian
    Gm = Rh*sx0*Ab5*Rh.'/em1m;                                    % d a_horizontal / d v of the flyer's own model (damping), 2 x 2 block used
    mm = dme.m; sx = [1 0 0; 0 1 0; 0 0 0];
    a_att = (Rh - Rt)*ft;
    a_law = Rh*sx*(fd1 - fd0)/mm; a_kd = Rh*sx*(fd2 - fd1)/mm; a_wind = Rh*sx*(fd3 - fd2)/mm; a_vel = Rh*sx*(fd4 - fd3)/mm; a_attd = Rh*sx*(fd5 - fd4)/mm;
    zs = ie.Sa*ft + ba_t;
    dfz = zs(3) - ba_h(3);
    a_ba = Rh*[0; 0; dfz];
    a_tot = Rh*([fd5(1:2)/mm; ft(3) + dfz]) - Rt*ft;              % exact total of the model (with dfz as the only vertical error)
    Rtq = Rt; tilt = acos(min(Rtq(3, 3), 1));
    E(i, :) = [ph(1:2)' - pt(1:2)', vh(1:2)' - vt(1:2)', th(1:2)', th(3), (ba_h - ba_t)', wt(1:2)' , wh(1:2)', Fx(ix.wbar + 1)', kdh(1:2)', ...
        a_tot(1:2)', a_att(1:2)', a_law(1:2)', a_kd(1:2)', a_wind(1:2)', a_vel(1:2)', a_attd(1:2)', a_ba(1:2)', tilt, norm(vt(1:2)), si.n_app, si.law(1:3), ...
        si.emsig(1), si.emsig(2), si.em_q, vh(3) - vt(3), ph(3) - pt(3), norm(wt(1:2)), si.kl - si.k, Gm(1, 1), Gm(1, 2), Gm(2, 1), Gm(2, 2), pt(1), pt(2)];
end
% note: E columns: 1-2 pos err (truth - est), 3-4 vel err (truth - est), 5-6 tilt err NE, 7 yaw err, 8-10 ba err (true - est), 11-12 wind true NE, 13-14 wind est total NE,
% 15-16 est wbar NE, 17-18 est kd xy, 19-20 a_tot, 21-22 att, 23-24 law, 25-26 kd, 27-28 wind, 29-30 vel, 31-32 attd, 33-34 ba, 35 true tilt, 36 ground speed, 37 n_app,
% 38-40 law (sig T q), 41-42 em sig_h tau_h, 43 em q_wbar, 44 vz err, 45 z err, 46 |wind true| , 47 kl - k
keep = find(T >= -40);
hdr = ['seed,flyer,t,ep_n,ep_e,ev_n,ev_e,th_n,th_e,th_d,ba_x,ba_y,ba_z,wt_n,wt_e,wh_n,wh_e,wbar_n,wbar_e,kd_x,kd_y,a_n,a_e,att_n,att_e,law_n,law_e,kd_n,kd_e,wind_n,wind_e,vel_n,vel_e,attd_n,attd_e,ba_n,ba_e,', ...
    'tilt,gs,n_app,law_sig,law_T,law_q,em_sig_h,em_tau_h,em_q,vz_err,z_err,wt_abs,kl_k,G11,G12,G21,G22,pt_n,pt_e'];
fid = fopen(outcsv, 'a');
if ftell(fid) == 0, fprintf(fid, '%s\n', hdr); end
for ii = keep(:).'
    fprintf(fid, '%d,%s,%.3f', r.seed, r.flyer, T(ii));
    fprintf(fid, ',%.6g', E(ii, 1:53));
    fprintf(fid, '\n');
end
fclose(fid);
fprintf('budget %s: %d rows\n', file, numel(keep));
end
