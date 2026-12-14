function R = obsk_run(out_file, part, nparts)
%OBSK_RUN Stage OBS-K (analysis/staged/env/OBSK_criteria.md): posterior CRB at t_loss of the drag
%   scale k_d, the mean wind and the accelerometer bias for the ENV pre-loss flight (S0), with a yaw
%   sweep (S1) or a speed modulation (S2) in the last g.T_exc s before t_loss.
%   R = OBSK_RUN(out_file, part, nparts): the wind directions g.w_dir(part:nparts:end) (default all);
%   the result is saved to out_file (merge the parts with OBSK_SUMMARY).
%   Per wind direction: the nominal and the Jacobians of S0 at the largest t_loss; every other
%   (case, t_loss) re-uses its leading identical points (BND_LINEARIZE). The gust time constant
%   enters the Jacobian only as A(wg, wg) = -1 / tau_g, which is set per case (sigma_u); sigma_u
%   and the wind-rate std enter only the process noise and the prior (BND_QC).
%   R.cases(i): dir, sigma_u, t_loss, dwdt, case, and at t_loss (P after the GNSS phase):
%     P_kd (2 x 2, k_d x, y), P_wm (2 x 2, N, E), P_ba (2 x 2, x, y), P_sel (6 x 6 of [kd; wm; ba]),
%     feas (acc, bank, trim_res); R.gram(i): the structural Gramian of the excitation window.
if nargin < 1 || isempty(out_file)
    out_file = fullfile('results', 'obsk', 'obsk.mat');
end
if nargin < 2
    part = 1;
    nparts = 1;
end
[b0, p, g] = obsk_params();
I = bnd_index();
idir = part:nparts:numel(g.w_dir);
R.cases = struct('dir', {}, 'sigma_u', {}, 't_loss', {}, 'dwdt', {}, 'case', {}, 'P_kd', {}, ...
    'P_wm', {}, 'P_ba', {}, 'P_sel', {}, 'feas', {}, 'k_copy', {});
R.gram = struct('dir', {}, 't_loss', {}, 'case', {}, 'sep_kd', {}, 'rank', {}, 'n', {});
sel = [I.e.kd(1:2), I.e.wm(1:2), I.e.ba(1:2)];
[~, r_w] = mil_low_altitude(p.wind.altitude, p.wind.mil);
for id = idir
    chi = g.w_dir(id);
    wv = g.w_speed*[cos(chi); sin(chi); 0];
    Va = max(norm(b0.V*[1; 0; 0] - wv), p.wind.V_min);
    pre = [];
    for it = numel(g.t_loss):-1:1                 % largest t_loss first: S0 there is the template
        for ic = 1:numel(g.cases)
            b = b0;
            b.t_loss = g.t_loss(it);
            b.w_mean = wv;
            m = bnd_model_params(p, b);
            cs = case_struct(g, g.cases{ic});
            t0 = tic;
            nom = bnd_nominal(p, b, cs, m);
            lin = bnd_linearize(nom, m, b, trunc(pre, numel(nom.t)));
            if isempty(pre)
                pre = lin;
            end
            fprintf('dir %3.0f deg  t_loss %3d  %s: nominal + Jacobians %.0f s (copied %d of %d points)\n', ...
                chi*180/pi, b.t_loss, g.cases{ic}, toc(t0), lin.k_copy, numel(nom.t));
            feas = struct('acc', nom.tr.feas.acc, 'bank', max(nom.bank(nom.tr.win)), 'trim_res', nom.trim_res);
            gr = obsk_gramian(lin, b, b.t_loss - g.T_exc, b.t_loss);
            R.gram(end + 1) = struct('dir', chi, 't_loss', b.t_loss, 'case', g.cases{ic}, ...
                'sep_kd', gr.sep_kd, 'rank', gr.rank, 'n', gr.n);
            for is = 1:numel(g.sigma_u)
                s = g.sigma_u(is);
                bs = b;
                bs.gust_sigma = [s; s; s*r_w];
                bs.gust_tau = [g.L; g.L; p.wind.altitude]/Va;
                ls = lin;
                for j = 1:3
                    ls.A(I.e.wg(j), I.e.wg(j), :) = -1/bs.gust_tau(j);
                end
                for iw = 1:numel(g.dwdt)
                    opt = bnd_opt(bs, 'dwdt', g.dwdt(iw));
                    r = bnd_pcrb(ls, nom, bs, opt);
                    P = r.P_loss;
                    R.cases(end + 1) = struct('dir', chi, 'sigma_u', s, 't_loss', b.t_loss, ...
                        'dwdt', g.dwdt(iw), 'case', g.cases{ic}, 'P_kd', P(sel(1:2), sel(1:2)), ...
                        'P_wm', P(sel(3:4), sel(3:4)), 'P_ba', P(sel(5:6), sel(5:6)), ...
                        'P_sel', P(sel, sel), 'feas', feas, 'k_copy', lin.k_copy);
                end
            end
        end
    end
end
R.params = struct('b', b0, 'g', g);
R.part = part;
R.nparts = nparts;
d = fileparts(out_file);
if ~isempty(d) && ~exist(d, 'dir')
    mkdir(d);
end
save(out_file, 'R', '-v7');
end

function cs = case_struct(g, name)
% Excitation of an OBS-K case (OBSK_TRAJ).
cs = struct('tr_fun', @obsk_traj, 'T_exc', g.T_exc, 'exc', 'none', 'amp', g.sweep_amp, ...
    'rate', g.sweep_rate, 'dV', g.speed_dV, 'T', g.speed_T, 'ramp', g.speed_ramp);
switch name
    case 'S0'
    case 'S1'
        cs.exc = 'yaw';
    case 'S2'
        cs.exc = 'speed';
    otherwise
        error('obsk_run:case', 'Unknown case ''%s''.', name);
end
end

function q = trunc(pre, N)
% Leading N points of an earlier linearisation, in the form BND_LINEARIZE compares.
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
