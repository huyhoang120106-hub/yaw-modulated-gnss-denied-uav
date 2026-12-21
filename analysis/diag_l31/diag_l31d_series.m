function diag_l31d_series(file, outcsv)
% L31d diagnosis (analysis/staged/env/L31d_diag.md) part 2: the horizontal position / velocity error of one flight and the exact decomposition of its
% velocity-error RATE, AFTER the flight, from the 1 Hz record of the p3n_log shadow (truth + flyer state, read only here; CLAUDE.md rule 5), for BOTH
% flyer structures: the E2 family (kind e3x: e2cm3, e0cm3) and the PX4-class filter (kind e3p: e0p_def, drag fusion off). One CSV row per sample with t - t_entry >= -40 s.
% Common terms (NED, m/s^2): a_hat - a_true = (R_hat - R_true) f_true  [att]  + R_hat*(S_a f + b_a,true - b_a,hat)  [bias: every axis]  (e3p: exact, the strapdown
%   acceleration is R_hat (acc - b_a) + g; e3x: its horizontal part is the drag MODEL, see below). e3x extra: the horizontal specific force is the drag model
%   (E3X_DYN): [law, kd, wind, vel, attd] as in DIAG_L31B_BUDGET (called here for the e3x flights, same CSV columns), the vertical one the accelerometer.
% Columns (both kinds): seed, flyer, t, ep_n, ep_e (estimate - truth, m), ev_n, ev_e (m/s), th_n, th_e, th_d (attitude error, rad, est - truth as DIAG_L31B_BUDGET),
%   bae_x, bae_y, bae_z (true - est accelerometer bias [m/s^2], the scale-factor part S_a f excluded), sf_n, sf_e (R_hat S_a f_true horizontal), a_att_n, a_att_e,
%   a_bias_n, a_bias_e (R_hat (S_a f + b_t - b_h), horizontal), wt_n, wt_e (true total wind), wh_n, wh_e (estimated total wind; NaN for e3p), gs (true ground speed),
%   tilt (true tilt, rad), pt_n, pt_e (true position), vt_n, vt_e (true velocity).
% NUMERIC: angles in rad; accelerations in m/s^2.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
Z = load(file);
r = Z.r; lg = Z.lg; m = lg.meta; s = lg.s; ix = m.ix;
n = numel(s); dt = m.dt;
te = r.events.t_entry;
ie = m.ie;
I3 = eye(3);
isx = strcmp(m.kind, 'e3x');
E = NaN(n, 26);
T = zeros(n, 1);
for i = 1:n
    si = s{i};
    t = si.k*dt; T(i) = t - te;
    x = si.x; Fx = si.Fx(:);
    Rt = quat2rot_hamilton(x(7:10)); Rh = quat2rot_hamilton(Fx(ix.nq));
    pt = x(1:3); vt = x(4:6); ph = Fx(ix.np); vh = Fx(ix.nv);
    Dr = Rt*Rh.' - I3;
    th = -[Dr(3, 2) - Dr(2, 3); Dr(1, 3) - Dr(3, 1); Dr(2, 1) - Dr(1, 2)]/2;
    dTc = m.dT*min(max((t - m.t_loss)/m.out_dur, 0), 1);
    ba_t = ie.ba0 + ie.ca*dTc;
    if isx
        ba_h = Fx(ix.ba + 1); wh = [Fx(ix.wbar + 1); Fx(ix.nwz)] + Fx(ix.wg + 1);
    else
        ba_h = Fx(ix.nba); wh = NaN(3, 1);
    end
    ft = si.f(:); wt = si.wtot(:);
    sf = ie.Sa*ft;
    a_att = (Rh - Rt)*ft;
    a_bias = Rh*(sf + ba_t - ba_h);
    sfn = Rh*sf;
    E(i, :) = [ph(1:2)' - pt(1:2)', vh(1:2)' - vt(1:2)', th', (ba_t - ba_h)', sfn(1:2)', a_att(1:2)', a_bias(1:2)', wt(1:2)', wh(1:2)', ...
        norm(vt(1:2)), acos(min(Rt(3, 3), 1)), pt(1:2)', vt(1:2)'];
end
keep = find(T >= -40);
hdr = 'seed,flyer,t,ep_n,ep_e,ev_n,ev_e,th_n,th_e,th_d,bae_x,bae_y,bae_z,sf_n,sf_e,a_att_n,a_att_e,a_bias_n,a_bias_e,wt_n,wt_e,wh_n,wh_e,gs,tilt,pt_n,pt_e,vt_n,vt_e';
fid = fopen(outcsv, 'a');
if ftell(fid) == 0, fprintf(fid, '%s\n', hdr); end
for ii = keep(:).'
    fprintf(fid, '%d,%s,%.3f', r.seed, r.flyer, T(ii));
    fprintf(fid, ',%.7g', E(ii, 1:26));
    fprintf(fid, '\n');
end
fclose(fid);
fprintf('series %s: %d rows\n', file, numel(keep));
end
