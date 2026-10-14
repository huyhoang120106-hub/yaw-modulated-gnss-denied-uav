function s = bnd_summary(r, nom, b)
%BND_SUMMARY Metrics of one posterior CRB run (BND_PCRB) as in decision_criterion.md.
%   s = BND_SUMMARY(r, nom, b):
%     s.tilt_loss     principal tilt std at t_loss (after the update) [rad], [max; min]
%     s.tilt          principal tilt std at t_loss + T, T = b.T_drift, 2 x nT [rad]
%                     (column 1, T = b.T_metric, is the decision metric)
%     s.tilt_aw       tilt std about the along-wind and cross-wind horizontal
%                     axes at t_loss + b.T_metric [rad] (wind direction of b.w_mean)
%     s.drift         implied drift g sigma_max T^2/2, sigma_max at t_loss + b.T_metric,
%                     for T = b.T_drift [m]
%     s.pos           horizontal position PCRB (RMS of N, E) at t_loss + T [m]
k = r.k_loss + round(b.T_drift/b.dt);
km = r.k_loss + round(b.T_metric/b.dt);
s.tilt_loss = sort(sqrt(max(eig(r.P_tilt(:, :, r.k_loss)), 0)), 'descend');
s.tilt = zeros(2, numel(k));
s.pos = zeros(1, numel(k));
for i = 1:numel(k)
    s.tilt(:, i) = sort(sqrt(max(eig(r.P_tilt(:, :, k(i))), 0)), 'descend');
    s.pos(i) = sqrt(trace(r.P_ph(:, :, k(i))));
end
P = r.P_tilt(:, :, km);
wdir = b.w_mean(1:2)/norm(b.w_mean(1:2));
cw = [-wdir(2); wdir(1)];
s.tilt_aw = [sqrt(wdir.'*P*wdir); sqrt(cw.'*P*cw)];
sm = sort(sqrt(max(eig(P), 0)), 'descend');
s.metric = sm;
s.drift = 0.5*b.g*sm(1)*b.T_drift.^2;
end
