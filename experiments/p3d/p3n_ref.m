function r = p3n_ref(t, mis, C)
%P3N_REF Reference of one S5 3D flight at time t (S5_design.md Section 5; ticket T-M): the pre-loss path, and from
%   mis.t_sw the NM mission's path along the course (North) at the altitude C.alt.
%   r = P3N_REF(t, mis, C): r.p, r.v, r.a (3 x 1 NED), r.psi, r.psi_dot.
%   t < mis.t_sw: the B3 path of P3_MISSION_REF (the WP-R path with E0-std's take-off heading sweeps), from the
%   constants in C.pre (set by P3N_SETUP; no persistent).
%   t >= mis.t_sw: MIS_REF of WPN_SIMULATE.m:2418-2479 ported unchanged to 3D: minimum-jerk velocity segments
%   mis.seg = [t0, s0, v_a, v_b, T] (the row with the last t0 <= t), the n-loop figure-eight mis.f8 = [t8, T8, s_c, A, n]
%   (Gerono lemniscate centred on s_c, rest to rest, heading psi0, or psi0 + a sin(2 pi n u) with mis.f8_yaw =
%   [a, n]) and the heading turn mis.yaw_turn. The 2D test of this port is tests/test_p3n_mission.m (section 1).
if t >= mis.t_sw
    e = zeros(8, 1);
    seg = mis.seg;
    i = find(seg(:, 1) <= t, 1, 'last');
    g = seg(i, :);
    tau = t - g(1);
    T = g(5);
    dv = g(4) - g(3);
    if tau < T
        x = tau/T;
        s = g(2) + g(3)*tau + dv*T*(2.5*x^4 - 3*x^5 + x^6);
        sd = g(3) + dv*(10*x^3 - 15*x^4 + 6*x^5);
        sdd = dv/T*(30*x^2 - 60*x^3 + 30*x^4);
    else
        s = g(2) + g(3)*T + dv*T/2 + g(4)*(tau - T);
        sd = g(4);
        sdd = 0;
    end
    e(1) = s;
    e(3) = sd;
    e(5) = sdd;
    e(7) = C.psi0;
    if ~isempty(mis.yaw_turn) && t >= mis.yaw_turn
        x = min((t - mis.yaw_turn)/C.mis.T_rev, 1);
        e(7) = wrap_pi(C.psi0 + pi*(10*x^3 - 15*x^4 + 6*x^5));
        e(8) = pi/C.mis.T_rev*(30*x^2 - 60*x^3 + 30*x^4)*(x < 1);
    end
    f8 = mis.f8;
    if ~isempty(f8) && t >= f8(1) && t < f8(1) + f8(2)*f8(5)
        T8 = f8(2);
        A = f8(4);
        u = mod(t - f8(1), T8)/T8;
        phi = 2*pi*u - sin(2*pi*u);
        dphi = 2*pi*(1 - cos(2*pi*u))/T8;
        ddphi = (2*pi)^2*sin(2*pi*u)/T8^2;
        e(1:2) = [f8(3); 0] + A*[-sin(phi); sin(2*phi)/2];
        e(3:4) = A*[-cos(phi); cos(2*phi)]*dphi;
        e(5:6) = A*([sin(phi); -2*sin(2*phi)]*dphi^2 + [-cos(phi); cos(2*phi)]*ddphi);
        e(7) = C.psi0;
        e(8) = 0;
        if ~isempty(mis.f8_yaw)
            ay = mis.f8_yaw(1);
            ny = mis.f8_yaw(2);
            e(7) = wrap_pi(C.psi0 + ay*sin(2*pi*ny*u));
            e(8) = ay*2*pi*ny/T8*cos(2*pi*ny*u);
        end
    end
else
    pre = C.pre;
    e = wpr_reference(t, pre.q, pre.w, Inf);
    if t >= pre.q.traj.t_start && t < pre.t_sweep_end
        [e(7), e(8)] = yaw_policy('alternating', t - pre.q.traj.t_start, pre.q.psi0, pre.yaw_amp, pre.yaw_rate);
    end
end
r = struct('p', [e(1:2); -C.alt], 'v', [e(3:4); 0], 'a', [e(5:6); 0], 'psi', e(7), 'psi_dot', e(8));
end
