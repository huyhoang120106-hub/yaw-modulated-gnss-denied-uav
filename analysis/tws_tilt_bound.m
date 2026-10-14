function sig = tws_tilt_bound(G, p, t, mag)
%TWS_TILT_BOUND Cramer-Rao bound of the tilt (rad) from a TWS_GRAMIAN.
%   sig = TWS_TILT_BOUND(G, p, t, mag): the sensor parts G.Ws are re-weighted
%   from the output scales p.analysis.gramian.y_sigma to the white noise
%   densities t.noise, so W is the Fisher information of the window (all
%   states unknown, no prior, no turbulence). The structural directions
%   (TWS_STRUCTURAL: position, horizontal absolute-wind offset, and the turned
%   scene when mag is 'none') carry no tilt and are removed; then
%   Directions with information below t.crlb_null_tol times the largest are
%   exact zeros: a tilt with a component above t.crlb_leak_tol along them is
%   not separable (Inf); otherwise, on the remaining directions,
%   sig_i^2 = c_i' P (P' W P)^-1 P' c_i, c_i the component of the small
%   world-frame rotation 2 vec(dq q0^-1) about the horizontal magnetic north
%   (i = 1) and magnetic east (i = 2) axes (declination t.mag_hanoi.dec, the
%   same for both fields). With a magnetometer the weak direction is a turn
%   about B, whose tilt is about magnetic north; in geographic axes it would
%   leak into tilt_E through the declination.
W = zeros(numel(G.x0));
for i = 1:numel(G.sensors)
    s = G.sensors{i};
    W = W + G.Ws.(s)*(p.analysis.gramian.y_sigma.(s)/t.noise.(s))^2;
end
d = tws_structural(G.x0, G.names);
S = [d.pos, d.off(:, 1:2)];
if strcmp(mag, 'none')
    S = [S, d.yaw];
end
P = null(S.');
[U, L] = eig(0.5*(P.'*W*P + (P.'*W*P).'));
lam = diag(L);
nul = lam < t.crlb_null_tol*max(lam);
q0 = G.x0(7:10)/norm(G.x0(7:10));
C = zeros(2, numel(G.x0));
for j = 1:4
    ej = full(sparse(j, 1, 1, 4, 1));
    r = quat_mult(ej, [q0(1); -q0(2:4)]);
    C(:, 6 + j) = 2*r(2:3);
end
dec = t.mag_hanoi.dec;
C = [cos(dec), sin(dec); -sin(dec), cos(dec)]*C;
CP = C*P*U;
leak = sqrt(sum(CP(:, nul).^2, 2))./sqrt(sum(CP.^2, 2));
sig = sqrt(sum(CP(:, ~nul).^2./lam(~nul).', 2));
sig(leak > t.crlb_leak_tol) = Inf;
end
