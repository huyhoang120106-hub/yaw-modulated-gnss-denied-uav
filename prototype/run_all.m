function run_all(mode)
%RUN_ALL Reproduce every result: simulations, Monte Carlo, observability, figures.
%   RUN_ALL() runs the full study and writes figures and tables to results/.
%   RUN_ALL('quick') shortens the flights and the Monte Carlo (smoke test).
%
%   MATLAB:  matlab -batch "run_all"
%   Octave:  octave --no-gui --eval "run_all"

if nargin < 1
    mode = 'full';
end
quick = strcmpi(mode, 'quick');
root = setup_paths();
outdir = fullfile(root, 'results');
if ~exist(outdir, 'dir')
    mkdir(outdir);
end
if exist('OCTAVE_VERSION', 'builtin') && isempty(getenv('DISPLAY'))
    warning('off', 'Octave:gnuplot-graphics');
    graphics_toolkit('gnuplot');
end

P = default_params();
T_obs = 60;
amps = [0 5 10 15 20 30 45 60 90];
periods = [6 12 24];
if quick
    P.sim.T = 40;
    P.flow.outage = [28 36];
    P.mc.runs = 1;
    T_obs = 30;
    amps = [0 10 45];
    periods = 12;
end
S = scenario_list();
ns = numel(S);
names = cellfun(@(s) s.name, S, 'UniformOutput', false);
t_start = tic;

fprintf('[1/4] Closed-loop flights (seed %d)\n', P.sim.seed);
runs = cell(1, ns);
for i = 1:ns
    runs{i} = run_scenario(P, S{i});
    m = runs{i}.metrics;
    fprintf('  %-32s track %.2f m | b_a err %.3f | wind err %.3f | drift %.2f m\n', ...
        names{i}, m.track_rmse_xy, m.ba_err, m.wind_err, m.outage_drift);
end

fprintf('[2/4] Observability and covariance analysis\n');
obs = cell(1, ns);
for i = 1:ns
    obs{i} = observability_information(P, S{i}.yaw, T_obs);
    fprintf('  %-32s sigma b_a %.4f | sigma wind %.3f | lambda_min %.3g\n', ...
        names{i}, obs{i}.sig_ba, obs{i}.sig_w, obs{i}.lambda_min);
end
sweep.amp_deg = amps;
sweep.periods = periods;
sweep.hover_period = 12;
sweep.sig_ba = zeros(numel(amps), numel(periods));
sweep.lambda_hover = zeros(numel(amps), 1);
P_hover = P;
P_hover.traj.size = 0;
for a = 1:numel(amps)
    for j = 1:numel(periods)
        pol = struct('type', 'sinusoid', 'psi0', 0, 'amp', amps(a)*pi/180, 'period', periods(j));
        o = observability_information(P, pol, T_obs);
        sweep.sig_ba(a, j) = o.sig_ba;
    end
    pol = struct('type', 'sinusoid', 'psi0', 0, 'amp', amps(a)*pi/180, 'period', sweep.hover_period);
    o = observability_information(P_hover, pol, T_obs);
    sweep.lambda_hover(a) = o.lambda_min;
end

fprintf('[3/4] Monte Carlo (%d runs per policy and wind condition)\n', P.mc.runs);
tables = struct('title', {}, 'mc', {});
tables(1).title = 'Mean wind + Dryden turbulence';
tables(1).mc = monte_carlo(P, S, P.mc.runs);
P_calm = P;
P_calm.wind.turbulence = false;
tables(2).title = 'Mean wind only (no turbulence)';
tables(2).mc = monte_carlo(P_calm, S, P.mc.runs);

fprintf('[4/4] Figures and summary\n');
files = plot_results(runs, P, outdir);
files = [files, plot_observability(obs, names, sweep, outdir)];
write_summary(fullfile(outdir, 'summary.md'), fullfile(outdir, 'summary.csv'), tables, obs, names, P);
save(fullfile(outdir, 'results.mat'), 'P', 'sweep', 'tables', 'obs', 'names');
for f = 1:numel(files)
    fprintf('  wrote %s\n', files{f});
end
fprintf('  wrote %s\n', fullfile(outdir, 'summary.md'));
fprintf('Done in %.1f s.\n', toc(t_start));
end
