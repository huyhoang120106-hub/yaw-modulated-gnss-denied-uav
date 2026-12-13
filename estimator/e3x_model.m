function em = e3x_model(p, c, p3, u_drag, u_gust, wbar_nom, sigma_nom, n3e, fc)
%E3X_MODEL e3x model of one run (stage S5, item E): the E0-3D values (E3_MODEL) plus the estimator's
%   nominal drag law em.dm (d0, D1, D2), the drag-scale channel em.kd_meas, the accelerometer variance per
%   axis em.R_acc (2 x 1; em.R_acc0 = its fixed tuning), the vertical mean-wind slot (em.q_wz, prior in em.P0(39, 39)), em.jac_floor and the
%   initialisation iteration counts. Defaults are in the estimator substruct n3e = n3.e3x of P3N_PARAMS, handed in by the caller (this file never reads P3N_PARAMS): every extension off, so e3x equals
%   E0-3D. fc (optional struct, a flyer configuration) may set d0, D1, kd_meas, q_wz, sig0_wz; any other
%   field is ignored here. The estimator's D1 and d0 come from fc (flyer configuration, e.g. a drag calibration),
%   else 0 from P3N_PARAMS; em.dm.D2 = em.D2 and E3X_DYN errors if they ever differ. Only the model inputs are read: p, c, p3 are the same inputs as E3_MODEL.
if nargin < 9 || isempty(fc)
    fc = struct();
end
d = n3e;
em = e3_model(p, c, p3, u_drag, u_gust, wbar_nom, sigma_nom);
ix = e3x_index();
em.dm = struct('d0', pick(fc, 'd0', d.d0), 'D1', pick(fc, 'D1', d.D1), 'D2', em.D2);
em.kd_meas = pick(fc, 'kd_meas', d.kd_meas);
em.q_wz = pick(fc, 'q_wz', d.q_wz);
em.jac_floor = d.jac_floor;
em.init_trim_iter = d.init_trim_iter;
em.init_inv_iter = d.init_inv_iter;
em.R_acc = [em.R_acc; em.R_acc];
em.R_acc0 = em.R_acc;                    % the fixed tuning: E3G_PRE adds the measured excess to it
s0wz = pick(fc, 'sig0_wz', d.sig0_wz);
em.P0 = blkdiag(em.P0, s0wz^2);
em.ix = ix;
end

function v = pick(s, name, default)
if isfield(s, name)
    v = s.(name);
else
    v = default;
end
end
