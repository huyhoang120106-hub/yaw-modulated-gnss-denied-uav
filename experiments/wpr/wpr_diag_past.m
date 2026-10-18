function txt = wpr_diag_past(seeds, md_file)
%WPR_DIAG_PAST Why the smoothed past can be worse than the filtered one (logged only).
%   txt = WPR_DIAG_PAST(seeds, md_file): for each seed, WPR_SIMULATE and the RTS
%   smoother (E1) over the whole outage; table of the filtered and smoothed
%   errors of position, ground velocity, mean wind, drag scale and
%   accelerometer bias every 20 s after t_loss. No decision is drawn from it.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
p = params_default();
w = wpr_params(p);
L = {'Filtered (f) vs RTS-smoothed (s) errors over the outage, smoother run at t_loss + 120 s. Logged diagnostic, no decision.', ''};
L{end+1} = '| seed | t after t_loss [s] | position f / s [m] | velocity f / s [m/s] | mean wind f / s [m/s] | kd f / s (x, y) | b_a f / s [m/s^2] |';
L{end+1} = '|---|---|---|---|---|---|---|';
for sd = seeds(:).'
    D = wpr_simulate(p, w, sd);
    n = D.nk - D.k_loss + 1;
    Xs = wpr_rts(D.e0.Xf, D.e0.Xp, D.e0.Pf, D.e0.Pp, D.gyro(:, D.k_loss + 1:end), D.em, n);
    g = 1:D.n_log:n;
    jl = D.k_loss/D.n_log + 1 + (0:numel(g) - 1);
    ef = D.e0.Xf(:, g) - D.xt(:, jl);
    es = Xs(:, g) - D.xt(:, jl);
    for t = 0:20:w.t_eval(end)
        j = t/w.log_dt + 1;
        L{end+1} = sprintf('| %d | %d | %.1f / %.1f | %.2f / %.2f | %.2f / %.2f | %+.2f %+.2f / %+.2f %+.2f | %.3f / %.3f |', ...
            sd, t, norm(ef(1:2, j)), norm(es(1:2, j)), norm(ef(3:4, j)), norm(es(3:4, j)), ...
            norm(ef(13:14, j)), norm(es(13:14, j)), ef(22:23, j), es(22:23, j), norm(ef(8:9, j)), norm(es(8:9, j))); %#ok<AGROW>
    end
end
txt = strjoin(L, sprintf('\n'));
if nargin >= 2 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
