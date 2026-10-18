function w_cmd = p2d_controller(xh, ref, cm, em)
%P2D_CONTROLLER Body-rate command of the 2D prototype from the estimate.
%   w_cmd = P2D_CONTROLLER(xh, ref, cm, em): xh the EKF state (P2D_EKF_INDEX),
%   ref from P2D_REFERENCE, cm = controller gains (kp, kd, tau_tilt, k_yaw,
%   tilt_max), em = estimator model (its drag model and g, m).
%     a_des = a_ref - kp (p - p_ref) - kd (v - v_ref)
%     theta_des = (a_des - R f_d(R'(v - w))/m)/g      (drag feed-forward)
%     theta rate = (theta_des - theta)/tau_tilt, turned into body rates with
%     the estimated heading; yaw rate = psi_dot_ref + k_yaw wrap(psi_ref - psi).
%   Only the estimate is used (CLAUDE.md rule 5).
R = rot2d(xh(7));
a_des = ref(5:6) - cm.kp*(xh(1:2) - ref(1:2)) - cm.kd*(xh(3:4) - ref(3:4));
fd = p2d_drag(R.'*(xh(3:4) - xh(13:14) - xh(15:16)), em.drag);
th_des = (a_des - R*fd/em.m)/em.g;
n = sqrt(th_des.'*th_des);
if n > cm.tilt_max
    th_des = th_des*cm.tilt_max/n;
end
u = R.'*(th_des - xh(5:6))/cm.tau_tilt;
w_cmd = [u(2); -u(1); ref(8) + cm.k_yaw*wrap_pi(ref(7) - xh(7))];
end
