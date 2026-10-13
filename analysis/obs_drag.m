function fd = obs_drag(R, dv, mdl)
%OBS_DRAG Rotor drag force in the body frame (double or sym).
%   fd = OBS_DRAG(R, dv, mdl) = -(d0 + D1 v_r + D2 |v_r| v_r), v_r = R'*dv,
%   dv = v - w (NED): Chen & Bai eq. (5), with the force opposing v_r. The
%   norm is taken as |dv|, equal to |v_r| for a rotation, which keeps the
%   symbolic derivatives small.
vr = R.'*dv;
fd = -(mdl.d0 + mdl.D1*vr + mdl.D2*(sqrt(dv.'*dv)*vr));
end
