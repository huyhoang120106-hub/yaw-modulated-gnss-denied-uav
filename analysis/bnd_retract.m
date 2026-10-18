function x = bnd_retract(xh, d, I)
%BND_RETRACT State x = xh (+) d of the WP1 error state (BND_INDEX).
%   Attitude q = exp(th) * q_hat, exp(th) = [cos(|th|/2); sin(|th|/2) th/|th|]
%   (small world-frame rotation); plain sums for the other states.
%   Analytic in d (no norm or abs on the value), so BND_LIN can differentiate
%   it with a complex step: |th|^2 = th.'*th, and a series for small angles.
xh = xh(:);
d = d(:);
x = xh;
x(I.x_noq) = xh(I.x_noq) + d(I.e_noth);
th = d(I.e.th);
a2 = th.'*th;
if abs(a2) < 1e-16
    dq = [1 - a2/8; th*(0.5 - a2/48)];
else
    a = sqrt(a2);
    dq = [cos(a/2); sin(a/2)*th/a];
end
x(I.x.q) = quat_mult(dq, xh(I.x.q));
end
