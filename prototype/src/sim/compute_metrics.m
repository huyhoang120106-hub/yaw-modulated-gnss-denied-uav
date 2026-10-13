function M = compute_metrics(L, P)
%COMPUTE_METRICS Tracking and estimation metrics of one run.
%   Calibration window: the last 20 s before the flow outage (or before the
%   end of the flight when there is no outage).
%
%   track_rmse_xy   RMS horizontal distance truth-reference after the hover [m]
%   track_rmse_z    RMS altitude tracking error after the hover [m]
%   nav_err_final   horizontal position estimation error at the end [m]
%   outage_drift    growth of the horizontal position estimation error over
%                   the flow outage [m]
%   ba_err          RMS horizontal accelerometer-bias error, calibration window [m/s^2]
%   wind_err        RMS horizontal wind error, calibration window [m/s]
%   ba_sig, wind_sig  filter 1-sigma (horizontal RMS) at the end of the window
%   att_err_deg     RMS tilt (roll/pitch) estimation error, calibration window [deg]

t = L.t;
fly = t >= P.traj.hover_time;
if isempty(P.flow.outage)
    t_cal = t(end);
else
    t_cal = P.flow.outage(1);
end
cal = t >= t_cal - 20 & t < t_cal;
ix = eskf_index();

e_track = L.p - L.p_ref;
e_nav = L.p_hat - L.p;
e_ba = L.ba_hat(1:2, :) - L.ba(1:2, :);
e_w = L.w_hat - L.wind(1:2, :);
k_cal = find(cal, 1, 'last');

M.track_rmse_xy = sqrt(mean(sum(e_track(1:2, fly).^2, 1)));
M.track_rmse_z = sqrt(mean(e_track(3, fly).^2));
nav_xy = sqrt(sum(e_nav(1:2, :).^2, 1));
M.nav_err_final = nav_xy(end);
if isempty(P.flow.outage)
    M.outage_drift = NaN;
else
    k0 = find(t >= P.flow.outage(1), 1, 'first');
    k1 = find(t < P.flow.outage(2), 1, 'last');
    M.outage_drift = nav_xy(k1) - nav_xy(k0);
end
M.ba_err = sqrt(mean(sum(e_ba(:, cal).^2, 1)/2));
M.wind_err = sqrt(mean(sum(e_w(:, cal).^2, 1)/2));
M.ba_sig = sqrt(mean(L.sig(ix.ba(1:2), k_cal).^2));
M.wind_sig = sqrt(mean(L.sig(ix.w, k_cal).^2));
M.att_err_deg = sqrt(mean(sum(L.att_err(1:2, cal).^2, 1)/2))*180/pi;
end
