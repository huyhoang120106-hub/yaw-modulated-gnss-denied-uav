function m = p3_mag(R, Om, w_hover, D, k, p, p3)
%P3_MAG 3-axis magnetometer sample k of a Phase 3D run (unit field).
%   m = P3_MAG(R, Om, w_hover, D, k, p, p3), R body -> NED, Om rotor speeds (4),
%   w_hover the trim rotor speeds of the platform, D = P3_DRAW_RUN:
%     m = (I + S_si) R' B + b_hi + k_mc sum(Om.^2)/sum(w_hover.^2) + n_m
%   (PLAN.md m = R'B + delta_m + n_m; soft / hard iron and motor-current residuals).
m = R.'*p.mag.B_ned(:);
m = m + D.S_si*m + D.b_hi + D.k_mc*(sum(Om.^2)/sum(w_hover.^2)) + p3.mag.sigma*D.Nmag(:, k);
end
