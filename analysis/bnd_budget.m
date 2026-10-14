function res = bnd_budget(p, in_file, out_file)
%BND_BUDGET What sets the tilt CRB: one noise source changed at a time (diagnostic of WP1).
%   res = BND_BUDGET(p, in_file, out_file), in_file a BND_RUN_D result; adds
%   res.budget and saves to out_file. On the baseline hover (A0) and the
%   60 s yaw sweep (M2-60), the decision variant is recomputed with:
%     base              as in the run
%     q_bg = 0          no gyro bias random walk (the Phase 2 temperature drift)
%     q_bg / 2          half of it
%     gyro white = 0    no gyro white noise
%     gust sigma / 2    horizontal and vertical OU gust std halved
%     gust sigma / 100  (almost) no gust
%     q_bg = 0, gust / 100
%     wind rate ~ 0     dw/dt = 1e-4 m/s^2 (nearly a constant wind)
%     perfect wd prior  wind-rate prior 1e-4 m/s^2 fused at t_loss
%   For each: larger / smaller principal tilt std at t_loss + b.T_drift.
%   A diagnostic only: it changes no setting of the cases or of the criterion.
b = bnd_params(p);
m = bnd_model_params(p, b);
S = load(in_file);
res = S.res;
C = bnd_cases(b);
V = {'base', b, {}; ...
    'q_bg = 0', setfield(b, 'q_bg', 0), {}; ...
    'q_bg / 2', setfield(b, 'q_bg', b.q_bg/2), {}; ...
    'gyro white = 0', setfield(b, 'gyro_density', 0), {}; ...
    'gust sigma / 2', setfield(b, 'gust_sigma', b.gust_sigma/2), {}; ...
    'gust sigma / 100', setfield(b, 'gust_sigma', b.gust_sigma/100), {}; ...
    'q_bg = 0, gust sigma / 100', setfield(setfield(b, 'q_bg', 0), 'gust_sigma', b.gust_sigma/100), {}; ...
    'wind rate ~ 0 (dw/dt = 1e-4)', b, {'dwdt', 1e-4}; ...
    'perfect wind-rate prior (1e-4)', b, {'wd_prior', 1e-4}}; %#ok<SFLD>
res.budget = struct('case', {}, 'variant', {}, 'tilt', {});
pre = [];
for nm = {'A0', 'M2-60'}
    c = C(strcmp({C.name}, nm{1}));
    nom = bnd_nominal(p, b, c.traj, m);
    lin = bnd_linearize(nom, m, b, pre);
    pre = lin;
    for i = 1:size(V, 1)
        bi = V{i, 2};
        o = bnd_opt(bi, c.opt{:}, V{i, 3}{:});
        s = bnd_summary(bnd_pcrb(lin, nom, bi, o), nom, bi);
        res.budget(end+1) = struct('case', nm{1}, 'variant', V{i, 1}, 'tilt', s.tilt);
        fprintf('%-6s %-32s +%gs %5.2f / %5.2f   +%gs %5.2f / %5.2f mrad\n', nm{1}, V{i, 1}, ...
            b.T_drift(1), 1e3*s.tilt(:, 1), b.T_drift(2), 1e3*s.tilt(:, 2));
    end
end
if nargin >= 3 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
end
end
