function res = tws_run(p, out_file, case_idx, parts)
%TWS_RUN Tilt-wind separation analysis (analysis/tilt_wind_sep.md).
%   res = TWS_RUN(p, out_file, case_idx, parts), p = params_default().
%   case_idx (default all) selects entries of t.cases, so the cases can run in
%   separate processes; parts (default {'lie', 'gramian', 'mod_sweep'})
%   selects the tests (case_idx does not restrict 'mod_sweep');
%   out_file (results/*.mat) is written when given.
%   For every case, wind model and magnetometer set, res.rows(k) holds
%     .lie(d, j)  TWS_LIE at hover for drag model t.lie_drag(d), at wd = 0
%                 (j = 1) and at wd = t.wd0 (j = 2): rank by order, rank, gap
%                 of singular values, null space split by TWS_NULL_SUMMARY;
%     .gram       TWS_GRAMIAN along the manoeuvre (truth drag): null space
%                 (eigenvalues below t.gram_null_tol times the largest),
%                 eigenvalue gap, the Cramer-Rao bound of tilt (TWS_TILT_BOUND:
%                 about magnetic north, east) over
%                 t.gram_T with the white sensor noise t.noise (no turbulence),
%                 the structural directions (TWS_STRUCTURAL; yaw only without
%                 magnetometer) removed.
%   res.mod_sweep(m): TWS_MOD_SWEEP of t.cases(t.sweep_case) in t.sweep_wind for
%   every magnetometer set m (tilt bound over the a x f grid of the cost table).
%   res.cost: displacement and velocity amplitudes of
%   T(t) = T_trim (1 + a sin(2 pi f t)) at hover: the vertical thrust
%   acceleration is a T_trim cos(tilt)/m = a g, so z = a g/(2 pi f)^2,
%   x = a g tan(tilt)/(2 pi f)^2 (open loop, drag damping neglected); the
%   modulation signal, the airspeed oscillation g a dtheta/(2 pi f) per rad of
%   tilt error; and the tilt resolution that the Phase 2 OU gust leaves to it
%   over t.gram_T, sqrt(G(f)/T)/(g a/(2 pi f)), G the one-sided gust PSD.
t = tws_params(p);
if nargin < 3 || isempty(case_idx)
    case_idx = 1:numel(t.cases);
end
if nargin < 4 || isempty(parts)
    parts = {'lie', 'gramian', 'mod_sweep'};
end
do_lie = any(strcmp(parts, 'lie'));
do_gram = any(strcmp(parts, 'gramian'));
res.params = p;
res.tws = t;
res.created = datestr(now, 'yyyy-mm-dd HH:MM:SS');
res.rows = struct([]);
wd_points = {zeros(3, 1), t.wd0};
for c = case_idx
    cs = t.cases(c);
    for wm = t.wind_models
        for mg = t.sensor_sets
            r = struct('case', cs.name, 'desc', cs.desc, 'wind', wm{1}, 'mag', mg{1}, ...
                'lie', [], 'gram', []);
            fprintf('%s %-5s mag %-5s\n', r.case, r.wind, r.mag);
            if do_lie
                for d = 1:numel(t.lie_drag)
                    pd = with_drag(p, p.analysis.drag(t.lie_drag(d)));
                    for j = 1:numel(wd_points)
                        L = tws_lie(pd, t, cs, wm{1}, mg{1}, wd_points{j});
                        lr = summarise(L.null, L.x0, L.names, t);
                        lr.n = numel(L.names);
                        lr.rank = L.rank;
                        lr.ranks = L.ranks;
                        lr.gap = [L.sv(L.rank), L.sv(min(L.rank + 1, end))*(L.rank < numel(L.sv))]/L.sv(1);
                        r.lie(d, j).drag = p.analysis.drag(t.lie_drag(d)).name;
                        r.lie(d, j).wd = wd_points{j};
                        f = fieldnames(lr);
                        for i = 1:numel(f)
                            r.lie(d, j).(f{i}) = lr.(f{i});
                        end
                        fprintf('   Lie  drag %d wd %d: rank %2d/%d by order %s | null = pos %d + off %d + yaw %d + rest %d | tilt %.0e b_a %.0e wd %.0e\n', ...
                            t.lie_drag(d), j - 1, lr.rank, lr.n, mat2str(L.ranks), lr.n_pos, lr.n_off, ...
                            lr.n_yaw, lr.n_rest, lr.tilt, lr.ba, lr.wd);
                        print_lines(lr.lines);
                    end
                end
            end
            if do_gram
                t0 = tic;
                G = tws_gramian(p, t, cs, wm{1}, mg{1});
                [V, D] = eig(0.5*(G.W + G.W.'));
                [lam, order] = sort(diag(D));
                V = V(:, order);
                small = lam < t.gram_null_tol*lam(end);
                gr = summarise(V(:, small), G.x0, G.names, t);
                gr.n = numel(G.names);
                gr.gap = [max(lam(small))/lam(end), min(lam(~small))/lam(end)];
                gr.eig = lam;
                gr.sigma_tilt = tws_tilt_bound(G, p, t, mg{1});
                gr.G = struct('Ws', G.Ws, 'x0', G.x0, 'names', {G.names}, 'sensors', {G.sensors});
                gr.secs = toc(t0);
                r.gram = gr;
                fprintf('   Gram 24 s      : null %2d/%d = pos %d + off %d + yaw %d + rest %d | tilt %.0e b_a %.0e wd %.0e | gap %.0e..%.0e | CRLB tilt mN %.3g mE %.3g mrad (%.0f s)\n', ...
                    gr.dim, gr.n, gr.n_pos, gr.n_off, gr.n_yaw, gr.n_rest, gr.tilt, gr.ba, gr.wd, gr.gap, ...
                    1e3*gr.sigma_tilt, gr.secs);
                print_lines(gr.lines);
            end
            if isempty(res.rows)
                res.rows = r;
            else
                res.rows(end+1) = r;
            end
        end
    end
end

res.mod_sweep = struct([]);
if any(strcmp(parts, 'mod_sweep'))
    for mg = t.sensor_sets
        S = tws_mod_sweep(p, t, t.cases(t.sweep_case), t.sweep_wind, mg{1});
        if isempty(res.mod_sweep)
            res.mod_sweep = S;
        else
            res.mod_sweep(end+1) = S;
        end
    end
end

hp = obs_hover_point(p);
res.cost.a = t.cost_a(:);
res.cost.f = t.cost_f(:).';
res.cost.tilt = hp.tilt;
W = 2*pi*res.cost.f;
res.cost.z_amp = p.g*res.cost.a./W.^2;
res.cost.vz_amp = p.g*res.cost.a./W;
res.cost.x_amp = p.g*tan(hp.tilt)*res.cost.a./W.^2;
res.cost.signal = p.g*res.cost.a./W;          % [m/s per rad] airspeed oscillation per rad of tilt error
Gf = 4*t.gust_sigma^2*t.gust_tau./(1 + (W*t.gust_tau).^2);
res.cost.gust_amp = sqrt(Gf/t.gram_T);        % [m/s] gust content at f resolved over t.gram_T
res.cost.sigma_tilt_gust = res.cost.gust_amp./res.cost.signal;   % [rad]
if nargin > 1 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
    fprintf('Saved %s\n', out_file);
end
end

function s = summarise(N, x0, names, t)
q = tws_null_summary(N, x0, names, t.null_tol);
s.dim = q.dim;
s.n_pos = q.n_pos;
s.n_off = q.n_off;
s.n_yaw = q.n_yaw;
s.n_rest = size(q.rest, 2);
s.tilt = q.tilt;
s.ba = q.ba;
s.wd = q.wd;
s.lines = q.lines;
end

function print_lines(lines)
for i = 1:numel(lines)
    fprintf('      rest: %s\n', lines{i});
end
end

function p = with_drag(p, d)
p.drag.d0 = d.d0;
p.drag.D1 = d.D1;
p.drag.D2 = d.D2;
end
