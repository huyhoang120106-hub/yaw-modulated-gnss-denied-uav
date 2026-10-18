function m = bnd_model_params(p, b, tau_wd)
%BND_MODEL_PARAMS Constants of BND_F and BND_H.
%   m = BND_MODEL_PARAMS(p, b, tau_wd), b = BND_PARAMS(p); tau_wd defaults to
%   b.tau_wd. Drag, mass and gravity as OBS_MODEL_PARAMS (truth drag, CB).
if nargin < 3
    tau_wd = b.tau_wd;
end
m = obs_model_params(p);
m.B = b.B;
m.tau_wd = tau_wd;
m.tau_g = b.gust_tau;
m.tau_beta = b.gnss_tau;
m.I = bnd_index();
end
