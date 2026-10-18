function T = bnd_outback_time(b)
%BND_OUTBACK_TIME Duration of the out-and-back of BND_TRAJ after t_loss [s]:
%   outbound leg, 180 deg turn of radius b.traj.ob_R at b.traj.V, return leg.
T = 2*b.traj.ob_out + pi*b.traj.ob_R/b.traj.V;
end
