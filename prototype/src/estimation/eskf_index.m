function ix = eskf_index()
%ESKF_INDEX Indices of the 17-dimensional error state.
%   dx = [dp(3); dv(3); dtheta(3); dbg(3); dba(3); dwind(2)]
%   dtheta is a body-frame (right) attitude perturbation, R = R_hat*Exp(dtheta).
%   dwind is the horizontal wind in the world frame.
ix.p = 1:3;
ix.v = 4:6;
ix.th = 7:9;
ix.bg = 10:12;
ix.ba = 13:15;
ix.w = 16:17;
ix.n = 17;
end
