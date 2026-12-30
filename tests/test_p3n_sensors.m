% TEST_P3N_SENSORS Stage S5, ticket T-S (analysis/staged/env/S5_tickets.md, S5_design.md Section 3):
% S5's added draws on the stream seed + 700000 (B3 draws unchanged), the 3-axis real vibration, the GNSS
% velocity, the zone rule, the tdb2a truth drag in 3D. No flight: seeds 1-3 (draw identity) and the dev
% block 92801-92850 (S5 unit and mechanics checks only, analysis/decisions.md "2026-12-13 — Dev seed block 92801–92850 registered").
% Runs with RUNTESTS and with RUN in Octave. Sections are independent: shared setup is above the first %%.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);

%% 1 B3 draws are identical to p3_draw_run (seeds 1, 2, 3)
for seed = 1:3
    D0 = p3_draw_run(pw, p3, seed, 5);
    D1 = p3n_draw_run(pw, p3, n3, seed, 5);
    fn = fieldnames(D0);
    for i = 1:numel(fn)
        assert(isfield(D1, fn{i}), 'field %s missing', fn{i});
        assert(isequal(D0.(fn{i}), D1.(fn{i})), 'seed %d field %s differs', seed, fn{i});
    end
end

%% 2 the added draws come from rand_stream(seed + 700000) in the order u_td (2), u_gv (1), u_vib (2), Ngv (3 x ng)
seed = 92801;
T = 5;
D1 = p3n_draw_run(pw, p3, n3, seed, T);
ng = floor(T*p3.gnss.rate);
rs = rand_stream(seed + 700000);
u_td = stream_rand(rs, 2, 1);
u_gv = stream_rand(rs, 1, 1);
u_vib = stream_rand(rs, 2, 1);
Ngv = stream_randn(rs, 3, ng);
assert(isequal(D1.u_td, u_td));
assert(isequal(D1.u_gv, u_gv));
assert(isequal(D1.u_vib, u_vib));
assert(isequal(D1.Ngv, Ngv));
assert(isequal(size(D1.Ngv), [3, ng]));
% the stream offset is a parameter: another offset gives other added draws and the same B3 fields
n3b = n3;
n3b.stream_offset = n3.stream_offset + 1;
D2 = p3n_draw_run(pw, p3, n3b, seed, T);
assert(~isequal(D2.u_td, D1.u_td));
assert(isequal(D2.Ngyro, D1.Ngyro) && isequal(D2.t_loss, D1.t_loss));
% the seed + 500000 stream of B3b (u_drag, u_gust, heading noise Nh) as p3_mission draws it
rs2 = rand_stream(seed + 500000);
u_drag = 2*stream_rand(rs2, 3, 1) - 1;
u_gust = 2*stream_rand(rs2, 2, 1) - 1;
Nh = stream_randn(rs2, 1, round(T/(1/pw.imu.rate)));
assert(isequal(D1.u_drag, u_drag) && isequal(D1.u_gust, u_gust) && isequal(D1.Nh, Nh));

%% 3 zone rule on a scripted truth path
seed = 92802;
dt = 1/pw.imu.rate;
D = p3n_draw_run(pw, p3, n3, seed, 40);
D.t_loss = 10;                                   % scripted loss time (test only)
k_loss = round(D.t_loss/dt);
ge = round(pw.imu.rate/p3.gnss.rate);
C = struct('p', pw, 'p3', p3, 'n3', n3, 'mis_on', true, 'vib', []);
[~, Ss] = p3n_sensors([], [], [], 0, D, C);
nk = round(40/dt);
x = zeros(17, 1);
x(7) = 1;
f = [0; 0; -pw.g];
has_zg = false(1, nk);
has_zv = false(1, nk);
xs = zeros(1, nk);
for k = 1:nk
    t = k*dt;
    % along-track position: out 0 -> 30 m at t_loss + 5 s, then back to 0 at 40 s (crossing s_e on the way back)
    if t <= D.t_loss
        x(1) = 3*t;                              % s_e = 3 t_loss = 30 m at k_loss
    elseif t <= D.t_loss + 5
        x(1) = 30 + 2*(t - D.t_loss);
    else
        x(1) = 40 - 2*(t - D.t_loss - 5);
    end
    xs(k) = x(1);
    [sens, Ss] = p3n_sensors(Ss, x, f, k, D, C);
    has_zg(k) = ~isempty(sens.zg);
    has_zv(k) = ~isempty(sens.zv);
end
assert(isequal(has_zg, has_zv), 'position and velocity fixes must go together');
s_e = xs(k_loss);
assert(abs(Ss.s_e - s_e) < 1e-12, 'learned edge is the true x(1) at k_loss');
kk = 1:nk;
epoch = mod(kk, ge) == 0;
% every epoch before k_loss has a fix; none off-epoch
assert(all(has_zg(epoch & kk < k_loss)));
assert(~any(has_zg(~epoch)));
% no fix at k >= k_loss while x(1) >= s_e
assert(~any(has_zg(kk >= k_loss & xs >= s_e)));
% a fix at the first epoch back over the edge (x(1) < s_e, k > k_loss)
back = find(kk > k_loss & xs < s_e & epoch);
assert(~isempty(back));
assert(has_zg(back(1)), 'fix at the first epoch with x(1) < s_e');
assert(all(has_zg(back)));
% mission off: no fix after k_loss whatever x(1)
C0 = C;
C0.mis_on = false;
[~, Ss] = p3n_sensors([], [], [], 0, D, C0);
nfix = 0;
for k = k_loss + 1:nk
    x(1) = 0;
    [sens, Ss] = p3n_sensors(Ss, x, f, k, D, C0);
    nfix = nfix + ~isempty(sens.zg);
end
assert(nfix == 0);

%% 4 3-axis real vibration: ax, ay as the 2D replay (vib_real.csv), az from vib_real3.csv, same rows
seed = 92803;
D = p3n_draw_run(pw, p3, n3, seed, 10);
D.t_loss = 5;
[lib, sg] = p3n_vib_lib(root, n3);
assert(numel(lib) == 12 && size(lib{1}, 1) == 3 && numel(sg) == 12);
T3 = textscan(fileread(fullfile(root, 'data', 'vib_real3.csv')), '%f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
T2 = textscan(fileread(fullfile(root, 'data', 'vib_real.csv')), '%f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
for lab = {'vrlo', 'vrmid', 'vrhi', 'vrall'}
    Cv = struct('p', pw, 'p3', p3, 'n3', n3, 'mis_on', true, 'vib', struct('lib', {lib}, 'sg', sg, 'label', lab{1}));
    Cn = Cv;
    Cn.vib = [];
    [~, Sv] = p3n_sensors([], [], [], 0, D, Cv);
    [~, Sn] = p3n_sensors([], [], [], 0, D, Cn);
    iv = Sv.vib_iv;
    off = Sv.vib_off;
    switch lab{1}
        case 'vrlo'
            assert(sg(iv) < n3.vib.lim(1));
        case 'vrmid'
            assert(sg(iv) >= n3.vib.lim(1) && sg(iv) < n3.vib.lim(2));
        case 'vrhi'
            assert(sg(iv) >= n3.vib.lim(2));
    end
    rows = find(T3{1} == iv);
    assert(isequal(rows, find(T2{1} == iv)));
    x = zeros(17, 1);
    x(7) = 1;
    f = [0; 0; -pw.g];
    for k = [1 2 7 50]
        [sv, Sv] = p3n_sensors(Sv, x, f, k, D, Cv);
        [sn, Sn] = p3n_sensors(Sn, x, f, k, D, Cn);
        r = rows(1 + mod(off + k - 1, numel(rows)));
        want = [T2{2}(r); T2{3}(r); T3{4}(r)];
        assert(max(abs((sv.acc - sn.acc) - want)) < 1e-12, 'vib sample k = %d', k);
        assert(isequal(sv.gyro, sn.gyro));
        assert(T3{2}(r) == T2{2}(r) && T3{3}(r) == T2{3}(r));
    end
end

%% 5 tdb2a truth drag in 3D
n3 = p3n_params(pw, p3);
pl0 = mp.pl;
M = diag(pl0.D2);
V = n3.truth_drag.V_ref;
for j = 1:3
    u_td = [0.1 0.5 0.9; 0.9 0.2 0.6];
    u_td = u_td(:, j);
    pl = p3n_truth_drag(pl0, u_td, n3);
    sh = n3.truth_drag.range(1) + u_td*diff(n3.truth_drag.range);
    assert(all(sh >= 0.68 - 1e-15) && all(sh <= 0.98 + 1e-15));
    sh3 = [sh; sh(2)];
    D1 = diag(sh3.*M*V);
    D2 = diag((1 - sh3).*M);
    assert(max(abs(pl.D1(:) - D1(:))) <= 1e-12);
    assert(max(abs(pl.D2(:) - D2(:))) <= 1e-12);
    assert(abs(pl.D1(3, 3)/pl.D1(2, 2) - M(3)/M(2)) <= 1e-12, 'z share = y share');
    assert(isequal(pl.m, pl0.m) && isequal(pl.J, pl0.J));
end
% shares of the range ends
pl = p3n_truth_drag(pl0, [0; 1], n3);
assert(abs(pl.D1(1, 1) - 0.68*M(1)*V) < 1e-12 && abs(pl.D1(2, 2) - 0.98*M(2)*V) < 1e-12);
% case L: CB linear fit
nL = n3;
nL.truth_drag.case = 'L';
pl = p3n_truth_drag(pl0, [0.4; 0.4], nL);
assert(isequal(pl.D1, pw.drag.linear_fit.D1));
assert(isequal(pl.D2, zeros(3)));
% the 2D formula of wpn_simulate.m:399-403 on x, y, with the 2D truth model's own D2 (not the 3D pl0.D2)
td = struct('range', [0.68 0.98], 'V_ref', 10);
u2 = [0.35; 0.8];
sh2 = td.range(1) + u2*(td.range(2) - td.range(1));
tm2 = p2d_truth_model(pw);
Mt = diag(tm2.drag.D2(1:2, 1:2));
assert(isequal(size(Mt), [2 1]) && all(Mt > 0));
pl = p3n_truth_drag(pl0, u2, n3);
assert(max(max(abs(pl.D1(1:2, 1:2) - diag(sh2.*Mt*td.V_ref)))) <= 1e-12);
assert(max(max(abs(pl.D2(1:2, 1:2) - diag((1 - sh2).*Mt)))) <= 1e-12);

%% 6 parameter classes of config/p3n_params.m
[bad, nv] = p3_param_classes(fullfile(root, 'config', 'p3n_params.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, ' | '));
assert(nv > 0);

%% 7 per-sample equivalence with the sensor block of p3_mission.m:233-254 (vibration off; S-a: zv compared at every fix)
seed = 92804;
T = 20;
dt = 1/pw.imu.rate;
nk = round(T/dt);
D = p3n_draw_run(pw, p3, n3, seed, T);
D.t_loss = 12;                                   % scripted loss time (test only), both blocks use it
C = struct('p', pw, 'p3', p3, 'n3', n3, 'mis_on', false, 'vib', []);
[~, Ss] = p3n_sensors([], [], [], 0, D, C);
% replay of p3_mission.m:80-97 (draw constants) and :233-254 (sensor block), written out here
rs2 = rand_stream(seed + 500000);
u_drag = 2*stream_rand(rs2, 3, 1) - 1;
u_gust = 2*stream_rand(rs2, 2, 1) - 1;
Nh = stream_randn(rs2, 1, nk);
em = e3_model(pw, c, p3, u_drag, u_gust, [6; 3; 0], 1.5);
ie = D.ie;
a_gm = exp(-dt/p3.imu.bg_gm_tau);
s_gm = p3.imu.bg_gm_sigma*sqrt(1 - a_gm^2);
bgm = D.bgm0;
b_bar = D.b_baro/(p3.baro.rho*pw.g);
s_bar = p3.baro.noise_pa/(p3.baro.rho*pw.g);
a_b = exp(-1/(p3.gnss.rate*p3.gnss.tau));
s_b = p3.gnss.sigma_h*[1; 1; p3.gnss.vert]*sqrt(1 - a_b^2);
beta = D.beta0;
gw = p3.gnss.white*[1; 1; p3.gnss.vert];
ib = 0;
igs = 0;
s_gv = n3.gnss_vel.sigma_range(1) + D.u_gv*diff(n3.gnss_vel.sigma_range);   % S-a: recomputed from D.u_gv
t_loss = D.t_loss;
k_loss = round(t_loss/dt);
emax = 0;
nz = 0;
for k = 0:nk - 1
    t = k*dt;
    x = zeros(17, 1);
    x(1:3) = [3*t; sin(t); -20];
    x(4:6) = [3; cos(t); 0.1*sin(2*t)];
    q = [1; 0.1*sin(t); 0.05*cos(t); 0.3*sin(0.5*t)];
    x(7:10) = q/norm(q);
    x(11:13) = [0.1*sin(t); 0.2*cos(t); 0.05];
    f = [0.3*sin(t); -0.2*cos(t); -pw.g];
    t1 = t + dt;
    kk = k + 1;
    dT = pw.imu.temp.dT*min(max((t1 - t_loss)/pw.outage.duration, 0), 1);
    om = x(11:13);
    gyro = om + ie.Sg*om + ie.bg0 + ie.cg*dT + bgm + pw.imu.gyro.noise_density*sqrt(pw.imu.rate)*D.Ngyro(:, kk);
    bgm = a_gm*bgm + s_gm*D.Ngm(:, kk);
    acc = f + ie.Sa*f + ie.ba0 + ie.ca*dT + pw.imu.acc.noise_density*sqrt(pw.imu.rate)*D.Nacc(:, kk);
    Rt = quat2rot_hamilton(x(7:10));
    hd = atan2(Rt(2, 1), Rt(1, 1)) + p3.mag.heading_noise*Nh(kk);
    zb = [];
    if mod(kk, em.baro_every) == 0
        ib = ib + 1;
        zb = -x(3) + b_bar + s_bar*D.Nbaro(ib);
    end
    zg = [];
    if mod(kk, em.gnss_every) == 0
        igs = igs + 1;
        beta = a_b*beta + s_b.*D.Nbeta(:, igs);
        if kk < k_loss
            zg = x(1:3) + beta + gw.*D.Ngw(:, igs);
        end
    end
    [sens, Ss] = p3n_sensors(Ss, x, f, kk, D, C);
    assert(isequal(isempty(zb), isempty(sens.zb)) && isequal(isempty(zg), isempty(sens.zg)), 'epochs differ at k = %d', kk);
    d = [max(abs(sens.gyro - gyro)), max(abs(sens.acc - acc)), abs(sens.head - hd)];
    if ~isempty(zb)
        d = [d, abs(sens.zb - zb)];
    end
    if ~isempty(zg)
        d = [d, max(abs(sens.zg - zg))];
        nz = nz + 1;
        assert(~isempty(sens.zv), 'zv missing with a fix at k = %d', kk);
        zv = x(4:6) + s_gv*[1; 1; n3.gnss_vel.vert].*D.Ngv(:, igs);
        assert(max(abs(sens.zv - zv)) <= 1e-12, 'zv differs at k = %d', kk);
    else
        assert(isempty(sens.zv), 'zv without a fix at k = %d', kk);
    end
    emax = max(emax, max(d));
end
assert(nz > 50, 'too few GNSS fixes compared');
assert(emax <= 1e-12, 'max difference %g', emax);

%% 8 S-b vehicle choice and offset of the replayed vibration, independently, with k past the wrap of the vehicle's rows
n3 = p3n_params(pw, p3);
[lib, sg] = p3n_vib_lib(root, n3);
T3 = textscan(fileread(fullfile(root, 'data', 'vib_real3.csv')), '%f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
T2 = textscan(fileread(fullfile(root, 'data', 'vib_real.csv')), '%f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
x = zeros(17, 1);
x(7) = 1;
f = [0; 0; -pw.g];
n_noneg = 0;     % cases with a vehicle index > 0 within the group
n_off = 0;       % cases with an offset > 0
n_wrap = 0;      % cases checked at a k past the wrap
for seed = 92810:92815
    D = p3n_draw_run(pw, p3, n3, seed, 155);
    D.t_loss = 5;
    for lab = {'vrlo', 'vrmid', 'vrhi', 'vrall'}
        switch lab{1}
            case 'vrlo'
                gr = find(sg < n3.vib.lim(1));
            case 'vrmid'
                gr = find(sg >= n3.vib.lim(1) & sg < n3.vib.lim(2));
            case 'vrhi'
                gr = find(sg >= n3.vib.lim(2));
            case 'vrall'
                gr = 1:numel(sg);
        end
        Cv = struct('p', pw, 'p3', p3, 'n3', n3, 'mis_on', true, 'vib', struct('lib', {lib}, 'sg', sg, 'label', lab{1}));
        Cn = Cv;
        Cn.vib = [];
        [~, Sv] = p3n_sensors([], [], [], 0, D, Cv);
        [~, Sn] = p3n_sensors([], [], [], 0, D, Cn);
        iv = gr(1 + min(floor(D.u_vib(1)*numel(gr)), numel(gr) - 1));
        assert(Sv.vib_iv == iv, 'seed %d %s: vehicle %d, expected %d', seed, lab{1}, Sv.vib_iv, iv);
        rows = find(T3{1} == iv);
        off = floor(D.u_vib(2)*numel(rows));
        assert(Sv.vib_off == off, 'seed %d %s: offset %d, expected %d', seed, lab{1}, Sv.vib_off, off);
        n_noneg = n_noneg + (iv ~= gr(1));
        n_off = n_off + (off > 0);
        % k = 1, a mid k, and the first k past the wrap (off + k - 1 = numel(rows) + 2)
        for k = [1 1000 numel(rows) - off + 3]
            [sv, ~] = p3n_sensors(Sv, x, f, k, D, Cv);
            [sn, ~] = p3n_sensors(Sn, x, f, k, D, Cn);
            r = rows(1 + mod(off + k - 1, numel(rows)));
            want = [T2{2}(r); T2{3}(r); T3{4}(r)];
            assert(max(abs((sv.acc - sn.acc) - want)) < 1e-12, 'seed %d %s: vib sample k = %d', seed, lab{1}, k);
        end
        assert(off + (numel(rows) - off + 3) - 1 >= numel(rows));
        n_wrap = n_wrap + 1;
    end
end
assert(n_noneg >= 6 && n_off >= 20 && n_wrap == 24, 'the cases are not informative: %d %d %d', n_noneg, n_off, n_wrap);
