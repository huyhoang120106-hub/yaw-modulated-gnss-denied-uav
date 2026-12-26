function [F, rep] = e3o_write_state(F, orc)
%E3O_WRITE_STATE The one truth read of O-init (stage C0, ticket C0-1; C0_criteria.md Section 2, user answer A3: the FULL state, position and
%   velocity included). ORACLE. [F, rep] = E3O_WRITE_STATE(F, orc), orc of P3N_ORC. Written into the e3x state, each with the covariance it
%   implies (rows and columns of the written states cleared, then the floors F.o.par on the diagonal):
%     position, velocity            orc.p, orc.v                        floors p_pos, p_vel
%     attitude                      orc.q (the quaternion)              floor p_att
%     accelerometer, gyro bias      orc.ba, orc.bg (the biases the filter's measurement model implies, P3N_ORC)   p_ba, p_bg
%     mean wind (N, E, vertical)    orc.wlp, the truth's low-pass wind   p_wind; gust slots 0 at the stationary variance of the
%                                   filter's OWN gust model (sig_h, sig_v), as OB (no truth enters that variance)
%     drag law                      the truth d0, D1, D2 (scaled to the filter's mass), drag scale states 1, variance p_kd
%   The states not listed (baro bias, GNSS error, scale / cross-axis, yaw-rate coupling) keep their own estimate; their covariance is not
%   touched except that the written states are decorrelated from them. The filter's own noise model, wind law (sig, T, q) and calibration
%   settings stay. rep.e = [position error (m); velocity error (m/s); attitude error (rad)] of the filter after the write, rep.w the
%   total wind written, rep.wt the truth it was made from: orc.wlp (gust slots 0), or, with par.gust_now (the v5 oracles e2oi5, e2of5), orc.w: the gust
%   slots then hold orc.w - orc.wlp at the variance p_wind, so the total wind of the instant is known.
o = F.o.par;
em = F.em;
ix = em.ix;
sh = numel(ix.nq) - numel(ix.th);
x = F.x;
P = F.P;
x(ix.np) = orc.p(:);
x(ix.nv) = orc.v(:);
x(ix.nq) = orc.q(:)/norm(orc.q);
x(ix.ba + sh) = orc.ba(:);
x(ix.bg + sh) = orc.bg(:);
x(ix.wbar + sh) = orc.wlp(1:2);
x(ix.nwz) = orc.wlp(3);
x(ix.wg + sh) = 0;
rep.wt = orc.wlp(:);
gv = [em.sig_h; em.sig_h; em.sig_v].^2;
if o.gust_now
    x(ix.wg + sh) = orc.w(:) - orc.wlp(:);
    rep.wt = orc.w(:);
    gv = o.p_wind*ones(3, 1);
end
x(ix.kd + sh) = 1;
ig = [ix.p, ix.v, ix.th, ix.ba, ix.bg, ix.wbar, ix.wg, ix.wz, ix.kd];
P(ig, :) = 0;
P(:, ig) = 0;
d = zeros(ix.n, 1);
d(ix.p) = o.p_pos;
d(ix.v) = o.p_vel;
d(ix.th) = o.p_att;
d(ix.ba) = o.p_ba;
d(ix.bg) = o.p_bg;
d(ix.wbar) = o.p_wind;
d(ix.wz) = o.p_wind;
d(ix.wg) = gv;
d(ix.kd) = o.p_kd;
P(ig, ig) = diag(d(ig));
% the truth drag law of the vehicle, per unit of the filter's mass (the filter divides by em.m)
s = em.m/orc.dm.m;
em.dm.d0 = orc.dm.d0(:)*s;
em.dm.D1 = orc.dm.D1*s;
em.dm.D2 = orc.dm.D2*s;
em.D2 = em.dm.D2;
F.x = x;
F.P = (P + P.')/2;
F.em = em;
% what the filter holds now against what was written (the read's own check)
qe = x(ix.nq);
rep.e = [norm(x(ix.np) - orc.p(:)); norm(x(ix.nv) - orc.v(:)); 2*acos(min(abs(qe.'*orc.q(:))/norm(orc.q), 1))];
rep.w = [x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh);
end
