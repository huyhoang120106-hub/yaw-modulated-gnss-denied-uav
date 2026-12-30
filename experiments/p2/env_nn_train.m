function out = env_nn_train(law)
%ENV_NN_TRAIN Stage ENV0b (analysis/staged/env/ENV0b_criteria.md): train the hybrid drag residual for
%   truth law 'base' or 'sh08' on the GNSS-phase samples of ENV_NN_JOBS (calm-air flights). Input the
%   still-air body-frame air velocity R_hat' v_hat (2), target the accelerometer residual of E0's
%   physical drag model at it (2); R2_label_filter reports the filter label (E0's own wind) instead. Training seeds
%   92151-92190, validation 92191-92200 (early stopping). Saves results/env/nn_<law>.mat with net,
%   box (input range of the training samples) and the N1 evaluation: R^2 of the network at the true
%   air velocity against the true residual on the validation samples (truth used for evaluation only).
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpn'));
od = fullfile(root, 'results', 'env');
p = params_default();
n = wpn_params(p);
nn = n.nn;
nn.hidden = [16 16];            % [-] CHECK: ENV0b criteria, two tanh layers (354 parameters)
t_min = 60;                     % [s] NUMERIC: samples after the filter has settled (criteria)
[X, Y] = deal(zeros(2, 0));
[Xv, Yv, Yf, Vt, Rt] = deal(zeros(2, 0));
ns = [0 0];
for sd = 92151:92200
    L = dir(fullfile(od, sprintf('nntrain_*_%s_Y0_%d.mat', law, sd)));
    if isempty(L)
        continue;
    end
    Z = load(fullfile(od, L(1).name));
    tr = Z.r.mis.S0(1).env.tr;
    tr = tr(:, tr(1, :) >= t_min);
    if sd <= 92190
        X = [X, tr(6:7, :)]; %#ok<AGROW>
        Y = [Y, tr(8:9, :)]; %#ok<AGROW>
        ns(1) = ns(1) + 1;
    else
        Xv = [Xv, tr(6:7, :)]; %#ok<AGROW>
        Yv = [Yv, tr(8:9, :)]; %#ok<AGROW>
        Yf = [Yf, tr(4:5, :)]; %#ok<AGROW>
        Vt = [Vt, tr(10:11, :)]; %#ok<AGROW>
        Rt = [Rt, tr(12:13, :)]; %#ok<AGROW>
        ns(2) = ns(2) + 1;
    end
end
[net, hist] = wpn_nn_train(X, Y, Xv, Yv, nn);
box = [min(X, [], 2), max(X, [], 2)];
nnb = struct('net', net, 'box', box);
Rh = zeros(size(Rt));
for i = 1:size(Vt, 2)
    Rh(:, i) = env_nn_eval(nnb, Vt(:, i));
end
r2 = @(a, b) 1 - sum(sum((a - b).^2))/sum(sum((b - mean(b, 2)).^2));
out = struct('law', law, 'n_flights', ns, 'n_samples', [size(X, 2), size(Xv, 2)], 'hist', hist, ...
    'R2_nn', r2(Rh, Rt), 'R2_label', r2(Yv, Rt), 'R2_label_filter', r2(Yf, Rt), 'rms_true', sqrt(mean(sum(Rt.^2, 1))), ...
    'rms_err', sqrt(mean(sum((Rh - Rt).^2, 1))), 'box', box);
save(fullfile(od, ['nn_' law '.mat']), 'net', 'box', 'out', '-v7');
fprintf('nn %s: flights %d / %d, samples %d / %d, params %d, best epoch %d, R2_nn %.3f, R2_label %.3f (filter label %.3f), rms true %.4f err %.4f m/s^2\n', ...
    law, ns(1), ns(2), size(X, 2), size(Xv, 2), hist.n_params, hist.best_epoch, out.R2_nn, out.R2_label, ...
    out.R2_label_filter, out.rms_true, out.rms_err);
end
