function q = e3p_qexp(v)
%E3P_QEXP Unit quaternion of the rotation vector v (3 x 1, rad).
a = norm(v);
if a < eps
    q = [1; v(:)/2];
else
    q = [cos(a/2); sin(a/2)/a*v(:)];
end
end
