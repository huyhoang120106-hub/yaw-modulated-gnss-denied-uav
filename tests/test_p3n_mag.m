% TEST_P3N_MAG Stage S5, ticket T-S2 (E0P_spec.md Section 14 Q-4, Q-10): the calibrated 3-axis magnetometer output zm of
% P3N_SENSORS for the PX4 baseline e0p.
%   1  the added draws (u_mag, Nm) follow Ngv on the stream seed + 700000; no earlier draw moves
%   2  zm is [] without C.pl, and appears only at the mag rate (n3.mag.rate), one noise column per sample
%   3  the frame: zm is the BODY field R' B (hand formulas for single-axis attitudes), not the NED field R B; quantised
%   4  hard iron is removed; soft iron (I + S_si) and the motor-current term k_mc c stay (c from P3_ROTOR at the truth rotors)
%   5  noise: per-flight sigma uniform in n3.mag.noise_range (u_mag); sample std of zm equals sqrt(sigma^2 + lsb^2/12)
%   6  parameter classes
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only); T-S2 uses 92825-92826. No flight.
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
dt = 1/pw.imu.rate;
% Values shared by several sections, set here because every %% section runs alone under runtests (bug L14): the draws of
% section 1 and 2, the state x, f, the test settings p3t / n3t of sections 3 to 5, the field Bn and the quantum lsb.
seed = 92825;
T = 10;
D = p3n_draw_run(pw, p3, n3, seed, T);
x = zeros(17, 1);
x(7) = 1;
f = [0; 0; -pw.g];
p3t = p3;
p3t.mag.B_ned = [20; 10; 40];                % TEST ONLY: all three components non-zero
n3t = n3;
n3t.mag.noise_range = [0 0];                 % TEST ONLY: noise off
Bn = p3t.mag.B_ned;
lsb = p3.mag.lsb;

%% 1 draw order
ng = floor(T*p3.gnss.rate);
rs = rand_stream(seed + n3.stream_offset);
u_td = stream_rand(rs, 2, 1);
u_gv = stream_rand(rs, 1, 1);
u_vib = stream_rand(rs, 2, 1);
Ngv = stream_randn(rs, 3, ng);
assert(isequal(D.u_td, u_td) && isequal(D.u_gv, u_gv) && isequal(D.u_vib, u_vib) && isequal(D.Ngv, Ngv));
u_mag = stream_rand(rs, 1, 1);
nm = floor(T*n3.mag.rate);
Nm = stream_randn(rs, 3, nm);
assert(isequal(D.u_mag, u_mag) && isequal(D.Nm, Nm) && isequal(size(D.Nm), [3, nm]));
D0 = p3_draw_run(pw, p3, seed, T);
fn = fieldnames(D0);
for i = 1:numel(fn)
    assert(isequal(D0.(fn{i}), D.(fn{i})), 'B3 field %s moved', fn{i});
end
assert(n3.mag.rate == p3.mag.rate && mod(pw.imu.rate, n3.mag.rate) == 0);

%% 2 rate and the optional output
C = struct('p', pw, 'p3', p3, 'n3', n3, 'mis_on', false, 'vib', []);
[~, Ss] = p3n_sensors([], [], [], 0, D, C);
sens = p3n_sensors(Ss, x, f, 1, D, C);
assert(isfield(sens, 'zm') && isempty(sens.zm), 'no C.pl: no zm');
n3r = n3;
n3r.mag.rate = pw.imu.rate/4;                % TEST ONLY: every 4th step
Dr = p3n_draw_run(pw, p3, n3r, seed, T);
assert(size(Dr.Nm, 2) == floor(T*n3r.mag.rate));
Cr = struct('p', pw, 'p3', p3, 'n3', n3r, 'mis_on', false, 'vib', [], 'pl', mp.pl);
[~, Sr] = p3n_sensors([], [], [], 0, Dr, Cr);
has = false(1, 40);
for k = 1:40
    [s, Sr] = p3n_sensors(Sr, x, f, k, Dr, Cr);
    has(k) = ~isempty(s.zm);
end
assert(isequal(find(has), 4:4:40), 'zm only at the mag rate');
assert(Sr.im == 10, 'one noise column per sample');

%% 3 the frame: body field R' B, hand formulas, noise off, hard iron / soft iron / motor term off
Dt = p3n_draw_run(pw, p3t, n3t, 92826, T);
Dt.S_si = zeros(3);                          % TEST ONLY
Dt.k_mc = zeros(3, 1);
Ct = struct('p', pw, 'p3', p3t, 'n3', n3t, 'mis_on', false, 'vib', [], 'pl', mp.pl);
[~, St] = p3n_sensors([], [], [], 0, Dt, Ct);
a = 0.7;
ca = cos(a);
sa = sin(a);
qax = {[cos(a/2); 0; 0; sin(a/2)], [cos(a/2); 0; sin(a/2); 0], [cos(a/2); sin(a/2); 0; 0]};   % yaw, pitch, roll
hand = {[ca*Bn(1) + sa*Bn(2); -sa*Bn(1) + ca*Bn(2); Bn(3)], ...
        [ca*Bn(1) - sa*Bn(3); Bn(2); sa*Bn(1) + ca*Bn(3)], ...
        [Bn(1); ca*Bn(2) + sa*Bn(3); -sa*Bn(2) + ca*Bn(3)]};
for i = 1:3
    xx = x;
    xx(7:10) = qax{i};
    [s, St] = p3n_sensors(St, xx, f, i, Dt, Ct);
    want = lsb*round(hand{i}/lsb);
    assert(max(abs(s.zm - want)) <= 1e-9, 'axis %d: zm differs from R''B', i);
    ned = lsb*round(quat2rot_hamilton(xx(7:10))*Bn/lsb);        % the other frame
    assert(max(abs(s.zm - ned)) > 1, 'axis %d: the test cannot tell body from NED', i);
    assert(all(abs(s.zm/lsb - round(s.zm/lsb)) < 1e-9), 'quantised to the LSB');
end
fprintf('test_p3n_mag 3: body-frame field, yaw / pitch / roll 0.7 rad, zm equals the quantised R''B exactly (LSB %.1f uT)\n', lsb);

%% 4 hard iron removed, soft iron and the motor-current term kept
Dh = p3n_draw_run(pw, p3, n3t, 92826, T);
[~, Sh] = p3n_sensors([], [], [], 0, Dh, struct('p', pw, 'p3', p3, 'n3', n3t, 'mis_on', false, 'vib', [], 'pl', mp.pl));
Ch = struct('p', pw, 'p3', p3, 'n3', n3t, 'mis_on', false, 'vib', [], 'pl', mp.pl);
xx = x;
xx(7:10) = [cos(0.3); 0; 0; sin(0.3)];
Om_h = p3_speed(mp.pl.m*pw.g/4, mp.pl)*ones(4, 1);             % hover rotor speeds
[~, ~, crot] = p3_rotor(Om_h, mp.pl);
xx(14:17) = Om_h;
cfrac = mean(crot);
assert(cfrac > 0 && cfrac < 1);
[s1, ~] = p3n_sensors(Sh, xx, f, 1, Dh, Ch);
Rb = quat2rot_hamilton(xx(7:10));
m0 = (eye(3) + Dh.S_si)*(Rb.'*p3.mag.B_ned) + Dh.k_mc*cfrac;  % hard iron b_hi absent
want = max(min(lsb*round(m0/lsb), p3.mag.range), -p3.mag.range);
assert(max(abs(s1.zm - want)) <= 1e-9, 'soft iron / motor term');
Dh2 = Dh;
Dh2.b_hi = 5*Dh.b_hi + 7;                                     % another hard iron: no effect
[s2, ~] = p3n_sensors(Sh, xx, f, 1, Dh2, Ch);
assert(isequal(s1.zm, s2.zm), 'hard iron is not removed');
assert(norm(Dh.k_mc*cfrac) > lsb, 'the motor term is not visible in this test');
fprintf('test_p3n_mag 4: soft iron and motor term (c = %.3f, |k_mc c| = %.2f uT) kept, hard iron (|b_hi| %.1f uT) removed\n', ...
    cfrac, norm(Dh.k_mc*cfrac), norm(Dh.b_hi));

%% 5 noise scale
n3n = n3;
n3n.mag.noise_range = [0.5 0.5];             % TEST ONLY: sigma 0.5 uT
Tn = 60;
Dn = p3n_draw_run(pw, p3t, n3n, 92826, Tn);
Dn.S_si = zeros(3);
Dn.k_mc = zeros(3, 1);
Cn = struct('p', pw, 'p3', p3t, 'n3', n3n, 'mis_on', false, 'vib', [], 'pl', mp.pl);
[~, Sn] = p3n_sensors([], [], [], 0, Dn, Cn);
nsamp = floor(Tn*n3n.mag.rate);
Z = zeros(3, nsamp);
for k = 1:nsamp
    [s, Sn] = p3n_sensors(Sn, x, f, k, Dn, Cn);
    Z(:, k) = s.zm;
end
sg = 0.5;
sd = std(Z, 0, 2);
want_sd = sqrt(sg^2 + lsb^2/12);
fprintf('test_p3n_mag 5: sample std of zm %.4f %.4f %.4f uT (sigma %.2f + quantisation: %.4f), mean error %.4f %.4f %.4f\n', ...
    sd, sg, want_sd, mean(Z, 2) - Bn);
assert(all(abs(sd - want_sd) < 0.02), 'noise scale');
assert(all(abs(mean(Z, 2) - Bn) < 0.02), 'noise mean');
% the per-flight sigma is drawn uniformly in the range by u_mag: [a, b] -> a + u (b - a), checked on two ranges
for rg = {[0.2 0.2], [0.1 0.3]}
    n3g = n3;
    n3g.mag.noise_range = rg{1};
    Dg = p3n_draw_run(pw, p3t, n3g, 92826, 2);
    Dg.S_si = zeros(3);
    Dg.k_mc = zeros(3, 1);
    Cg = struct('p', pw, 'p3', p3t, 'n3', n3g, 'mis_on', false, 'vib', [], 'pl', mp.pl);
    [~, Sg] = p3n_sensors([], [], [], 0, Dg, Cg);
    assert(abs(Sg.s_mag - (rg{1}(1) + Dg.u_mag*diff(rg{1}))) < 1e-15);
end

%% 6 parameter classes
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_params.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));
fprintf('test_p3n_mag 6: %d tagged values in p3n_params\n', nval);
disp('test_p3n_mag: pass');
