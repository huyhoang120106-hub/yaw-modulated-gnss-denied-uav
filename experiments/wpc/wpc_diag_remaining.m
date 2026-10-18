function txt = wpc_diag_remaining(seeds, md_file, cases)
%WPC_DIAG_REMAINING What still biases b_a at t_loss in A1 (logged only, no decision).
%   txt = WPC_DIAG_REMAINING(seeds, md_file): GNSS phase only (run ends at
%   t_loss), A1 (WPC_ESTIMATORS) in five truths/models: the WP-R ones; ideal IMU
%   geometry in the truth; exact drag (estimator D2 = truth); exact gust model;
%   no gust; then A1 with the gyro z scale s also held (prior std 1e-9) in the
%   WP-R truth and with ideal IMU geometry. cases (optional) selects rows
%   (default all). Medians over the seeds of A1's b_a residual at t_loss,
%   absolute and in sigma.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpc'));
p0 = params_default();
w0 = wpr_params(p0);
c = wpc_params(p0, w0);
ix = wpr_index();
names = {'WP-R truth and models', 'ideal IMU geometry (truth)', 'exact drag (estimator D2 = truth)', ...
    'exact gust model (estimator sigma, tau = truth)', 'no gust', ...
    'A1 with s held, WP-R truth and models', 'A1 with s held, ideal IMU geometry (truth)'};
if nargin < 3 || isempty(cases)
    cases = 1:numel(names);
end
L = {'A1 at t_loss (GNSS phase only), medians over the seeds. Logged diagnostic, no decision.', ''};
L{end+1} = '| case | b_a residual [m/s^2] | b_a residual [sigma] |';
L{end+1} = '|---|---|---|';
for i = cases(:).'
    p = p0;
    p.proto2d.t_end = p.outage.t_loss;
    switch i
        case {2, 7}
            p.imu.acc.scale_bound = 0;
            p.imu.acc.cross_axis_bound = 0;
            p.imu.gyro.scale_bound = 0;
            p.imu.gyro.cross_axis_bound = 0;
        case 3
            p.drag.est_rel_error = 0;
        case 4
            p.proto2d.est.gust_rel_error = 0;
        case 5
            p.proto2d.gust.sigma = 1e-3;
    end
    w = wpr_params(p);
    w.est = w0.est;                 % estimator priors as WP-R (s, c, kd)
    if i == 3
        w.est.sig0_kd = 1e-9;       % kd known: truth D2 = estimator D2
    end
    if i >= 6
        w.est.sig0_s = 1e-9;        % s held at 0
    end
    v = zeros(numel(seeds), 2);
    for j = 1:numel(seeds)
        D = wpr_simulate(p, w, seeds(j));
        E = wpc_estimators(D, p, w, c);
        d = E.A1.x(ix.ba, end) - D.xt(ix.ba, end);
        v(j, :) = [norm(d), norm(d)/sqrt(sum(E.A1.Pd(ix.ba, end)))];
    end
    m = median(v, 1);
    L{end+1} = sprintf('| %s | %.3f | %.1f |', names{i}, m); %#ok<AGROW>
end
L{end+1} = sprintf('Seeds: %s.', sprintf('%d ', seeds));
txt = strjoin(L, sprintf('\n'));
if nargin >= 2 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
