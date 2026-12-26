function [ac, Phi, Qv] = ekf_sd_predict(x, Phi, acc, R, dt, g, o)
%EKF_SD_PREDICT Stage B2 (analysis/staged/env/B2_criteria.md): the strapdown velocity prediction of the shared base
%   filter. The accelerometer is the input of the velocity dynamics, as in PX4 EKF2 (IMU-driven prediction, drag
%   fused as a measurement of the same sample: EKF2 drag_fusion.cpp); the drag model then enters once, in the
%   accelerometer measurement (the air velocity it implies), and not again in the dynamics.
%     v' = g theta + R(psi) a,   a = (I - S)(acc - b_a - e_a)
%   with b_a = x(8:9), e_a = x(o.ix_ea) (coloured vibration states, where the filter has them) and S the accelerometer
%   scale / cross-axis consider states x(o.ix_sa) (measured = (I + S) f), as the measurement rows use them.
%   x: the PRIOR state (before this step); Phi: the transition built by the caller, whose velocity rows (3:4) are
%   replaced here except the tilt column (g dt, unchanged); acc (2x1) the body x, y accelerometer sample; R the
%   heading rotation at the prior; g [m/s^2]; o.sd_qa (2x1) the per-sample variance of the accelerometer's own noise
%   (datasheet white + the filter's vibration estimate, E1G_PRE), which drives the velocity as process noise.
%   ac: the NED acceleration of the step; Qv: the velocity process noise, to be added to the caller's Qd.
%   The correlation between the sample used here and the same sample in the drag measurement is not modelled (as
%   PX4); the drag measurement's noise carries the drag-model error (params_default e.acc_model_sigma).
a = acc - x(8:9);
ie = [];
if isfield(o, 'ix_ea') && ~isempty(o.ix_ea) && numel(x) >= max(o.ix_ea)
    ie = o.ix_ea;
    a = a - x(ie);
end
is = [];
IS = eye(2);                        % d a / d (acc - b_a - e_a)
if isfield(o, 'ix_sa') && ~isempty(o.ix_sa) && numel(x) >= max(o.ix_sa)
    is = o.ix_sa;
    S = [x(is(1)), x(is(2)); x(is(3)), x(is(4))];
    a0 = a;
    a = a0 - S*a0;
    IS = eye(2) - S;
end
ac = g*x(5:6) + R*a;
th = Phi(3:4, 5:6);                 % the tilt column (g dt), kept
Phi(3:4, :) = 0;
Phi(3:4, 3:4) = eye(2);
Phi(3:4, 5:6) = th;
Phi(3:4, 7) = (R*[-a(2); a(1)])*dt;  % d(R a)/d psi
Phi(3:4, 8:9) = -R*IS*dt;
if ~isempty(ie)
    Phi(3:4, ie) = -R*IS*dt;
end
if ~isempty(is)
    Phi(3:4, is) = -R*[a0(1), a0(2), 0, 0; 0, 0, a0(1), a0(2)]*dt;
end
Qv = zeros(size(Phi));
Qv(3:4, 3:4) = R*diag(o.sd_qa(:).*ones(2, 1))*R.'*dt^2;
end
