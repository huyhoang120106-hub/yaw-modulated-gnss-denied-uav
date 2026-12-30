% TEST_P3N_RF The replay of recorded real flights (RF_criteria.md stage A): experiments/rp/rf_*.m, config/rf_params.m. Synthetic streams only, no log, no flight.
%   1  sensor table: known part, unknown part = the noisiest; class tags
%   2  compass: heading from a tilted magnetometer sample with declination; carried by the gyro between samples
%   2b the compass is used once per sample by every filter that takes a heading; the adaptive competitors adapt it on samples, not on steps; between samples their step is AKF5_STEP's
%   3  vehicle layer: a planted drag, offset and accelerometer bias are recovered; nothing after the cut is read
%   4  V2: no GNSS after the cut reaches any filter; the vehicle layer reaches every filter that uses drag; Crocoll keeps his wide prior
%   5  score: errors, own ellipse, stop rule
% Every section runs alone (L14, L22, L26).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2', 'rp'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
D = rf_test_stream(60);                             % 60 s of a synthetic log

%% 1 parameters
r = rf_params(3670026);                             % ICM-20602 (devtype 0x38)
assert(r.known && abs(r.gyro_nd*180/pi - 0.004) < 1e-12 && abs(r.acc_nd - 100e-6*9.80665) < 1e-12);
u = rf_params(hex2dec('34')*65536);                 % ICM-45686 at +-32 g
assert(abs(u.acc_nd - 110e-6*9.80665) < 1e-12);
u = rf_params(255*65536);
assert(~u.known && abs(u.gyro_nd*180/pi - 0.0175) < 1e-12 && abs(u.acc_nd - 400e-6*9.80665) < 1e-12);
bad = p3_param_classes(fullfile(root, 'config', 'rf_params.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, ' | '));
b = rf_build(D);
F = rf_make('iaer1005', b, D, []);
assert(abs(F.em.R_baro - 3.5^2) < 1e-9 && b.n3.e3p.baro_noise == 3.5, 'one barometer noise for all');
P = rf_make('e0p_def', b, D, []);
g = [0.5; 0.5; 0.75];                               % RF_criteria.md Section 13: one GNSS position noise for all, no slow error
assert(max(abs(diag(F.em.R_gnss) - g.^2)) < 1e-12 && all(F.em.beta_sig < 2e-3) && abs(P.em.R_pos - 0.25) < 1e-12 && abs(P.em.R_hgt - 0.75^2) < 1e-12, 'one GNSS position noise for all');
assert(b.p.g == D.g && isequal(b.n3.e3p.mag_B_ned, D.B(:)) && b.p3.mag.heading_noise == r.head_sig);

%% 1b start settings (RF_criteria.md Section 10): 1 = as at S8, the others reach every strapdown filter, the PX4 port keeps its own
veh = struct('cal', struct('ok', true, 'form', 'L', 'c', D.k, 'sig_rel', [0.05; 0.07]), 'off', D.off);
b1 = rf_build(D, 1);
b0 = rf_build(D);
b6 = rf_build(D, 6);
b8 = rf_build(D, 8);
assert(b1.r.head_sig == pi/180 && isnan(b1.r.sig_ba) && b6.r.head_sig == 0.3 && b6.r.sig_ba == 0.2 && b6.r.sig_tilt == 0.1 && abs(b8.r.head_sig - pi/60) < 1e-15 && b8.r.sig_ba == 0.05);
assert(b0.r.set == b0.r.set0);
F1 = rf_make('e2cm5', b1, D, veh);
F6 = rf_make('e2cm5', b6, D, veh);
ix = F1.em.ix;
assert(isequal(F6.P(ix.ba, ix.ba), 0.2^2*eye(3)) && isequal(F6.P(ix.th(1:2), ix.th(1:2)), 0.1^2*eye(2)) && F1.P(ix.ba(1), ix.ba(1)) > 0.04 && isequal(F1.x, F6.x));
P1 = rf_make('e0p_def', b1, D, veh);
P6 = rf_make('e0p_def', b6, D, veh);
assert(isequal(P1.P, P6.P));

%% 2 compass
b = rf_build(D);
F = rf_make('e0cm5_pool', b, D, []);
[F, o] = rf_fly(F, D, 60, 4000, true);              % 20 s with GNSS, turning at 0.1 rad/s, tilted
R = quat2rot_hamilton(F.x(F.em.ix.nq));
e = atan2(R(2, 1), R(1, 1)) - D.psi(4000);
assert(abs(mod(e + pi, 2*pi) - pi) < 0.01, 'heading error %g rad', e);
assert(o.n_after == 0 && sqrt(max(sum(o.e(:, 50:end).^2, 1))) < 0.5);

%% 2b one compass sample, one use, one variance for all (RF_criteria.md Sections 12 and 13)
b = rf_build(D);
ks = 800;
nm = sum(D.km >= 1 & D.km <= ks);
assert(nm > 3 && nm < ks/4);
s = struct('t', 0.005, 'k', 1, 'gyro', D.gyro(:, 1), 'acc', D.acc(:, 1), 'head', 0.5, 'zb', [], 'zg', [], 'zv', [], 'zm', []);     % a heading 0.5 rad off
for f = {'iaer1005', 'vb5'}
    F = rf_make(f{1}, b, D, []);
    G = rf_fly(F, D, 60, ks, false);
    assert(~isfield(G.A, 'h') && G.A.am.n == ks);
    H = rf_step(F, s, false, D.dt);                 % between samples: AKF5_STEP with a heading that has no weight
    em = F.em;
    em.R_head = 1e12;
    A = akf3_init(F.akf_set, diag([em.R_acc(:); em.R_head]), em.R_baro, em.R_gnss, em.ix.n);
    x = akf5_step(F.x, F.P, s.gyro, s.acc, s.head, [], [], [], em, A);
    assert(max(abs(x - H.x)) < 1e-9, '%s: %g', f{1}, max(abs(x - H.x)));
    H1 = rf_step(F, s, true, D.dt);
    assert(max(abs(H1.x - H.x)) > 1e-3, '%s: the sample was not used', f{1});
    G.A.am = F.A.am; G.A.b = F.A.b; G.A.g = F.A.g;  % 4 s of compass samples leave no trace in the variance of the next one
    G.x = F.x; G.P = F.P; G.em = F.em; G.post = F.post; G.k = F.k; G.kl = F.kl;
    H2 = rf_step(G, s, true, D.dt);
    assert(isequal(H2.x, H1.x), '%s: the compass variance moved', f{1});
end
F = rf_make('e2cm5', b, D, []);
H = rf_step(F, s, false, D.dt);
s2 = s;
s2.head = -1;
H1 = rf_step(F, s2, false, D.dt);
H2 = rf_step(F, s, true, D.dt);
assert(max(abs(H1.x - H.x)) < 1e-6 && max(abs(H2.x - H.x)) > 1e-3);
F = rf_make('e0p_def_hd', b, D, []);
G = rf_fly(F, D, 60, ks, false);
n = G.s.hd.n_fused + G.s.hd.n_rej;
assert(n >= nm - 1 && n <= nm && G.s.hd.t < 1, 'PX4 heading: %d of %d', n, nm);
F = rf_make('e0p_def', b, D, []);
H = rf_step(F, s, false, D.dt);
H1 = p3n_flyer_step(F, s);
assert(isequal(H.x, H1.x));

%% 3 vehicle layer
b = rf_build(D);
n = numel(D.kg) - 1;
al = struct('k', 40*(1:n), 'R', D.Rk, 'ba', D.ba(1:2)*ones(1, n), 'dn', 1e-4*ones(2, n));
b.r.t_settle = 0;                                   % TEST ONLY
v = rf_vehicle(al, D, b, 55);
c = v.cal.c;
if strcmp(v.cal.form, 'M')
    c = c(:, 1) + 5*c(:, 2);
end
assert(v.cal.ok && all(abs(c - D.k) < 0.1*D.k), 'drag %g %g', c);
assert(all(abs(v.off - D.off) < 0.03), 'offset %g %g', v.off);
E = D;
late = E.kg*E.dt > 55;
E.zv(:, late) = 1e3;
E.acc(:, round(55.2/E.dt):end) = 1e3;
w = rf_vehicle(al, E, b, 55);
assert(isequal(w.cal.c, v.cal.c) && isequal(w.off, v.off), 'data after the cut were read');

%% 4 filters
b = rf_build(D);
veh = struct('cal', struct('ok', true, 'form', 'L', 'c', D.k, 'sig_rel', [0.05; 0.07]), 'off', D.off);
r = b.r;
assert(numel(r.flyers) == 10 && any(strcmp(r.flyers, 'e0cm5_dev')));
for f = r.flyers
    F = rf_make(f{1}, b, D, veh);
    if strcmp(f{1}, 'e0cm5_dev')                    % the dev law and nothing else differs from e0cm5_pool
        A = rf_make('e0cm5_pool', b, D, veh);
        assert(isequal([F.em.sig_h F.em.tau_h F.em.q_wbar], [r.law_dev.sig r.law_dev.T r.law_dev.q]) && ~isequal(A.em.sig_h, F.em.sig_h) && isequal(A.em.R_acc0, F.em.R_acc0));
    end
    [G, o] = rf_fly(F, D, 5, 1200, false);          % cut at 5 s, stop at 6 s
    assert(o.n_after == 0 && all(isfinite(G.x)), '%s', f{1});
    E = D;
    late = E.t_last > 5;
    E.zg(:, late) = E.zg(:, late) + 1e4;
    E.zv(:, late) = 1e3;
    H = rf_fly(F, E, 5, 1200, false);
    assert(isequal(H.x, G.x) && isequal(H.P, G.P), '%s used GNSS after the cut', f{1});
    if ~strcmp(F.kind, 'e3p')
        ik = F.em.ix.kd(1:2);
        assert(max(max(abs(F.em.dm.D1(1:2, 1:2) - diag(D.k*F.em.m)))) < 1e-12 && all(abs(F.em.dm.d0(1:2) + F.em.m*D.off) < 1e-12), '%s: vehicle layer', f{1});
        if strcmp(f{1}, 'crc5x_pool')
            assert(isequal(F.P(ik, ik), eye(2)));
        else
            assert(max(max(abs(F.P(ik, ik) - diag(veh.cal.sig_rel.^2)))) < 1e-15);
        end
    end
end

%% 5 score
r = rf_params(3670026);
k = 40*(1:600);
o = struct('k', k, 'e', [max(0, (k - 8000)*0.005)*0.2; zeros(1, 600)], 'Ppp', [max(1, (k - 8000)*0.005*0.1).^2; zeros(1, 600); ones(1, 600)], 'n_after', 0);   % 0.2 m/s of error, 0.1 m/s of own sigma
x = rf_score(o, 8000, 0.005, r, 'e2cm5');
assert(max(abs(x.err - [4 8 12])) < 1e-9 && x.pre95 == 0 && abs(x.nees40 - 4) < 1e-9 && abs(x.logdet40 - log(16)) < 1e-9);
assert(abs(x.stop(1) - 34.2) < 1e-9 && x.lost(1) == 0);       % 1.2 x sqrt(5.991) x 0.1 t >= 10 at 34.04 s, first epoch 34.2 s; error 6.8 m
assert(x.stop(2) == 60 && x.lost(2) == 0);
o.e(1, 210:end) = 11;
x = rf_score(o, 8000, 0.005, r, 'e2cm5');
assert(x.lost(1) == 1 && x.lost(2) == 0);
for c = [7 12 13 40 100]                                       % the grid of scales: the same rule as the frozen scale
    q = r;
    q.scale.e2cm5 = r.cgrid(c)*[1 1];
    y = rf_score(o, 8000, 0.005, q, 'e2cm5');
    assert(isequal(y.stop, x.stop_c(:, c).') && isequal(y.lost, double(x.t_out <= x.stop_c(:, c).')));
end
assert(abs(x.t_out(1) - 2) < 1e-9 && isinf(x.t_out(2)) && all(all(diff(x.stop_c, 1, 2) <= 0)));
g = o;                                                         % epochs without a logged GNSS position: no loss; the error time takes the next epoch that has one
g.e(1, 210:end) = 4;
g.p = zeros(2, 600);
g.e(:, [230 400]) = NaN;
y = rf_score(g, 8000, 0.005, r, 'e2cm5');
assert(y.err(2) == 4 && isequal(y.lost, [0 0]) && all(isinf(y.t_out)));
g.p(:, 230) = NaN;
y = rf_score(g, 8000, 0.005, r, 'e2cm5');
assert(y.t_out(1) == 6, 'a filter without a position is lost');
o.e(1, 400) = NaN;
x = rf_score(o, 8000, 0.005, r, 'e2cm5');
assert(isnan(x.err(2)) && x.lost(2) == 1, 'a diverged filter is lost, not dropped');
o.Ppp(:, 100:end) = NaN;
o.e(:, 100:end) = NaN;
x = rf_score(o, 8000, 0.005, r, 'e2cm5');
assert(isnan(x.pre95) && all(isnan(x.err)), 'broken down before the cut');
o.e(:) = NaN;
o.Ppp(:) = NaN;
x = rf_score(o, 8000, 0.005, r, 'e2cm5');
assert(isnan(x.pre95), 'broken down from the start');
