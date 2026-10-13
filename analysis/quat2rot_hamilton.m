function R = quat2rot_hamilton(q, normalize)
%QUAT2ROT_HAMILTON Rotation matrix (body to NED) of a Hamilton quaternion [w x y z].
%   R = QUAT2ROT_HAMILTON(q) equals the map v -> q*v*q^-1, a pure rotation for
%   any nonzero q. R = QUAT2ROT_HAMILTON(q, false) skips the division by q'q
%   (polynomial in q; equal to the above for a unit q). Works for double and sym.
if nargin < 2
    normalize = true;
end
qw = q(1);
qv = q(2:4);
S = [0, -qv(3), qv(2); qv(3), 0, -qv(1); -qv(2), qv(1), 0];
R = (qw^2 - qv.'*qv)*eye(3) + 2*(qv*qv.') + 2*qw*S;
if normalize
    R = R/(q.'*q);
end
end
