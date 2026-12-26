function R = b1g_ident()
%B1G_IDENT Stage B1g part 1 (analysis/staged/B1g_criteria.md): identifiability of the mixed
%   drag law before t_loss. On the P2 dev wind parameters of seeds 92101-92150 (as CHECK_A1B),
%   the B_g model (mixed law at T_med, Lg prior) is run through the pre-loss phase; reported:
%   posterior / prior std of delta D1, delta D2 per axis and corr(delta D1_i, delta D2_i).
%   Smoke gate: Lg in the loop on seeds 92151-92155 (T_med, moderate), finite L*, delta D
%   estimates at t_loss within 3 sigma of the truth deviation for >= 80 % of the components.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
p = wpn_sk8px4(p, w, c, 'WORST');
share = [0.80; 0.75];       % SOURCE: B2a D5 medians (criteria)
Vref = 10;                  % [m/s] SOURCE: B2a D5 speed
T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
R = struct();
for cls = {'light', 'moderate'}
    F = dir(fullfile(root, 'results', 'p2', ['main_' cls{1} '_*.mat']));
    Q = [];
    for i = 1:numel(F)
        L = load(fullfile(F(i).folder, F(i).name));
        r = L.r;
        if r.infeasible
            continue;
        end
        if strcmp(cls{1}, 'moderate')
            wb = r.params.wbar;
            sg = r.params.sigma_u;
        else
            wb = r.params.w_mean;
            day = r.params.wind_source.file(end - 19:end - 10);
            sg = T{4}(strcmp(T{1}, day));
        end
        P = mixed_params(a1b_params(p, c, n, 5, wb, sg), share, Vref);
        M = a1b_model(P, false);
        X = a1c_prior(P);
        X0 = X;
        for k = 1:round(P.T_pre/P.dt)
            X = M.Phi*X*M.Phi.' + M.Qd;
            X = upd(X, M.Ha, M.Ra);
            if mod(k, P.gnss_every) == 0
                X = upd(X, M.Hg, M.Rg);
            end
        end
        ix = [18 19 M.iD2];
        sd = sqrt(diag(X(ix, ix)));
        s0 = sqrt(diag(X0(ix, ix)));
        C = X(ix, ix)./(sd*sd.');
        Q(end + 1, :) = [(sd./s0).', C(1, 3), C(2, 4)]; %#ok<AGROW>
    end
    R.(cls{1}) = Q;
    m = median(Q, 1);
    fprintf(['%s (%d seeds): posterior/prior std  dD1 x %.2f y %.2f | dD2 x %.2f y %.2f | ' ...
        'corr(dD1, dD2) x %.2f y %.2f\n'], cls{1}, size(Q, 1), m);
end
% smoke gate
cfg = struct('shadow_only', true, 'return_mode', 'none', 'oracles', false, 'T_cal', 40, 'shadow', true, ...
    'shadow_control', true, 'e0_drag', true, 'mixed_filter', true, 'truth_share', share);
p2_run(1, 1, 'b1g_smoke', 'moderate', 92151:92155, cfg);
z = [];
fin = true;
for sd = 92151:92155
    L = load(fullfile(root, 'results', 'p2', sprintf('b1g_smoke_moderate_%d.mat', sd)));
    if L.r.infeasible
        continue;
    end
    t = L.r.mis.lin_tloss;
    fin = fin && all(isfinite([L.r.mis.S0.L_lin]));
    z = [z; abs(t.dD1 - (t.D1t - t.D1n))./t.sD1; abs(t.dD2 - (t.D2t - t.D2n))./t.sD2]; %#ok<AGROW>
    fprintf(['smoke %d: L_lin %s m | dD1 est %s truth %s (sd %s) | dD2 est %s truth %s (sd %s)\n'], sd, ...
        mat2str(round([L.r.mis.S0.L_lin])), mat2str(t.dD1.', 3), mat2str((t.D1t - t.D1n).', 3), ...
        mat2str(t.sD1.', 2), mat2str(t.dD2.', 3), mat2str((t.D2t - t.D2n).', 3), mat2str(t.sD2.', 2));
end
R.smoke_frac = mean(z <= 3);
R.smoke_ok = fin && R.smoke_frac >= 0.8;
fprintf('smoke: finite %d, within 3 sigma %.2f of %d components -> %s\n', fin, R.smoke_frac, numel(z), pf(R.smoke_ok));
save(fullfile(root, 'results', 'b1g_ident.mat'), 'R', '-v7');
end

function P = mixed_params(P, share, Vref)
% Mixed law at the CB magnitude (T_med truth) with the Lg prior (criteria).
Mg = diag(P.D2);
P.mixed = true;
P.D1 = diag(share.*Mg*Vref);
P.D2 = diag((1 - share).*Mg);
P.sD1 = 0.25*diag(P.D1);    % RANGE: criteria (Lg prior)
P.sD2 = 0.55*diag(P.D2);    % RANGE: criteria (Lg prior)
end

function X = upd(X, H, Rm)
K = X*H.'/(H*X*H.' + Rm);
I = eye(size(X, 1));
X = (I - K*H)*X*(I - K*H).' + K*Rm*K.';
X = (X + X.')/2;
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
