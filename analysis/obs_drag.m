function fd = obs_drag(R, dv, mdl)
%OBS_DRAG Rotor drag in the body frame, f_d = -D1 v_r - D2 |v_r| v_r (double or sym).
%   fd = OBS_DRAG(R, dv, mdl) with v_r = R'*dv and dv = v - w (NED). The norm
%   is taken as |dv|, equal to |v_r| for a rotation, which keeps the symbolic
%   derivatives small.
vr = R.'*dv;
fd = -mdl.D1*vr - mdl.D2*(sqrt(dv.'*dv)*vr);
end
