function m = mag3_body(th, psi, Bn)
%MAG3_BODY Magnetic field in the body frame for the attitude of the 2D model (WP-S).
%   m = MAG3_BODY(th, psi, Bn): th (2x1) tilt (horizontal thrust acceleration / g,
%   N-E), psi heading, Bn (3x1) field in NED. The attitude is the one the 2D truth
%   implies (P2D_TRUTH_STEP): body z = (-th_N, -th_E, 1)/sqrt(1 + |th|^2) (thrust
%   along -body z), body x = (cos psi, sin psi, 0) made orthogonal to body z, body
%   y = z x x. m = R_nb' Bn (PLAN.md: m = R' B + delta_m + n_m without the
%   disturbance and noise).
b3 = [-th(1); -th(2); 1]/sqrt(1 + th(1)^2 + th(2)^2);
h = [cos(psi); sin(psi); 0];
b1 = h - (h.'*b3)*b3;
b1 = b1/sqrt(b1.'*b1);
b2 = [b3(2)*b1(3) - b3(3)*b1(2); b3(3)*b1(1) - b3(1)*b1(3); b3(1)*b1(2) - b3(2)*b1(1)];
m = [b1.'*Bn; b2.'*Bn; b3.'*Bn];
end
