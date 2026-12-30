function v = e3p_qlog(q)
%E3P_QLOG Rotation vector (3 x 1, rad, shortest) of a unit quaternion [w x y z]; inverse of E3P_QEXP.
if q(1) < 0
    q = -q;
end
s = norm(q(2:4));
if s < eps
    v = 2*q(2:4);
else
    v = 2*atan2(s, q(1))/s*q(2:4);
end
end
