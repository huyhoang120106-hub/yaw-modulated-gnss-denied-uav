function txt = wpr_diag_gust(seeds, md_file)
%WPR_DIAG_GUST Source of the E0 inconsistency at t_loss (logged only, no decision).
%   txt = WPR_DIAG_GUST(seeds, md_file): WPR_SIMULATE up to t_loss (GNSS phase
%   only) in three truths: the WP-R truth; no gust (truth gust sigma 1 mm/s);
%   ideal IMU geometry (scale factors and cross-axis zero) with the gust. Per
%   case, medians over the seeds of the E0 accelerometer-bias residual at
%   t_loss (and its ratio to sqrt(tr P_ba)), the drag-scale error and the
%   mean-wind error at t_loss. The estimator model is unchanged in every case.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
p0 = params_default();
w = wpr_params(p0);
ix = wpr_index();
cases = {'WP-R truth', 'no gust', 'ideal IMU geometry, gust'};
L = {'E0 at t_loss (GNSS phase only), medians over the seeds. Logged diagnostic, no decision.', ''};
L{end+1} = '| truth | b_a residual [m/s^2] | / sqrt(tr P_ba) | max abs kd error | mean-wind error [m/s] |';
L{end+1} = '|---|---|---|---|---|';
for c = 1:numel(cases)
    p = p0;
    p.proto2d.t_end = p.outage.t_loss;
    if c == 2
        p.proto2d.gust.sigma = 1e-3;
    elseif c == 3
        p.imu.acc.scale_bound = 0;
        p.imu.acc.cross_axis_bound = 0;
        p.imu.gyro.scale_bound = 0;
        p.imu.gyro.cross_axis_bound = 0;
    end
    v = zeros(numel(seeds), 4);
    for i = 1:numel(seeds)
        D = wpr_simulate(p, w, seeds(i));
        e = D.e0.x(:, end) - D.xt(:, end);
        v(i, :) = [norm(e(ix.ba)), norm(e(ix.ba))/sqrt(sum(D.e0.Pd(ix.ba, end))), ...
            max(abs(e(ix.kd))), norm(e(ix.wbar))];
    end
    m = median(v, 1);
    L{end+1} = sprintf('| %s | %.3f | %.1f | %.2f | %.2f |', cases{c}, m); %#ok<AGROW>
end
L{end+1} = sprintf('Seeds: %s.', sprintf('%d ', seeds));
txt = strjoin(L, sprintf('\n'));
if nargin >= 2 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
