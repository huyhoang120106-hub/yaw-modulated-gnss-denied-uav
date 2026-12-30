function diag_l31_replay(file, tmax, outcsv, te_override)
% L31 diagnosis (analysis/staged/env/L31_diag.md): replays the flyer's own sensor stream of the last outage (the final pass) through the repo's unchanged estimator
% step with one term of the filter changed at a time, 1 Hz rows: t after the entry, own P blocks, r95, true error (read from the flight log AFTER the flight).
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
addpath(fullfile(root, 'analysis', 'diag_l31', 'shadow'), '-begin');
Z = load(file);
r = Z.r; o = Z.rec{end};
F0 = o.F0; sn = o.sens;
dt = sn{2}.t - sn{1}.t; ix = F0.em.ix; k_loss = round(r.t_loss/dt); nlog = 200;
te = r.events.t_entry;
if nargin > 3
    te = te_override;       % TEST of the replay on a first-outage record
end
e = r.env; j = 1;
[~, nm] = fileparts(file);
vars = {'base', 'i_p', 'i_v', 'i_th', 'i_ba', 'i_bg', 'i_wbar', 'i_wg', 'i_beta', 'i_kd', 'i_all', ...
    'q_v', 'q_gyro', 'q_ba', 'q_bg', 'q_acc', 'q_beta', 'q_sig', 'q_q', 'q_all', 'nom', 'norw'};
if strcmp(F0.kind, 'e3p')
    vars = {'base'};
end
fid = fopen(outcsv, 'a');
for iv = 1:numel(vars)
    F = F0;
    vn = vars{iv};
    emv = F.em;
    if strncmp(vn, 'i_', 2) && ~strcmp(vn, 'i_all')
        bl = ix.(vn(3:end));
        F.P(bl, :) = 0; F.P(:, bl) = 0;
    end
    switch vn
        case 'i_all'
            F.P(:) = 0;
        case 'q_v'
            F.em.q_v = 0;
        case 'q_gyro'
            F.em.gyro_nd = 0;
        case 'q_ba'
            F.em.q_ba = 0;
        case 'q_bg'
            F.em.q_bg = 0;
        case 'q_acc'
            F.em.acc_nd = 0;
        case 'q_beta'
            F.em.beta_sig = 0*F.em.beta_sig;
        case 'q_sig'
            F.em.sig_h = 0; F.em.sig_v = 0;
        case 'q_q'
            F.em.q_wbar = 0;
        case 'q_all'
            F.em.q_v = 0; F.em.gyro_nd = 0; F.em.q_ba = 0; F.em.q_bg = 0; F.em.acc_nd = 0; F.em.beta_sig = 0*F.em.beta_sig;
            F.em.sig_h = 0; F.em.sig_v = 0; F.em.q_wbar = 0;
        case 'nom'
            F.em.sig_h = F.em0.sig_h; F.em.tau_h = F.em0.tau_h; F.em.q_wbar = F.em0.q_wbar;
        case 'norw'
            po = F.post; g = po.g; gl = g;
            if isfield(g, 'v3_shape') && g.v3_shape && ~isnan(po.v3_Tw)
                gl.v3_Tw = po.v3_Tw;
            end
            law = e2_wind_law_v3(po.e2_t, po.e2_W, gl, zeros(1, numel(po.e2_t)));
            if ~isempty(law)
                F.em.sig_h = max(law.sig, g.sig_floor); F.em.tau_h = law.T;
                F.em.q_wbar = max(law.q, g.e2_qfloor);
            end
    end
    if strcmp(F0.kind, 'e3p')
        emsig = NaN; emtau = NaN; emq = NaN;
    else
        emsig = F.em.sig_h; emtau = F.em.tau_h; emq = F.em.q_wbar;
    end
    for i = 1:numel(sn)
        k = sn{i}.k;
        if k*dt - te > tmax
            break;
        end
        F = p3n_flyer_step_orig(F, sn{i}, []);
        if mod(k - k_loss, nlog) == 0 && k*dt >= te - 1
            t = k*dt - te;
            P = F.P;
            Pp = P(ix.p(1:2), ix.p(1:2));
            lam = sort(eig(Pp), 'descend');
            tl = k*dt - r.t_loss; [dm, kk] = min(abs(e.t - tl));
            ev = NaN(2, 1); dd = NaN; en = NaN;
            if dm < 0.6
                ev = e.ev(3:4, kk); dd = e.d(kk); en = norm(ev);
            end
            if strcmp(F0.kind, 'e3p')
                pv = NaN; pw = NaN; pg = NaN;
            else
                pv = trace(P(ix.v(1:2), ix.v(1:2))); pw = trace(P(ix.wbar(1:2), ix.wbar(1:2))); pg = trace(P(ix.wg(1:2), ix.wg(1:2)));
            end
            nees = NaN;
            if all(isfinite(ev)) && all(lam > 0)
                nees = ev.'*(Pp\ev);
            end
            fprintf(fid, '%s,%s,%.2f,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g,%.5g\n', nm, vn, t, sqrt(5.991*lam(1)), lam(1), lam(2), en, dd, nees, pv, pw, pg, emsig, emtau, emq);
        end
    end
end
fclose(fid);
end
