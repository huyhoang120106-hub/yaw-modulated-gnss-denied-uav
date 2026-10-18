function s = wp1b_series(r, b)
%WP1B_SERIES Horizontal position PCRB after t_loss on a 1 s grid (for T_safe).
%   s = WP1B_SERIES(r, b), r from BND_PCRB or WP1BS_PCRB: s.t (s after t_loss,
%   0:1:b.T_end), s.rms = sqrt(P_NN + P_EE), s.max = larger principal std of the
%   2 x 2 horizontal block [m].
s.t = 0:1:b.T_end;
k = r.k_loss + round(s.t/b.dt);
s.rms = zeros(size(s.t));
s.max = zeros(size(s.t));
for i = 1:numel(k)
    P = r.P_ph(:, :, k(i));
    s.rms(i) = sqrt(trace(P));
    s.max(i) = sqrt(max(eig(0.5*(P + P.'))));
end
end
