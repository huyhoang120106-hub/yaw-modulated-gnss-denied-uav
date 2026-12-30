% TEST_P3N_CRC The quadrotor vehicle-model rival of Crocoll on the strapdown base (user 2026-12-24; analysis/staged/env/CRC_criteria.md): E5X_KD_FREE, the flyers crc5, crc5n, crc5x
% and their pooled-wind variants, the tag 'crc'.
%   1  the configurations differ from each other only in the named settings; class tags; wrong variants are refused
%   2  E5X_KD_FREE: exactly the x, y drag scale leaves the consider list; wrong use is refused; no truth is read
%   3  whole flyers: the drag is found from a first value 80 % off, inside the filter's own 3 sigma, and is still estimated in an outage; it stays at 1 exactly while it is a consider state
%   4  crc5x: without the estimated drag it is e0cm5 with the 'schmidt' channel, bit for bit; with it the scale restarts at the fit and moves on
%   5  the tag names 139 x 5 flights and writes the v5 header
% Seeds 92843, 92844 (dev block 92801-92850, mechanics only). No flight. Every section runs alone (L14, L22, L26).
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
crc = {'crc5', 'crc5n', 'crc5n_pool', 'crc5x_pool'};

%% 1 configurations
a = p3n_flyers('crc5', pw, p3);
b = p3n_flyers('crc5n', pw, p3);
assert(strcmp(a.kind, 'e3x') && strcmp(a.path, 'ours') && strcmp(a.em.kd_meas, 'schmidt') && a.vel && a.strap && a.kd_sig0 == 1);
assert(~a.post.noise_adapt && ~a.post.cal && ~a.post.e2 && ~a.post.gust_update);
b2 = b;
b2.post.noise_adapt = false;
b2.name = 'crc5';
assert(b.post.noise_adapt && isequal(b2, a), 'crc5n = crc5 + noise awareness');
x = p3n_flyers('crc5x', pw, p3);
e = p3n_flyers('e0cm5', pw, p3);
assert(x.kd_sig0 == 1 && strcmp(x.em.kd_meas, 'schmidt') && ~x.post.e2_apply && isequal(rmfield(x, {'kd_sig0', 'em', 'name'}), rmfield(e, {'em', 'name'})), 'crc5x = e0cm5 + estimated drag');
for nm = {'crc5n', 'crc5x'}
    f0 = p3n_flyers(nm{1}, pw, p3);
    f1 = p3n_flyers([nm{1} '_pool'], pw, p3);
    assert(isequal(f1.wlaw, p3n_wlaw('pool')) && isequal(rmfield(f1, {'wlaw', 'base', 'name'}), rmfield(f0, 'name')));
end
no = {'crc5_pool', 'crc5n_q05', 'crc5x_med', 'crc5_our', 'crc5n_cm', 'e2cm5_pool'};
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

%% 2 e5x_kd_free: what moves and what does not
G = mk('e0cm5');
em0 = G.em;
em0.kd_meas = 'schmidt';
em = e5x_kd_free(em0, 0.7);
ix = em0.ix;
ik = ix.kd(1:2);
want = em0;
want.ix.consider = [ix.kd(3), ix.Sa, ix.Sg];
want.P0(ik, ik) = 0.7^2*eye(2);
assert(isequaln(em, want));
for i = 1:2
    id = 'none';
    try
        if i == 1
            e5x_kd_free(em, 0.7);
        else
            e5x_kd_free(G.em, 0.7);
        end
    catch err
        id = err.identifier;
    end
    want = {'e5x_kd_free:twice', 'e5x_kd_free:kd_meas'};
    assert(strcmp(id, want{i}), id);
end
txt = fileread(fullfile(root, 'estimator', 'e5x_kd_free.m'));
assert(isempty(regexp(txt, 'x_true|Ss\.|D\.', 'once')), 'e5x_kd_free reads the truth');
for nm = {'e2cm5', 'e0cm5', 'e0cm5_pool', 'iaer1005', 'vb5', 'iaer1005_our'}
    G = mk(nm{1});
    assert(isequal(G.em.ix.consider, ix.consider) && ~isfield(p3n_flyers(nm{1}, pw, p3), 'kd_sig0'), 'no other flyer estimates its drag scale');
end
for nm = crc
    G = mk(nm{1});
    assert(isequal(G.em.ix.consider, em.ix.consider) && max(max(abs(G.P(ik, ik) - eye(2)))) < 1e-12, nm{1});
end

%% 3 the drag is found although the model is far off, and stays where it is while it is a consider state
G = mk('crc5n_pool');
em = G.em;
dt = em.dt;
ik = em.ix.kd(1:2);
sh = numel(em.ix.nq) - numel(em.ix.th);
dm = em.dm;
dm.D1(1:2, 1:2) = 0;
dm.D2(1:2, 1:2) = diag([1.8 1.4])*em.dm.D2(1:2, 1:2);         % TEST ONLY: the truth is 80 % and 40 % off the first value
loss = 80;                                                     % TEST ONLY: start of the outage [s]
Y = crc_test_helper('fly', em, dm, [2; -1; 0], 100, em.gnss_every, 92843);
nl = round(loss/dt);
for nm = {'crc5', 'crc5n_pool', 'e0cm5_pool'}
    G = mk(nm{1});
    kd = zeros(2, size(Y.acc, 2));
    for k = 1:size(Y.acc, 2)
        G = p3n_flyer_step(G, crc_test_helper('sens', Y, k, dt, loss));
        kd(:, k) = G.x(ik + sh);
        if k == nl
            sg = sqrt(diag(G.P(ik, ik)));
        end
    end
    if strcmp(nm{1}, 'e0cm5_pool')
        assert(all(kd(:) == 1), 'a consider state is never updated');
    else
        er = kd(:, nl) - [1.8; 1.4];
        assert(all(abs(er) < 3*sg) && all(abs(er) < 0.2) && all(sg < 0.15), '%s: drag scale %s, sigma %s', nm{1}, mat2str(kd(:, nl).', 4), mat2str(sg.', 3));   % the filter's own 3 sigma and a quarter of the planted 80 %
        assert(any(kd(:, end) ~= kd(:, nl)), '%s: still estimated in the outage', nm{1});
        assert(all(isfinite(G.x)) && norm(G.x(4:6) - Y.v(:, end)) < 1.5 && G.post.n_app == 0 && isempty(G.post.cal), '%s: finite, near the truth, no wind law, no batch fit', nm{1});
    end
end

%% 4 crc5x is e0cm5 with the 'schmidt' channel, bit for bit, once the drag scale is a consider state again; with it estimated the fit restarts it and it moves on
G = mk('crc5x');
dt = G.em.dt;
ik = G.em.ix.kd(1:2);
sh = numel(G.em.ix.nq) - numel(G.em.ix.th);
dm = G.em.dm;
dm.D1(1:2, 1:2) = 0;
dm.D2(1:2, 1:2) = 1.3*G.em.dm.D2(1:2, 1:2);                   % TEST ONLY
Y = crc_test_helper('fly', G.em, dm, [2; -1; 0], 36, G.em.gnss_every, 92844);
fb = mk('e0cm5');
fb.em.kd_meas = 'schmidt';
fa = G;
fa.em.ix.consider = fb.em.ix.consider;
fa.em.P0 = fb.em.P0;
fa.P = fb.P;
fl = {fa, fb, G};
kd = zeros(2, round(36/dt));
for i = 1:3
    fl{i}.post.g.t0 = 2;                                       % TEST ONLY: the post block starts early
    fl{i}.post.g.cal_post = [5 28];                            % TEST ONLY: calibration window [s]
end
for k = 1:round(36/dt)
    s = crc_test_helper('sens', Y, k, dt, 33);
    for i = 1:3
        fl{i} = p3n_flyer_step(fl{i}, s);
    end
    kd(:, k) = fl{3}.x(ik + sh);
end
assert(~isempty(fl{1}.post.cal) && isequaln(fl{1}.x, fl{2}.x) && isequaln(fl{1}.P, fl{2}.P) && isequaln(fl{1}.em, fl{2}.em));
kr = find(all(kd == 1, 1), 1, 'last');
assert(fl{3}.post.cal.ok && kr*dt > 28 - dt && kr*dt < 29 && any(kd(:, round(20/dt)) ~= 1) && any(kd(:, end) ~= 1), 'estimated before the fit, restarted by it, estimated after it (%.2f s)', kr*dt);

%% 5 tag
tdir = tempname();
mkdir(tdir);
T5 = s5_check('v5', tdir);
T = s5_check('crc', tdir);
assert(size(T, 1) == 1 + 139*5 && isequal(T(1, :), T5(1, :)) && isequal(T(2:6, 3).', [{'e2cm5'}, crc]));
if exist('OCTAVE_VERSION', 'builtin')
    confirm_recursive_rmdir(false, 'local');
end
rmdir(tdir, 's');
disp('test_p3n_crc: ALL PASS');
