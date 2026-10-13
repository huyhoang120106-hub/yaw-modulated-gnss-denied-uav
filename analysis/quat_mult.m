function r = quat_mult(a, b)
%QUAT_MULT Hamilton product a*b of quaternions [w x y z] (double or sym).
r = [a(1)*b(1) - a(2:4).'*b(2:4);
     a(1)*b(2:4) + b(1)*a(2:4) + cross(a(2:4), b(2:4))];
end
