function [X, Y, info] = wpn_dataset(runs, n, g, idx)
%WPN_DATASET Network inputs and targets of WP-N flights (WPN_DATA runs).
%   [X, Y, info] = WPN_DATASET(runs, n, g): for each sample j with a full window, the input
%   X(:, i) = the n_win feature samples ending at j (stacked) and the target
%   Y(:, i) = R(psi_hat_j)' (th_cmd(j + 1) - th0(j + 1)), the wind-induced control of the
%   next interval in the heading frame (criterion). info (per column): run, j, post
%   (after t_loss), y_world (N-E target), v_hat, kd_hat, psi_hat, w_true at j, the DOB
%   wind-induced control -(dob - a_own)/g at j+1 for each bandwidth (2 x n_omega; against
%   the target) and at j (dob_now; for the DOB wind at j), and D2_est of the run.
%   idx (optional): rows of the 11 logged features to use (default all).
nw = round(n.nn.window*n.nn.rate);
if nargin < 4
    idx = 1:n.nn.n_feat;
end
nf = numel(idx);
N = 0;
for r = 1:numel(runs)
    N = N + size(runs(r).log.feat, 2) - nw;
end
no = numel(n.dob_omega);
X = zeros(nf*nw, N);
Y = zeros(2, N);
info = struct('run', zeros(1, N), 'j', zeros(1, N), 'post', false(1, N), 'y_world', zeros(2, N), ...
    'v_hat', zeros(2, N), 'kd_hat', zeros(2, N), 'psi_hat', zeros(1, N), 'w_true', zeros(2, N), ...
    'dob_ctrl', zeros(2, no, N), 'dob_now', zeros(2, no, N), 'D2_est', zeros(2, 2, N));
i = 0;
for r = 1:numel(runs)
    L = runs(r).log;
    ns = size(L.feat, 2);
    for j = nw:ns - 1
        i = i + 1;
        X(:, i) = reshape(L.feat(idx, j - nw + 1:j), [], 1);
        yw = L.th_cmd(:, j + 1) - runs(r).th0(:, j + 1);
        Y(:, i) = rot2d(L.psi_hat(j)).'*yw;
        info.run(i) = r;
        info.j(i) = j;
        info.post(i) = L.post(j);
        info.y_world(:, i) = yw;
        info.v_hat(:, i) = L.v_hat(:, j);
        info.kd_hat(:, i) = L.kd_hat(:, j);
        info.psi_hat(i) = L.psi_hat(j);
        info.w_true(:, i) = L.w_true(:, j);
        info.dob_ctrl(:, :, i) = -(L.dob(:, :, j + 1) - L.a_own(:, j + 1))/g;
        info.dob_now(:, :, i) = -(L.dob(:, :, j) - L.a_own(:, j))/g;
        info.D2_est(:, :, i) = runs(r).params.D2_est;
    end
end
end
