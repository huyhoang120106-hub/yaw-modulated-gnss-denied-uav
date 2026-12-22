% TEST_E3O_REPAIR The repaired oracles (analysis/staged/env/C0_criteria.md Section 9): e2oxoff5, e2oxw25, e2oxw35 and the tag 'c0e' of S5_CHECK.
%   1  configuration: each is e2oi5 plus exactly one field; e2oi5 has neither; the build is e2cm5's
%   2  until the read each equals e2oi5 bit for bit; at the read the state and P are e2oi5's; after it e2oxoff5 ignores the horizontal accelerometer as a drag measurement and
%      e2oxw25 / e2oxw35 carry the wind noise x 2 / x 3; each differs from e2oi5
%   3  the tag names 139 x 4 flights with the header of c0d
% No flight. Every section runs alone (L14, L22, L26).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
dt = 1/pw.imu.rate;
ge = round(pw.imu.rate/p3.gnss.rate);
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);   % TEST ONLY: hover sample
sens = struct('t', dt, 'k', 1, 'gyro', [0.01; -0.02; 0.03], 'acc', [0.4; -0.3; -p.g], 'head', 0.01, 'zb', [], 'zg', [], 'zv', []);   % TEST ONLY sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
orc = c0_test_helper('orc', mp.pl);
nn = {'e2oxoff5', 'e2oxw25', 'e2oxw35'};
fld = {'r_drag', 'w_scale', 'w_scale'};
val = [1e6, 2, 3];

%% 1 configuration
a = p3n_flyers('e2oi5', pw, p3);
assert(~isfield(a.oracle, 'r_drag') && ~isfield(a.oracle, 'w_scale'));
Fb = mk('e2cm5');
for i = 1:3
    b = p3n_flyers(nn{i}, pw, p3);
    assert(b.oracle.(fld{i}) == val(i) && isequal(rmfield(b.oracle, fld{i}), a.oracle), nn{i});
    assert(isequal(rmfield(b, {'name', 'oracle'}), rmfield(a, {'name', 'oracle'})), nn{i});
    Fa = mk(nn{i});
    assert(isequaln(Fa.em, Fb.em) && isequal(Fa.x, Fb.x) && isequal(Fa.P, Fb.P), nn{i});
end

%% 2 the read and the outage
for i = 1:3
    F = mk(nn{i});
    G = mk('e2oi5');
    for k = 1:3*ge
        s = sens;
        s.k = k;
        s.t = k*dt;
        F = p3n_flyer_step(F, s, orc);
        G = p3n_flyer_step(G, s, orc);
        if k <= ge
            assert(isequal(F.x, G.x) && isequal(F.P, G.P), '%s differs from e2oi5 at step %d, before or at the read', nn{i}, k);
        end
    end
    assert(F.o.n_read == 1 && G.o.n_read == 1 && F.o.n_future == 0 && ~isequal(F.P, G.P), nn{i});
    if i == 1
        assert(isequal(F.em.sig_h, G.em.sig_h) && all(F.em.R_acc(:) == 1e6) && all(F.em.R_acc0(:) == 1e6));
    else
        assert(abs(F.em.sig_h/G.em.sig_h - val(i)) < 1e-12 && abs(F.em.q_wbar/G.em.q_wbar - val(i)) < 1e-12 && isequal(F.em.R_acc0, G.em.R_acc0));
    end
end
F = mk('e2oxoff5');                                     % two different horizontal accelerometer samples as a measurement only: the wind states must not follow them
ix = e3x_index();
sh = numel(ix.nq) - numel(ix.th);
for k = 1:3*ge
    s = sens;
    s.k = k;
    s.t = k*dt;
    F = p3n_flyer_step(F, s, orc);
end
tot = [F.x(ix.wbar + sh); F.x(ix.nwz)] + F.x(ix.wg + sh);
assert(norm(tot(1:2) - orc.w(1:2)) < 0.05, 'the wind follows the drag measurement although it is off: %.3f m/s', norm(tot(1:2) - orc.w(1:2)));

%% 3 the tag
tdir = tempname();
mkdir(tdir);
T = s5_check('c0e', tdir);
T0 = s5_check('c0d', tdir);
assert(size(T, 1) == 1 + 139*4 && isequal(T(1, :), T0(1, :)) && isequal(T(2:5, 3).', {'e2cm5', 'e2oxoff5', 'e2oxw25', 'e2oxw35'}));
if exist('OCTAVE_VERSION', 'builtin')
    confirm_recursive_rmdir(false, 'local');
end
rmdir(tdir, 's');
disp('test_e3o_repair: ALL PASS');
