function txt = wpg_diag_cstate(seeds, md_file)
%WPG_DIAG_CSTATE Which estimator states carry the E0 bias at t_loss (logged only).
%   txt = WPG_DIAG_CSTATE(seeds, md_file): WPR_SIMULATE up to t_loss (GNSS phase
%   only) for the cases below; medians over the seeds of E0's accelerometer-bias
%   residual (and in sigma), max kd error, mean-wind error and the error of the
%   gyro cross-axis states c (and in sigma). Pre-criterion diagnostic cited in
%   analysis/decision_criterion_wpg.md; no decision is drawn from it.
%   "exact models": estimator gust and drag parameters equal to the truth (kd
%   fixed); "ideal IMU": scale factors and cross-axis zero in the truth.
%   s, c "free" keep the WP-R priors; "fixed": prior std 1e-9 (held at 0).
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
p0 = params_default();
w0 = wpr_params(p0);
ix = wpr_index();
C = struct('name', {}, 'ideal', {}, 'exact', {}, 'gust', {}, 'fix_s', {}, 'fix_c', {}, 'kd_free', {});
C(end+1) = struct('name', 'S1 ideal IMU, exact models, s and c free', 'ideal', 1, 'exact', 1, 'gust', 1, 'fix_s', 0, 'fix_c', 0, 'kd_free', 0);
C(end+1) = struct('name', 'S2 ideal IMU, exact models, s and c fixed', 'ideal', 1, 'exact', 1, 'gust', 1, 'fix_s', 1, 'fix_c', 1, 'kd_free', 0);
C(end+1) = struct('name', 'S5 WP-R truth and models, s fixed, c free', 'ideal', 0, 'exact', 0, 'gust', 1, 'fix_s', 1, 'fix_c', 0, 'kd_free', 1);
C(end+1) = struct('name', 'S6 WP-R truth and models, no gust', 'ideal', 0, 'exact', 0, 'gust', 0, 'fix_s', 0, 'fix_c', 0, 'kd_free', 1);
C(end+1) = struct('name', 'R ideal IMU, s and c fixed, gust model +/-20%, exact drag, kd free', 'ideal', 1, 'exact', 2, 'gust', 1, 'fix_s', 1, 'fix_c', 1, 'kd_free', 1);
L = {'E0 at t_loss (GNSS phase only), medians over the seeds. Logged diagnostic, no decision.', ''};
L{end+1} = '| case | b_a residual [m/s^2] (sigma) | max abs kd error | mean-wind error [m/s] | c error (sigma) |';
L{end+1} = '|---|---|---|---|---|';
for i = 1:numel(C)
    c = C(i);
    p = p0;
    p.proto2d.t_end = p.outage.t_loss;
    if c.ideal
        p.imu.acc.scale_bound = 0;
        p.imu.acc.cross_axis_bound = 0;
        p.imu.gyro.scale_bound = 0;
        p.imu.gyro.cross_axis_bound = 0;
    end
    if c.exact >= 1
        p.drag.est_rel_error = 0;
    end
    if c.exact == 1
        p.proto2d.est.gust_rel_error = 0;
    end
    if ~c.gust
        p.proto2d.gust.sigma = 1e-3;
    end
    w = wpr_params(p);
    w.est.sig0_s = w0.est.sig0_s;
    w.est.sig0_c = w0.est.sig0_c;
    w.est.sig0_kd = max(w.est.sig0_kd, 1e-9);
    if c.kd_free
        w.est.sig0_kd = w0.est.sig0_kd;
    end
    if c.fix_s
        w.est.sig0_s = 1e-9;
    end
    if c.fix_c
        w.est.sig0_c = 1e-9;
    end
    v = zeros(numel(seeds), 6);
    for j = 1:numel(seeds)
        D = wpr_simulate(p, w, seeds(j));
        e = D.e0.x(:, end) - D.xt(:, end);
        sd = sqrt(D.e0.Pd(:, end));
        v(j, :) = [norm(e(ix.ba)), norm(e(ix.ba))/norm(sd(ix.ba)), max(abs(e(ix.kd))), ...
            norm(e(ix.wbar)), norm(e(ix.c)), norm(e(ix.c))/norm(sd(ix.c))];
    end
    m = median(v, 1);
    cs = sprintf('%.4f (%.1f)', m(5), m(6));
    if c.fix_c
        cs = 'fixed';
    end
    L{end+1} = sprintf('| %s | %.3f (%.1f) | %.2f | %.2f | %s |', c.name, m(1:4), cs); %#ok<AGROW>
end
L{end+1} = sprintf('Seeds: %s.', sprintf('%d ', seeds));
txt = strjoin(L, sprintf('\n'));
if nargin >= 2 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
