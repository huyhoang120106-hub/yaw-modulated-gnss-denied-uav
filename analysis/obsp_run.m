function R = obsp_run(out_file, part, nparts)
%OBSP_RUN Stage OBS-P (analysis/staged/env/OBSP_criteria.md): posterior CRB of the horizontal position
%   over the ENV branch (S0 of OBSK_TRAJ: the ENV pre-loss path, then straight North at 5 m/s, heading
%   held, for 300 s), for the truth model of BND_F / BND_H with the ENV settings (OBSP_PARAMS).
%   R = OBSP_RUN(out_file, part, nparts): the jobs (mean wind speed, direction) part:nparts:end.
%   Per job: the nominal and the Jacobians at the largest t_loss, re-used for the others; A(wg, wg)
%   set per sigma_u (as OBSK_RUN). The outage filter keeps its GNSS-phase information on the wind
%   rate and the magnetometer error (opt.keep_wd, opt.mag_cal: the ENV truth has a constant mean and
%   no magnetometer disturbance).
%   R.cases(i): cell, dir, t_loss, dwdt, P_ph (2 x 2 x numel(g.t_out), N / E position after the loss),
%   trim_res, k_copy.
if nargin < 1 || isempty(out_file)
    out_file = fullfile('results', 'obsp', 'obsp.mat');
end
if nargin < 2
    part = 1;
    nparts = 1;
end
[b0, p, g] = obsp_params();
I = bnd_index();
[~, r_w] = mil_low_altitude(p.wind.altitude, p.wind.mil);
ws = unique([g.cells.w]);
J = zeros(0, 2);
for iw = 1:numel(ws)
    nd = numel(g.w_dir);
    if ws(iw) == 0
        nd = 1;                     % no mean wind: the direction does not matter
    end
    for id = 1:nd
        J(end + 1, :) = [iw, id]; %#ok<AGROW>
    end
end
R.cases = struct('cell', {}, 'dir', {}, 't_loss', {}, 'dwdt', {}, 'P_ph', {}, 'trim_res', {}, 'k_copy', {});
cs = struct('tr_fun', @obsk_traj, 'T_exc', g.T_exc, 'exc', 'none');
for j = part:nparts:size(J, 1)
    w = ws(J(j, 1));
    chi = g.w_dir(J(j, 2));
    wv = w*[cos(chi); sin(chi); 0];
    Va = max(norm(b0.V*[1; 0; 0] - wv), p.wind.V_min);
    pre = [];
    for it = numel(g.t_loss):-1:1
        b = b0;
        b.t_loss = g.t_loss(it);
        b.w_mean = wv;
        m = bnd_model_params(p, b);
        t0 = tic;
        nom = bnd_nominal(p, b, cs, m);
        lin = bnd_linearize(nom, m, b, trunc(pre, numel(nom.t)));
        if isempty(pre)
            pre = lin;
        end
        fprintf('wind %g m/s dir %3.0f deg t_loss %3d: nominal + Jacobians %.0f s (copied %d of %d)\n', ...
            w, chi*180/pi, b.t_loss, toc(t0), lin.k_copy, numel(nom.t));
        for ic = find([g.cells.w] == w)
            s = g.cells(ic).sigma;
            bs = b;
            bs.gust_sigma = [s; s; s*r_w];
            bs.gust_tau = [g.L; g.L; p.wind.altitude]/Va;
            ls = lin;
            for q = 1:3
                ls.A(I.e.wg(q), I.e.wg(q), :) = -1/bs.gust_tau(q);
            end
            for iw2 = 1:numel(g.dwdt)
                opt = bnd_opt(bs, 'dwdt', g.dwdt(iw2), 'keep_wd', true, 'mag_cal', true);
                r = bnd_pcrb(ls, nom, bs, opt);
                k = r.k_loss + round(g.t_out/b.dt);
                R.cases(end + 1) = struct('cell', g.cells(ic).name, 'dir', chi, 't_loss', b.t_loss, ...
                    'dwdt', g.dwdt(iw2), 'P_ph', r.P_ph(:, :, k), 'trim_res', nom.trim_res, ...
                    'k_copy', lin.k_copy);
            end
        end
    end
end
R.params = struct('b', b0, 'g', g);
d = fileparts(out_file);
if ~isempty(d) && ~exist(d, 'dir')
    mkdir(d);
end
save(out_file, 'R', '-v7');
end

function q = trunc(pre, N)
% Leading N points of an earlier linearisation (as OBSK_RUN).
q = [];
if isempty(pre)
    return;
end
N = min(N, numel(pre.t));
q.x = pre.x(:, 1:N);
q.T = pre.T(1:N);
q.omega = pre.omega(:, 1:N);
q.A = pre.A(:, :, 1:N);
q.H = pre.H(:, :, 1:N);
end
