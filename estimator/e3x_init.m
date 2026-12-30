function [x, P] = e3x_init(acc, head, zb, zg, em)
%E3X_INIT Initial e3x state at hover (stage S5, item E): as E3_INIT with the mixed drag inverse. Position from
%   the GNSS, velocity 0, wind from the drag inverse of the accelerometer x, y (em.dm: d0, D1, D2 horizontal
%   rows), roll / pitch the trim of that wind (A3_TRIM, which has no d0 term: the d0 of em.dm is not in the
%   trim, a limitation; only the initial attitude is affected), heading from the heading sensor, baro bias from baro and GNSS height, biases 0, kd = 1, scale /
%   cross-axis 0, vertical mean wind 0. x is 40 x 1, P = em.P0 (39 x 39).
ix = em.ix;
x = zeros(ix.nwz, 1);
x(ix.np) = zg;
R = rz(head);
dm2 = struct('d0', em.dm.d0(1:2), 'D1', em.dm.D1(1:2, 1:2), 'D2', em.dm.D2(1:2, 1:2));
for it = 1:em.init_trim_iter
    vb = p2d_drag_inverse(em.m*acc(1:2), dm2, em.init_inv_iter);   % body x, y airspeed of the measured drag
    w = -R*[vb; 0];
    w(3) = 0;
    R = a3_trim(em.dm.D1, em.dm.D2, em.m, em.g, -w, head);
end
x(ix.nq) = rot2quat(R);
r = zeros(numel(ix.nrest), 1);
r(7:8) = w(1:2);
r(15) = zb + zg(3);
r(19:21) = 1;
x(ix.nrest) = r;
P = em.P0;
end

function R = rz(psi)
R = [cos(psi), -sin(psi), 0; sin(psi), cos(psi), 0; 0, 0, 1];
end

function q = rot2quat(R)
% rotation matrix (body -> NED) to a Hamilton quaternion [w x y z]
t = trace(R);
if t > 0
    s = 2*sqrt(1 + t);
    q = [s/4; (R(3, 2) - R(2, 3))/s; (R(1, 3) - R(3, 1))/s; (R(2, 1) - R(1, 2))/s];
else
    [~, i] = max(diag(R));
    switch i
        case 1
            s = 2*sqrt(1 + R(1, 1) - R(2, 2) - R(3, 3));
            q = [(R(3, 2) - R(2, 3))/s; s/4; (R(1, 2) + R(2, 1))/s; (R(1, 3) + R(3, 1))/s];
        case 2
            s = 2*sqrt(1 + R(2, 2) - R(1, 1) - R(3, 3));
            q = [(R(1, 3) - R(3, 1))/s; (R(1, 2) + R(2, 1))/s; s/4; (R(2, 3) + R(3, 2))/s];
        otherwise
            s = 2*sqrt(1 + R(3, 3) - R(1, 1) - R(2, 2));
            q = [(R(2, 1) - R(1, 2))/s; (R(1, 3) + R(3, 1))/s; (R(2, 3) + R(3, 2))/s; s/4];
    end
end
q = q/norm(q);
end
