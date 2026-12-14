function q = e3p_qinv(a)
%E3P_QINV Inverse of a unit quaternion [w x y z].
q = [a(1); -a(2:4)];
end
