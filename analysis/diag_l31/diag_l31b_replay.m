function diag_l31b_replay(file, tmax, outcsv, varlist)
% L31b diagnosis (analysis/staged/env/L31b_diag.md) part (d): replays the flyer's own recorded sensor stream of the final outage through the repo's UNCHANGED
% estimator step (e3x_step_v2 via p3n_flyer_step_orig) with one filter setting changed at a time, and writes the TRUE position error of each variant at 1 Hz
% (truth read only from the 1 Hz record of the flight, after the flight; CLAUDE.md rule 5). The flight itself is not changed: it was flown with the original
% estimate, so a variant answers "what would this estimator have said on the same sensor data", not "what would the closed loop have done".
% Row: file, variant, t after the entry [s], error N, error E [m] (estimate - truth), straight-line distance flown from the entry [m], own r95 [m].
% NUMERIC: variants are scale factors on the flyer's own settings (em.sig_h, em.tau_h, em.q_wbar, em.q_v, em.acc_nd); no value is tuned on the result.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
addpath(fullfile(root, 'analysis', 'diag_l31', 'shadow'), '-begin');
Z = load(file);
r = Z.r; o = Z.rec{end}; lg = Z.lg; m = lg.meta;
F0 = o.F0; sn = o.sens;
dt = m.dt; ix = F0.em.ix; te = r.events.t_entry;
ks = cellfun(@(s) s.k, lg.s);
kmap = zeros(1, max(ks) + 1);
kmap(ks) = 1:numel(ks);
pt = cell2mat(cellfun(@(s) s.x(1:3), lg.s, 'UniformOutput', false));
t_s = ks*dt;
k0 = find(t_s <= te, 1, 'last');
[~, nm] = fileparts(file);
vars = {'base', 'sig05', 'sig2', 'sig3', 'q01', 'q10', 'qv05', 'qv2', 'qv4', 'tau05', 'tau2', 'accnd2', 'racc4', 'racc025', 'gyro05', 'noth', 'qv16', 'qv64', 'oatt', 'owind', 'ovel', 'oall'};
if nargin > 3, vars = varlist; end
fid = fopen(outcsv, 'a');
for iv = 1:numel(vars)
    F = F0;
    switch vars{iv}
        case 'sig05', F.em.sig_h = 0.5*F.em.sig_h;
        case 'sig2', F.em.sig_h = 2*F.em.sig_h;
        case 'sig3', F.em.sig_h = 3*F.em.sig_h;
        case 'q01', F.em.q_wbar = 0.1*F.em.q_wbar;
        case 'q10', F.em.q_wbar = 10*F.em.q_wbar;
        case 'qv05', F.em.q_v = 0.5*F.em.q_v;
        case 'qv2', F.em.q_v = 2*F.em.q_v;
        case 'qv4', F.em.q_v = 4*F.em.q_v;
        case 'tau05', F.em.tau_h = 0.5*F.em.tau_h;
        case 'tau2', F.em.tau_h = 2*F.em.tau_h;
        case 'accnd2', F.em.acc_nd = 2*F.em.acc_nd;
        case 'racc4', F.em.R_acc0 = 4*F.em.R_acc0;         % the horizontal accelerometer (the drag-force measurement) weighted less
        case 'racc025', F.em.R_acc0 = 0.25*F.em.R_acc0;
        case 'gyro05', F.em.gyro_nd = 0.5*F.em.gyro_nd;
        case 'qv16', F.em.q_v = 16*F.em.q_v;
        case 'qv64', F.em.q_v = 64*F.em.q_v;
        case {'oatt', 'owind', 'ovel', 'oall'}
            % ORACLE CEILINGS (not estimators): the state at the outage start is replaced by the truth of the 1 Hz record (last sample at or before the first outage step):
            % oatt the attitude, owind the mean wind (true wind averaged over the 20 samples before) with zero gust state, ovel the velocity. They bound what a better
            % attitude / wind / velocity at the entry could give; the truth is read here only to build the hypothetical, after the flight (CLAUDE.md rule 5).
            j0 = find(ks <= sn{1}.k, 1, 'last');
            xs = lg.s{j0}.x(:);
            if any(strcmp(vars{iv}, {'oatt', 'oall'})), F.x(ix.nq) = xs(7:10); end
            if any(strcmp(vars{iv}, {'ovel', 'oall'})), F.x(ix.nv) = xs(4:6); end
            if any(strcmp(vars{iv}, {'owind', 'oall'}))
                jj = max(1, j0 - 19):j0;
                wm = zeros(2, 1);
                for q = jj
                    wq = lg.s{q}.wtot(:);
                    wm = wm + wq(1:2)/numel(jj);
                end
                F.x(ix.wbar + 1) = wm; F.x(ix.wg + 1) = zeros(3, 1);
            end
        case 'noth', F.em.diag_noth = true;               % the horizontal accelerometer no longer corrects the tilt (shadow/e3x_meas.m)
    end
    for i = 1:numel(sn)
        k = sn{i}.k;
        if k*dt - te > tmax, break; end
        F = p3n_flyer_step_orig(F, sn{i}, []);
        if k <= numel(kmap) - 1 && kmap(k) > 0 && k*dt >= te - 1
            j = kmap(k);
            ph = F.x(ix.np);
            er = ph(1:2) - pt(1:2, j);
            dd = norm(pt(1:2, j) - pt(1:2, k0));
            lam = max(eig(F.P(ix.p(1:2), ix.p(1:2))));
            fprintf(fid, '%s,%s,%.2f,%.5g,%.5g,%.5g,%.5g\n', nm, vars{iv}, k*dt - te, er(1), er(2), dd, sqrt(5.991*lam));
        end
    end
end
fclose(fid);
end
