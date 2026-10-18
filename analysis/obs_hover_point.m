function hp = obs_hover_point(p)
%OBS_HOVER_POINT Phase 1 evaluation point: hover equilibrium in the analysis wind.
%   hp = OBS_HOVER_POINT(p) returns hp.x0 (19x1 state, ground velocity 0),
%   hp.T (thrust), hp.R, hp.tilt (rad), hp.iterations and hp.residual = |v'|.
a = p.analysis;
mdl = obs_model_params(p);
[R, T, it, res] = obs_trim_attitude(mdl, a.x0.w, a.hover_yaw, a.trim_tol, a.trim_maxit);
hp.x0 = [a.x0.p; zeros(3, 1); rot2quat_hamilton(R); a.x0.ba; a.x0.bg; a.x0.w];
hp.T = T;
hp.R = R;
hp.tilt = acos(R(3,3));
hp.iterations = it;
hp.residual = res;
end
