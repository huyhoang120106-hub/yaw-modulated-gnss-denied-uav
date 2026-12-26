% TEST_E3O_V5 Stage C0 on the v5 base (analysis/staged/env/C0_criteria.md Section 7; user 2026-12-22 "Lam muc tran 3D"): the 3D oracle flyers e2oi5 (O-init) and e2of5 (O-full),
%   built from e2cm5, and the tag 'c0d' of CHECKS/S5_CHECK. The oracle block itself (E3O_*) is tested in TEST_E3O_ORACLE; here: that it sits on the strapdown base correctly.
%   1  configuration: e2oi5 / e2of5 = e2cm5 + kind e3o + fc.oracle, the same oracle settings as e2oi3 / e2of3; the build is e2cm5's
%   2  isolation: e2cm5, e0cm5 and the *5 competitors refuse the truth argument; without it e2oi5 / e2of5 equal e2cm5 bit for bit, with fixes and in an outage
%   3  the strapdown prediction runs in the oracle flyer: a step equals E5X_STEP bit for bit and differs from the drag prediction (planted: em.strapdown removed)
%   4  O-init reads once at the first missed fix, errors <= 1e-6, nothing after; O-full holds the truth wind on every outage step
%   5  a held known state: 20 s of outage with the exact accelerometer of a steady flight: the O-init position error stays <= 1 cm (no hidden offset in what is written)
%   6  three real short missions (TEST ONLY settings): the oracles equal e2cm5 until the entry, read once, are labelled; O-full wrote every outage step
%   7  tag c0d: 834 expected flights, header, oracle columns of the three flights, a real flyer has oracle_present 0; planted: a file with a second read shows it
% Seed: 92834 (dev block 92801-92850, mechanics only, no result). Every %% section runs alone (bug L14): flights and shared variables are in the preamble.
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
ix = e3x_index();
sh = numel(ix.nq) - numel(ix.th);
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);   % TEST ONLY: hover sample
sens = struct('t', dt, 'k', 1, 'gyro', [0.01; -0.02; 0.03], 'acc', [0.4; -0.3; -p.g], 'head', 0.01, 'zb', [], 'zg', [], 'zv', []);   % TEST ONLY sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
orc = c0_test_helper('orc', mp.pl);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5), 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...      % TEST ONLY: as test_e3o_oracle section 6
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
seed = 92834;
names = {'e2cm5', 'e2oi5', 'e2of5'};
Rr = cell(1, 3);
rr = cell(1, 3);
tdir = tempname();
mkdir(tdir);
for i = 1:3
    Rr{i} = p3n_mission(struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg), seed, names{i});
    r = p3n_result(Rr{i}, names{i});
    rr{i} = r;
    save(fullfile(tdir, sprintf('c0d_%s_%d.mat', names{i}, seed)), 'r', '-v7');
end

%% 1 configuration
f5 = p3n_flyers('e2cm5', pw, p3);
nm5 = {'e2oi5', 'e2of5'};
nm3 = {'e2oi3', 'e2of3'};
for i = 1:2
    a = p3n_flyers(nm5{i}, pw, p3);
    b = p3n_flyers(nm3{i}, pw, p3);
    assert(strcmp(a.kind, 'e3o') && strcmp(a.name, nm5{i}) && a.strap && a.vel && ~isfield(b, 'strap'));
    assert(isequal(rmfield(a, {'kind', 'name', 'oracle'}), rmfield(f5, {'kind', 'name'})), '%s is not e2cm5 elsewhere', nm5{i});
    assert(a.oracle.gust_now && ~b.oracle.gust_now && isequal(rmfield(a.oracle, 'gust_now'), rmfield(b.oracle, 'gust_now')), 'the other oracle settings are those of %s', nm3{i});
    Fa = mk(nm5{i});
    Fb = mk('e2cm5');
    assert(isequaln(Fa.em, Fb.em) && isequal(Fa.x, Fb.x) && isequal(Fa.P, Fb.P) && isequaln(Fa.post, Fb.post), '%s is not built as e2cm5', nm5{i});
end
a = p3n_flyers('e2oi5', pw, p3);
b = p3n_flyers('e2of5', pw, p3);
assert(~a.oracle.wfull && b.oracle.wfull);
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad) && nval > 20, 'untagged: %s', strjoin(bad, '; '));

%% 2 isolation and equality without the truth
real5 = {'e2cm5', 'e0cm5', 'iaer5', 'iaert5', 'iaer1005', 'iaert1005', 'vb5', 'vbt5'};
for i = 1:numel(real5)
    assert(~isfield(p3n_flyers(real5{i}, pw, p3), 'oracle'));
    id = 'none';
    try
        p3n_flyer_step(mk(real5{i}), sens, orc);
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_flyer_step:orc'), '%s handed an orc: %s', real5{i}, id);
end
Fc = mk('e2cm5');
Fo = mk('e2oi5');
Fw = mk('e2of5');
for k = 1:6*ge
    s = sens;
    s.k = k;
    s.t = k*dt;
    if mod(k, ge) == 0 && k <= 3*ge                      % fixes first, then an outage
        s.zg = [0.1; -0.1; 0.05];
        s.zv = [0.02; 0.01; 0];
    end
    Fc = p3n_flyer_step(Fc, s);
    Fo = p3n_flyer_step(Fo, s, []);
    Fw = p3n_flyer_step(Fw, s, []);
end
assert(isequal(Fc.x, Fo.x) && isequal(Fc.P, Fo.P) && isequal(Fc.x, Fw.x) && isequal(Fc.P, Fw.P) && isequal(Fc.om, Fo.om) && isequaln(Fc.em, Fo.em));
assert(~Fo.o.done && ~Fw.o.done);

%% 3 the strapdown prediction runs in the oracle flyer
F = mk('e2oi5');
[~, em] = e3g_pre(F.post, sens.acc, F.em);                 % the noise awareness the flyer runs before its step
[x1, P1] = e5x_step(F.x, F.P, sens.gyro, sens.acc, sens.head, [], [], [], em);
G = p3n_flyer_step(F, sens, []);
assert(isequal(G.x, x1) && isequal(G.P, P1), 'a step of e2oi5 is E5X_STEP');
H = F;
H.em = rmfield(H.em, 'strapdown');                       % planted: the old drag prediction
H = p3n_flyer_step(H, sens, []);
assert(norm(H.x(ix.nv) - G.x(ix.nv)) > 1e-5, 'the planted drag prediction must differ');

%% 4 the reads
Fo = mk('e2oi5');
Fw = mk('e2of5');
for k = 1:3*ge
    s = sens;
    s.k = k;
    s.t = k*dt;
    ok = orc;
    ok.w = [2 + 0.01*k; -1 + 0.02*k; 0.1*sin(k)];
    Fb = Fo;
    Fo = p3n_flyer_step(Fo, s, ok);
    Fw = p3n_flyer_step(Fw, s, ok);
    if k == ge
        assert(Fo.o.done && Fo.o.n_read == 1 && Fo.o.k_read == ge && max(c0_test_helper('err', Fo, orc)) <= 1e-6 && max(Fo.o.e_read) <= 1e-6);
        tot = [Fo.x(ix.wbar + sh); Fo.x(ix.nwz)] + Fo.x(ix.wg + sh);
        assert(norm(tot - ok.w) <= 1e-12 && norm([Fo.x(ix.wbar + sh); Fo.x(ix.nwz)] - ok.wlp) <= 1e-12, 'O-init: mean slots = low-pass, total = the wind of the instant');
        dg = diag(Fo.P);
        assert(all(abs(dg([ix.wbar, ix.wz, ix.wg]) - Fo.o.par.p_wind) < 1e-12));
        assert(max(c0_test_helper('err', Fb, orc)) > 1, 'before the read the flyer does not hold the truth');
    elseif k > ge
        Fq = p3n_flyer_step(Fb, s, []);
        assert(isequal(Fq.x, Fo.x) && isequal(Fq.P, Fo.P), 'O-init read something after its read');
    end
    if k >= ge
        tot = [Fw.x(ix.wbar + sh); Fw.x(ix.nwz)] + Fw.x(ix.wg + sh);
        assert(norm(tot - ok.w) <= 1e-12, 'O-full wind differs from the truth wind at step %d', k);
    end
end
assert(Fo.o.n_read == 1 && Fo.o.n_future == 0 && Fw.o.n_read == 1 && Fw.o.n_future == 2*ge + 1);

%% 5 a held known state does not drift: steady flight, exact sensors, constant wind, attitude such that the drag balances gravity's horizontal part
Fo = mk('e2oi5');
o5 = orc;
o5.w = [3; 0; 0];
o5.wlp = o5.w;
o5.ba = zeros(3, 1);
o5.bg = zeros(3, 1);
o5.v = [5; 0; 0];                                        % TEST ONLY: 2 m/s of airspeed north
o5.p = [100; 0; -30];
Dr = orc.dm;
th = 0;
for it = 1:50                                            % pitch th with R [fx; 0; fz] + g = 0, fx = drag of the body airspeed along x over the mass
    va = [2*cos(th); 0; 2*sin(th)];
    f = -(Dr.d0 + Dr.D1*va + Dr.D2*(abs(va).*va))/Dr.m;
    th = asin(max(min(f(1)/p.g, 1), -1));
end
o5.q = [cos(th/2); 0; sin(th/2); 0];
R5 = quat2rot_hamilton(o5.q);
acc = R5.'*[0; 0; -p.g];                                 % zero acceleration: the accelerometer reads -R'g
assert(abs(acc(1) - f(1)) < 1e-9, 'the steady state of the test is not steady: %.3g vs %.3g', acc(1), f(1));
pt = o5.p;
for k = 1:ge + round(20/dt)
    s = struct('t', k*dt, 'k', k, 'gyro', zeros(3, 1), 'acc', acc, 'head', 0, 'zb', [], 'zg', [], 'zv', []);
    Fo = p3n_flyer_step(Fo, s, o5);
    if k > ge
        pt = pt + o5.v*dt;
    end
end
ep = norm(Fo.x(ix.np) - pt);
fprintf('test_e3o_v5 5: position error %.2e m after 20 s from the read in a steady flight (wind error %.2e m/s)\n', ep, norm([Fo.x(ix.wbar + sh); Fo.x(ix.nwz)] + Fo.x(ix.wg + sh) - o5.w));
assert(ep <= 0.01, 'the written state is not consistent with the filter model: %.3g m', ep);

%% 6 three real short missions
assert(strcmp(rr{1}.params.mode, 'flyer') && ~isfield(rr{1}, 'oracle') && rr{1}.entered);
te = Rr{1}.events.t_entry;
for i = 2:3
    r = rr{i};
    o = r.oracle;
    assert(strcmp(r.params.mode, 'oracle') && o.done && o.n_read == 1 && r.entered && isequaln(Rr{i}.events, Rr{1}.events));
    assert(o.t_read > te && o.t_read - te <= ge*dt + 1e-9 && max(o.e_read) <= 1e-6 && norm(o.w_read - o.wt_read) <= 1e-12 && norm(o.wt_read - o.wlp_read) > 1e-3);
    n = find(r.env.t + r.t_loss < te - 1e-9);
    assert(numel(n) > 30 && isequaln(r.env.ev(:, n), rr{1}.env.ev(:, n)) && isequaln(r.env.Pp(:, n), rr{1}.env.Pp(:, n)), '%s differs from e2cm5 before the entry', names{i});
    m = find(r.env.t + r.t_loss > o.t_read + 1);
    assert(~isequaln(r.env.ev(:, m), rr{1}.env.ev(:, m)), 'the read had no effect');
    fprintf('test_e3o_v5 6: %s last horizontal error %.3g m (e2cm5 %.3g m)\n', names{i}, norm(r.env.ev(3:4, end)), norm(rr{1}.env.ev(3:4, end)));
end
assert(rr{2}.oracle.n_future == 0 && rr{3}.oracle.n_future == rr{3}.oracle.k_end - rr{3}.oracle.k_read + 1 && rr{3}.oracle.ew_post_max <= 1e-6);

%% 7 the tag c0d of S5_CHECK
fl6 = {'e2cm5', 'iaer1005', 'vb5', 'e0p_def', 'e2oi5', 'e2of5'};
od0 = fullfile(tdir, 'empty');
mkdir(od0);
T0 = s5_check('c0d', od0);
hd = T0(1, :);
assert(size(T0, 1) == 1 + 139*6 && isequal(T0(2:7, strcmp(hd, 'flyer')).', fl6));
assert(isequal(unique(cell2mat(T0(2:end, strcmp(hd, 'seed')))).', sort(v5_seeds())));
T = s5_check('c0d', tdir, '', '', struct('seeds', seed, 'flyers', {names}));
cv = @(name, k) T{k + 1, strcmp(hd, name)};
assert(isequal(T(1, :), hd) && isequal(hd(end - 9:end), {'oracle_present', 'oracle_n_read', 'oracle_t_read', 'oracle_n_future', 'oracle_n_out', 'oracle_e_p', 'oracle_e_v', 'oracle_e_att', 'oracle_dw', 'oracle_ew_post'}));
assert(cv('oracle_present', 1) == 0 && isnan(cv('oracle_n_read', 1)) && strcmp(cv('mode', 1), 'flyer'));
for i = 2:3
    assert(cv('oracle_present', i) == 1 && cv('oracle_n_read', i) == 1 && strcmp(cv('mode', i), 'oracle') && cv('strap_flag', i) == 1 && cv('v3_flag', i) == 1);
    assert(max([cv('oracle_e_p', i), cv('oracle_e_v', i), cv('oracle_e_att', i)]) <= 1e-6 && cv('oracle_dw', i) <= 1e-9 && cv('oracle_t_read', i) > cv('t_entry', i));
end
assert(cv('oracle_n_future', 2) == 0 && cv('oracle_n_future', 3) == cv('oracle_n_out', 3) && cv('oracle_n_out', 3) > 0);
r = rr{2};                                               % planted: a second read is visible in the table
r.oracle.n_read = 2;
od2 = fullfile(tdir, 'planted');
mkdir(od2);
save(fullfile(od2, sprintf('c0d_e2oi5_%d.mat', seed)), 'r', '-v7');
T2 = s5_check('c0d', od2, '', '', struct('seeds', seed, 'flyers', {{'e2oi5'}}));
assert(T2{2, strcmp(hd, 'oracle_n_read')} == 2);
hv = s5_check('v5', od0);
assert(~any(strcmp(hv(1, :), 'oracle_present')) && isequal(hv(1, :), hd(1:end - 10)), 'the v5 header is unchanged, c0d appends the oracle columns');
disp('test_e3o_v5: pass');
