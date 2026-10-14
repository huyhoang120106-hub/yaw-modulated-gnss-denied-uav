function x = bnd_retract(xh, d, I)
%BND_RETRACT State x = xh (+) d of the WP1 error state (BND_INDEX).
%   Attitude q = exp(th) * q_hat, exp(th) = [cos(|th|/2); sin(|th|/2) th/|th|]
%   (small world-frame rotation); plain sums for the other states.
xh = xh(:);
d = d(:);
x = xh;
x(I.x_noq) = xh(I.x_noq) + d(I.e_noth);
th = d(I.e.th);
a = norm(th);
if a < 1e-15
    dq = [1; th/2];
else
    dq = [cos(a/2); sin(a/2)*th/a];
end
x(I.x.q) = quat_mult(dq, xh(I.x.q));
end
