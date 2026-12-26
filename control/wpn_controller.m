function [w_cmd, th] = wpn_controller(xh, ref, cm, em, ff, dth)
%WPN_CONTROLLER Body-rate command and commanded tilt of the 2D prototype (WP-N).
%   [w_cmd, th] = WPN_CONTROLLER(xh, ref, cm, em, ff, dth): P2D_CONTROLLER with the
%   feed-forward chosen by ff (analysis/decision_criterion_wpn.md):
%     ff.mode 'ekf'    a_ff = R f_d(R'(v - w_hat))/m with the estimate's wind (= P2D_CONTROLLER)
%             'wind'   the same with the wind ff.w (2x1; zeros = no compensation)
%             'dob'    a_ff = ff.d (the DOB drag acceleration, N-E)
%   theta = (a_des - a_ff)/g + dth (dth: the NN term, N-E, already bounded), then the
%   tilt limit; th is the commanded tilt (N-E). Only the estimate is used.
R = rot2d(xh(7));
a_des = ref(5:6) - cm.kp*(xh(1:2) - ref(1:2)) - cm.kd*(xh(3:4) - ref(3:4));
switch ff.mode
    case 'ekf'
        a_ff = R*p2d_drag(R.'*(xh(3:4) - xh(13:14) - xh(15:16)), em.drag)/em.m;
    case 'wind'
        a_ff = R*p2d_drag(R.'*(xh(3:4) - ff.w), em.drag)/em.m;
    case 'dob'
        a_ff = ff.d;
    otherwise
        error('wpn_controller:mode', 'Unknown feed-forward ''%s''.', ff.mode);
end
th = (a_des - a_ff)/em.g + dth;
n = sqrt(th.'*th);
if n > cm.tilt_max
    th = th*cm.tilt_max/n;
end
u = R.'*(th - xh(5:6))/cm.tau_tilt;
w_cmd = [u(2); -u(1); ref(8) + cm.k_yaw*wrap_pi(ref(7) - xh(7))];
end
