% TEST_P3N_LEARN E2 v5 with a shorter learning window of its wind law (user 2026-12-26; analysis/staged/env/LEARN_criteria.md): the flyers e2cm5_l060, _l120, _l300.
%   1  each differs from e2cm5 in the window alone; other names are refused; class tags
%   2  whole flyers: bit for bit e2cm5 until the first law update later than the window, then the law comes from the samples of the window only; after the loss it is frozen
% Seed 92845 (dev block 92801-92850, mechanics only). No flight. Every section runs alone (L14, L22, L26).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);     % TEST ONLY: hover sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
wins = [60 120 300];

%% 1 configurations
e = p3n_flyers('e2cm5', pw, p3);
assert(~isfield(e.post, 'e2_win'), 'e2cm5 keeps the window of E1G_PARAMS');
G = mk('e2cm5');
assert(G.post.g.e2_win == 900);
for w = wins
    nm = sprintf('e2cm5_l%03d', w);
    f = p3n_flyers(nm, pw, p3);
    assert(strcmp(f.name, nm) && f.post.e2_win == w);
    f.post = rmfield(f.post, 'e2_win');
    f.name = e.name;
    assert(isequal(f, e), '%s differs from e2cm5 in more than the window', nm);
    H = mk(nm);
    assert(H.post.g.e2_win == w);
    H.post.g.e2_win = 900;
    assert(isequaln(H.post, G.post) && isequaln(H.em, G.em) && isequaln(H.x, G.x) && isequaln(H.P, G.P), '%s: the built flyer', nm);
end
no = {'e2cm5_l030', 'e2cm5_l900', 'e0cm5_l060', 'iaer1005_l060', 'crc5x_l120', 'e2cm5_l60', 'e2cm5_l060_v05x'};
for i = 1:numel(no)
    id = 'none';
    try
        p3n_flyers(no{i}, pw, p3);
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_flyers:name'), '%s: %s', no{i}, id);
end
bad = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));

%% 2 the window acts, and only from the moment it is full
% Section 1 shows that the built flyers differ in e2_win alone, so both are taken from one common flight until 48 s, before any window is full.
fork = 48;                          % TEST ONLY: [s] end of the common part (the first law needs 33 samples: 3 lags with 30 pairs)
loss = 78;                          % TEST ONLY: [s] start of the outage
T = 82;                             % TEST ONLY: [s] flight
G = mk('e2cm5');
H = mk('e2cm5_l060');
win = H.post.g.e2_win;
dt = G.em.dt;
Y = crc_test_helper('fly', G.em, G.em.dm, [2; -1; 0], T, G.em.gnss_every, 92845);
n = size(Y.acc, 2);
G.post.g.cal_post = [];             % TEST ONLY: no calibration window in this short flight
G.post.g.t0 = 5;                    % TEST ONLY: [s] the samples start early
kf = round(fork/dt);
for k = 1:kf
    G = p3n_flyer_step(G, crc_test_helper('sens', Y, k, dt, loss));
end
assert(G.post.n_id > 0 && G.post.e2_t(1) < 15, 'laws were identified before the fork, from the start of the flight on');
H = G;
H.post.g.e2_win = win;
F = {G, H};
X = {zeros(numel(G.x), n), zeros(numel(G.x), n)};
Lw = {NaN(3, n), NaN(3, n)};        % law after every step: sig, T, q
nu = repmat(G.post.n_id, 2, n);
age = zeros(2, n);                  % [s] age of the oldest sample kept
for i = 1:2
    for k = kf + 1:n
        F{i} = p3n_flyer_step(F{i}, crc_test_helper('sens', Y, k, dt, loss));
        X{i}(:, k) = F{i}.x;
        E = F{i}.post;
        nu(i, k) = E.n_id;
        Lw{i}(:, k) = [E.e2_law.sig; E.e2_law.T; E.e2_law.q];
        age(i, k) = k*dt - E.e2_t(1);
    end
end
d = find(any(X{2} ~= X{1}, 1), 1);
assert(~isempty(d) && d*dt > win && d*dt < loss, 'e2cm5_l060 equals e2cm5 bit for bit until its window is full (first difference at %.1f s)', d*dt);
up = find([false, diff(nu(2, :)) > 0]);
assert(any(up*dt > win) && all(age(2, up) <= win + 1), 'the law uses samples older than the window');
assert(max(age(1, :)) > win + 5, 'e2cm5 keeps them');
kl = round((loss + 1)/dt);
assert(any(Lw{2}(:, kl) ~= Lw{1}(:, kl)), 'another law at the loss');
for i = 1:2
    assert(isequaln(Lw{i}(:, kl), Lw{i}(:, n)) && nu(i, kl) == nu(i, n), 'the law is frozen in the outage');
    assert(all(isfinite(F{i}.x)) && F{i}.post.n_app > 0, 'finite, law applied');
end
disp('test_p3n_learn: all sections passed');
