function q = rot2quat_hamilton(R)
%ROT2QUAT_HAMILTON Unit Hamilton quaternion [w x y z] with w >= 0 of a rotation matrix.
%   Shepperd's method: picks the largest of w, x, y, z to divide by.
t = [trace(R); R(1,1); R(2,2); R(3,3)];
[~, k] = max([t(1), 2*t(2) - t(1), 2*t(3) - t(1), 2*t(4) - t(1)]);
switch k
    case 1
        w = sqrt(1 + t(1))/2;
        q = [w; (R(3,2) - R(2,3))/(4*w); (R(1,3) - R(3,1))/(4*w); (R(2,1) - R(1,2))/(4*w)];
    case 2
        x = sqrt(1 + 2*R(1,1) - t(1))/2;
        q = [(R(3,2) - R(2,3))/(4*x); x; (R(1,2) + R(2,1))/(4*x); (R(1,3) + R(3,1))/(4*x)];
    case 3
        y = sqrt(1 + 2*R(2,2) - t(1))/2;
        q = [(R(1,3) - R(3,1))/(4*y); (R(1,2) + R(2,1))/(4*y); y; (R(2,3) + R(3,2))/(4*y)];
    otherwise
        z = sqrt(1 + 2*R(3,3) - t(1))/2;
        q = [(R(2,1) - R(1,2))/(4*z); (R(1,3) + R(3,1))/(4*z); (R(2,3) + R(3,2))/(4*z); z];
end
if q(1) < 0
    q = -q;
end
q = q/norm(q);
end
