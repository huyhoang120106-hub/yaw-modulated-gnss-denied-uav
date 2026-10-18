function mdl = obs_model_params(p, exact)
%OBS_MODEL_PARAMS Model constants used by OBS_F and OBS_H.
%   mdl = OBS_MODEL_PARAMS(p) takes them from params_default (doubles), with
%   the magnetic field of the analysis (p.analysis.B_ned), and uses the proper
%   rotation q*v*q^-1.
%   mdl = OBS_MODEL_PARAMS(p, true) returns the same constants as exact
%   symbolic rationals and uses the polynomial rotation (no division by q'q). On the unit sphere both
%   rotations agree, the flow keeps q'q constant, and q'q is measured, so the
%   observability matrices have the same row space; the polynomial form keeps
%   the symbolic derivatives small.
if nargin < 2
    exact = false;
end
mdl.m = p.uav.m;
mdl.g = p.g;
mdl.d0 = p.drag.d0;
mdl.D1 = p.drag.D1;
mdl.D2 = p.drag.D2;
mdl.B = p.analysis.B_ned;
if exact
    f = fieldnames(mdl);
    for i = 1:numel(f)
        mdl.(f{i}) = obs_exact(mdl.(f{i}));
    end
end
mdl.normalize_q = ~exact;
end
