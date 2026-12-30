function r = p3_mission_ref(t, p, mp)
%P3_MISSION_REF Stage B3 mission reference (B3a_criteria.md): the 2D WP-R path (figure-eight
%   with its heading pattern until w.t_straight, then straight North with a minimum-jerk ramp
%   to w.V) in the horizontal plane at the altitude mp.alt, with E0-std's take-off heading
%   sweeps. r: p, v, a (3x1 NED), psi.
persistent q w
if isempty(q)
    q = p.proto2d;
    w = wpr_params(p);
    w.V = mp.v;
end
e = wpr_reference(t, q, w, Inf);
% take-off calibration heading sweeps of E0-std (WPN_E0_STD cal_sweep = 2 alternating cycles of
% +/-p.yaw.amp at p.yaw.rate from q.traj.t_start), as the 2D runs
t1 = q.traj.t_start + mp.cal_sweep*4*p.yaw.amp/p.yaw.rate;
if t >= q.traj.t_start && t < t1
    [e(7), e(8)] = yaw_policy('alternating', t - q.traj.t_start, q.psi0, p.yaw.amp, p.yaw.rate);
end
r = struct('p', [e(1:2); -mp.alt], 'v', [e(3:4); 0], 'a', [e(5:6); 0], 'psi', e(7));
end
