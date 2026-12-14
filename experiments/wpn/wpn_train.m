function M = wpn_train(idx, out)
%WPN_TRAIN Train the WP-N network, choose the DOB bandwidth, and set the bounds and noises.
%   M = WPN_TRAIN() reads results/wpn_data_{train,val}_part*.mat (WPN_DATA) and writes
%   results/wpn_net.mat with M: net, n_params, bound (99.9th percentile of |target|,
%   training), hist, omega_d (DOB bandwidth of least RMS error against the target on the
%   training samples) and its RMS per bandwidth, R_N and R_D (second moment of the wind
%   error of the NN and DOB wind estimates on the validation samples after t_loss, 1 Hz),
%   and the offline metrics on the validation samples (criterion).
%   M = WPN_TRAIN(idx, out) (WP-N diagnostic): only the feature rows idx of the 11 logged
%   features, written to results/<out>.mat; M.idx records them.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
n = wpn_params(p);
if nargin < 1
    idx = 1:n.nn.n_feat;
    out = 'wpn_net';
end
tr = load_runs(root, 'train');
va = load_runs(root, 'val');
[X, Y, it] = wpn_dataset(tr, n, p.g, idx);
[Xv, Yv, iv] = wpn_dataset(va, n, p.g, idx);
fprintf('training samples %d (%d flights), validation %d (%d flights)\n', size(X, 2), numel(tr), size(Xv, 2), numel(va));
t0 = tic;
[net, hist] = wpn_nn_train(X, Y, Xv, Yv, n.nn);
fprintf('trained: %d parameters, best epoch %d of %d, val loss %.4f, %.0f s\n', hist.n_params, ...
    hist.best_epoch, numel(hist.val), min(hist.val), toc(t0));
if hist.n_params >= n.nn.max_params
    error('wpn_train:size', 'Network has %d parameters (limit %d).', hist.n_params, n.nn.max_params);
end
M.net = net;
M.idx = idx;
M.hist = hist;
M.n_params = hist.n_params;
a = sort(sqrt(sum(Y.^2, 1)));
M.bound = a(max(1, ceil(n.nn.bound_pct/100*numel(a))));
% DOB bandwidth on the training samples
M.dob_rms = zeros(1, numel(n.dob_omega));
for k = 1:numel(n.dob_omega)
    e = squeeze(it.dob_ctrl(:, k, :)) - it.y_world;
    M.dob_rms(k) = sqrt(mean(e(:).^2));
end
[~, kb] = min(M.dob_rms);
M.omega_d = n.dob_omega(kb);
% offline accuracy on the validation samples (all, and after t_loss)
Yh = wpn_nn_forward(net, Xv);
bn = sqrt(sum(Yh.^2, 1));
Yh = Yh.*min(1, M.bound./max(bn, eps));
M.val.rms = sqrt(mean((Yh(:) - Yv(:)).^2));
M.val.r2 = 1 - sum((Yh(:) - Yv(:)).^2)/sum((Yv(:) - mean(Yv(:))).^2);
po = iv.post;
M.val.rms_post = sqrt(mean(reshape((Yh(:, po) - Yv(:, po)).^2, [], 1)));
M.val.r2_post = 1 - sum(reshape((Yh(:, po) - Yv(:, po)).^2, [], 1))/sum(reshape((Yv(:, po) - mean(Yv(:, po), 2)).^2, [], 1));
ed = squeeze(iv.dob_ctrl(:, kb, :)) - iv.y_world;
M.val.dob_rms = sqrt(mean(ed(:).^2));
M.val.dob_rms_post = sqrt(mean(reshape(ed(:, po), [], 1).^2));
% wind estimates of the NN and of the DOB, after t_loss, 1 Hz
sel = find(po & mod(iv.j, n.nn.rate) == 0);
eN = zeros(2, numel(sel));
eD = zeros(2, numel(sel));
for i = 1:numel(sel)
    c = sel(i);
    dm = struct('d0', zeros(2, 1), 'D1', zeros(2), 'D2', iv.D2_est(:, :, c)*diag(iv.kd_hat(:, c)));
    R = rot2d(iv.psi_hat(c));
    v = iv.v_hat(:, c);
    fw = p2d_drag(R.'*v, dm) - p.uav.m*p.g*Yh(:, c);
    eN(:, i) = v - R*p2d_drag_inverse(fw, dm, 5) - iv.w_true(:, c);
    % DOB: its drag acceleration a = a_own - g * dob_ctrl (N-E)
    a_own = R*p2d_drag(R.'*v, dm)/p.uav.m;
    ad = a_own - p.g*iv.dob_now(:, kb, c);
    eD(:, i) = v - R*p2d_drag_inverse(p.uav.m*(R.'*ad), dm, 5) - iv.w_true(:, c);
end
M.R_N = eN*eN.'/size(eN, 2);
M.R_D = eD*eD.'/size(eD, 2);
M.val.wind_rms_N = sqrt(mean(eN(:).^2));
M.val.wind_rms_D = sqrt(mean(eD(:).^2));
M.n_val_wind = numel(sel);
fprintf('bound %.3f rad; DOB omega %.1f rad/s (RMS %s); val RMS %.4f (R^2 %.3f), post %.4f (R^2 %.3f); DOB val RMS %.4f\n', ...
    M.bound, M.omega_d, mat2str(M.dob_rms, 3), M.val.rms, M.val.r2, M.val.rms_post, M.val.r2_post, M.val.dob_rms);
fprintf('wind RMS after t_loss: NN %.2f m/s, DOB %.2f m/s (%d samples)\n', M.val.wind_rms_N, M.val.wind_rms_D, M.n_val_wind);
save(fullfile(root, 'results', [out '.mat']), 'M', '-v7');
end

function runs = load_runs(root, set)
% All parts of one data set, ordered by seed.
fs = dir(fullfile(root, 'results', sprintf('wpn_data_%s_part*.mat', set)));
runs = struct([]);
for i = 1:numel(fs)
    L = load(fullfile(fs(i).folder, fs(i).name));
    if isempty(runs)
        runs = L.runs;
    else
        runs = [runs, L.runs]; %#ok<AGROW>
    end
end
[~, o] = sort([runs.seed]);
runs = runs(o);
end
