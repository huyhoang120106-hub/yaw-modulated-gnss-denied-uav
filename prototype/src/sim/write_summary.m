function write_summary(path_md, path_csv, tables, obs, names, P)
%WRITE_SUMMARY Markdown and CSV summary of the Monte Carlo and covariance results.
%   tables is a struct array with fields title and mc (MONTE_CARLO output).

fields = {'track_rmse_xy', 'nav_err_final', 'outage_drift', 'ba_err', 'wind_err', 'att_err_deg'};
heads = {'track RMSE xy [m]', 'final nav error [m]', 'outage drift [m]', ...
    'b_a error [m/s^2]', 'wind error [m/s]', 'tilt error [deg]'};
fmt = {'%.2f', '%.2f', '%.2f', '%.3f', '%.3f', '%.3f'};

fid = fopen(path_md, 'w');
fprintf(fid, '# Results summary\n\n');
fprintf(fid, 'Flight %g s, optical-flow outage %s s, mean wind %g m/s.\n', ...
    P.sim.T, mat2str(P.flow.outage), P.wind.mean_speed);
fprintf(fid, 'Errors are RMS over the 20 s before the outage unless noted; values are mean +/- std over Monte Carlo runs.\n\n');
for t = 1:numel(tables)
    mc = tables(t).mc;
    fprintf(fid, '## %s (%d runs)\n\n', tables(t).title, numel(mc.metrics{1}));
    fprintf(fid, '| yaw policy | %s |\n', strjoin(heads, ' | '));
    fprintf(fid, '|---|%s\n', repmat('---|', 1, numel(heads)));
    for i = 1:numel(mc.names)
        cells = cell(1, numel(fields));
        for f = 1:numel(fields)
            v = [mc.metrics{i}.(fields{f})];
            cells{f} = sprintf([fmt{f} ' +/- ' fmt{f}], mean(v), std(v));
        end
        fprintf(fid, '| %s | %s |\n', mc.names{i}, strjoin(cells, ' | '));
    end
    fprintf(fid, '\n');
end

fprintf(fid, '## Covariance analysis along the figure-eight (60 s, flow available)\n\n');
fprintf(fid, '| yaw policy | sigma b_a [m/s^2] | sigma wind [m/s] | sigma tilt [deg] | lambda_min (noise-free) |\n');
fprintf(fid, '|---|---|---|---|---|\n');
for i = 1:numel(obs)
    fprintf(fid, '| %s | %.4f | %.3f | %.3f | %.3g |\n', names{i}, obs{i}.sig_ba, ...
        obs{i}.sig_w, obs{i}.sig_tilt*180/pi, obs{i}.lambda_min);
end
fclose(fid);

fid = fopen(path_csv, 'w');
fprintf(fid, 'table,policy,run,%s\n', strjoin(fields, ','));
for t = 1:numel(tables)
    mc = tables(t).mc;
    for i = 1:numel(mc.names)
        for r = 1:numel(mc.metrics{i})
            m = mc.metrics{i}(r);
            vals = cellfun(@(f) sprintf('%.6g', m.(f)), fields, 'UniformOutput', false);
            fprintf(fid, '%s,%s,%d,%s\n', tables(t).title, mc.names{i}, r, strjoin(vals, ','));
        end
    end
end
fclose(fid);
end
