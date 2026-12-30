% TEST_E2_APPLY Stage RN revision 4 (analysis/staged/env/RN_criteria.md): the ablation switch g.e2_apply of E1G_POST.
% The same input run twice: with e2_apply true (E2) the law is identified and sets the filter's gust state and
% mean-wind random walk; with e2_apply false (ablation e0cm) the same law is identified (logged, used by the drag
% calibration) but the filter's process noise stays as it was (E0's nominal).
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default(); ww = wpr_params(p); g = e1g_params(p, ww);
g.t0 = 1; g.T_min = 2; g.T_upd = 1; g.cal = false; g.gust_update = true;
g.e2 = true; g.e2_obs = false;
rs = rand_stream(11);
dtf = 0.005; ge = 40; nk = round(120/dtf); k_loss = nk + 1;
wm = cumsum(0.05*sqrt(dtf)*stream_randn(rs, 2, nk), 2) + [4; -1];   % mean wind: a random walk
a = exp(-dtf/6); wgst = zeros(2, nk);
for j = 2:nk
    wgst(:, j) = a*wgst(:, j - 1) + 0.8*sqrt(1 - a^2)*stream_randn(rs, 2, 1);
end
Qd0 = 1e-6*eye(23);
Phi0 = eye(23);
L = cell(1, 2); Q = cell(1, 2); S = zeros(1, 2);
ap = [true false];
for r = 1:2
    gr = g; gr.e2_apply = ap(r);
    E = struct('g', gr, 'oc', struct('Qd', Qd0, 'Phi0', Phi0), 'sv', [0; 0], 'sb', [0; 0], 'ns', 0, 'as', [0; 0], ...
        'nb', 0, 'kf', NaN, 'uf', [NaN; NaN], 'T', zeros(1, 0), 'U', zeros(2, 0), 'A', zeros(2, 0), 's', NaN, ...
        'abst', false, 'tu', -Inf, 'e2_t', zeros(1, 0), 'e2_W', zeros(2, 0), 'e2_tl', -Inf, 'e2_F', zeros(2, 0), ...
        'e2_U', zeros(2, 0), 'e2_P', zeros(1, 0), 'e2_law', [], 'em', struct('gust_a', NaN, 'gust_tau', NaN));
    xs = zeros(23, 1);
    xs(3:4) = [6; 0.5];
    for kk = 1:nk
        xs(13:14) = wm(:, kk);
        xs(15:16) = wgst(:, kk);
        zv = [NaN; NaN];
        if mod(kk, ge) == 0
            zv = xs(3:4);
        end
        E = e1g_post(E, xs, [0; 0], zv, kk, k_loss, ge, dtf, 10);
    end
    L{r} = E.e2_law; Q{r} = E.oc.Qd; S(r) = E.s;
end
assert(~isempty(L{1}) && ~isempty(L{2}), 'test_e2_apply: the law must be identified in both runs');
assert(isequal(L{1}, L{2}), 'test_e2_apply: the same input must give the same law');
[~, s_g] = gauss_markov_coeffs(dtf, L{1}.T, max(L{1}.sig, g.sig_floor));
assert(norm(Q{1}(15:16, 15:16) - s_g^2*eye(2)) < 1e-12, 'test_e2_apply: E2 must set the gust state from its law');
assert(isequal(Q{2}, Qd0) && isnan(S(2)), 'test_e2_apply: e2_apply false must leave the filter''s process noise as it was');
fprintf('test_e2_apply: pass (law sig %.2f T %.1f q %.3f)\n', L{1}.sig, L{1}.T, L{1}.q);
