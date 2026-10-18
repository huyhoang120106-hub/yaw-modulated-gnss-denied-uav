function ref = diag2_reference(t, q, policy, t_loss, amp, rate, t_sweep)
%DIAG2_REFERENCE P2D_REFERENCE with an optional alternating sweep before t_loss.
%   ref = DIAG2_REFERENCE(t, q, policy, t_loss, amp, rate, t_sweep): from
%   t_sweep to t_loss the heading follows YAW_POLICY('alternating', t - t_sweep)
%   (D2, D3: option A); t_sweep = Inf keeps the Gate 2 reference. The position
%   reference is unchanged. t_loss - t_sweep must be a whole number of sweep
%   periods so that the sweep ends at psi0 at t_loss.
ref = p2d_reference(t, q, policy, t_loss, amp, rate);
if t >= t_sweep && t < t_loss
    [ref(7), ref(8)] = yaw_policy('alternating', t - t_sweep, q.psi0, amp, rate);
end
end
