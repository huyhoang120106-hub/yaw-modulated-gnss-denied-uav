% TEST_WPS Script-based matlab.unittest tests for WP-S (experiments/wps).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wps.m')
% (GNU Octave: run('tests/test_wps.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2', 'wpt3', 'wps'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
s = wps_params(p, w);
ix = wpr_index();
[pg, wg, qc] = wps_cell(p, w, s, 'G1', 1.5);
% short flights for the simulator tests
ss = s;
ss.outage = 6;
ss.log_tau = 0:6;
ss.full_tau = [0 3 6];
ss.p2_T = [15 25 60];
ss.h1_lead = 20;
opt = struct('t_loss', 30.0031, 't_draw', 40);
ests = wps_ests({'E0', 'A1'}, qc);   % shared by the Branching and Landing sections

%% Settings cite a source; seeds disjoint from every earlier set; rank 298 of 300
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wps', 'wps_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 25);
assert(s.rank == 298);
t3 = wpt3_params(p, w);
c3 = wpc3_params(p, w);
earlier = [p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1), t3.dev_seeds, c3.c2.fresh_seeds, c3.fresh_seeds, ...
    t3.t2.t.fresh_seeds, t3.t2.fresh_seeds, t3.fresh_seeds];
sets = {s.seeds, s.dev_seeds, s.fresh_seeds};
for i = 1:3
    assert(isempty(intersect(sets{i}, earlier)));
    for j = i + 1:3
        assert(isempty(intersect(sets{i}, sets{j})));
    end
end
assert(numel(s.seeds) == 200 && numel(s.dev_seeds) == 300 && numel(s.fresh_seeds) == 200);
assert(abs(s.h1_lead - 48) < 1e-12);

%% WPS_EKF_STEP equals WPR_EKF_STEP (E0) and WPC_STEP (A1) to round-off
D = wpr_simulate(setfield(setfield(pg, 'outage', setfield(pg.outage, 't_loss', 8)), 'proto2d', ...
    setfield(pg.proto2d, 't_end', 10)), wg, 70001);
em = D.em;
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
oE = wps_ekf_consts(em, struct('qc', 0, 'mag3', false));
oA = wps_ekf_consts(em, struct('qc', qc, 'mag3', false));
optA = struct('no_c', true, 'qc', qc, 'consider', [], 'gust_avg', false, 'oc', [], 'dryden', []);
[xa, Pa, xb, Pb] = deal(x0, P0, x0, P0);
PA = P0;
PA(ix.c, :) = 0;
PA(:, ix.c) = 0;
[xc, Pc, xd, Pd] = deal(x0, PA, x0, PA);
for k = 1:400
    zg = [];
    if ~isnan(D.gnss(1, k))
        zg = D.gnss(:, k);
    end
    [xa, Pa] = wpr_ekf_step(xa, Pa, D.gyro(:, k), D.am(:, k), zg, em);
    [xb, Pb] = wps_ekf_step(xb, Pb, D.gyro(:, k), D.am(1:2, k), D.am(3, k), zg, em, oE);
    [xc, Pc] = wpc_step(xc, Pc, D.gyro(:, k), D.am(:, k), zg, em, optA);
    [xd, Pd] = wps_ekf_step(xd, Pd, D.gyro(:, k), D.am(1:2, k), D.am(3, k), zg, em, oA);
end
assert(max(abs(xa - xb)./(abs(xa) + 1e-6)) < 1e-9 && max(abs(Pa(:) - Pb(:))) < 1e-12*max(abs(Pa(:))) + 1e-15);
assert(max(abs(xc - xd)./(abs(xc) + 1e-6)) < 1e-9 && max(abs(Pc(:) - Pd(:))) < 1e-12*max(abs(Pc(:))) + 1e-15);
assert(all(xd(ix.c) == 0) && all(all(Pd(ix.c, :) == 0)));

%% Legacy path: WPS_SIMULATE reproduces WPR_SIMULATE (E0) and the A1 replay
pl = pg;
pl.outage.t_loss = 10;
pl.proto2d.t_end = 16;
Dl = wpr_simulate(pl, wg, 70002);
El = wpc2_estimators(Dl, pl, wg, wpc2_params(pl, wg), {'A1'});
o = wps_simulate(pl, wg, ss, 70002, wps_policies(s, {'P0'}), wps_ests({'E0', 'A1'}, qc), ...
    struct('legacy', true, 't_draw', 16));
j = 11:17;
assert(max(max(abs(o.pol.x_true - Dl.xt(1:2, j)))) < 1e-8);
assert(max(max(abs(o.pol.est.E0.x_hat - Dl.e0.x(1:2, j)))) < 1e-8);
assert(max(max(abs(o.pol.est.A1.x_hat - El.A1.x(1:2, j)))) < 1e-8);
assert(max(abs(o.pol.est.A1.Ppp(:) - reshape(El.A1.Ppp(:, :, j), [], 1))) < 1e-9);

%% Branching: every policy equals its separate run bit for bit; P2 with T >= t_det = P1
pols = wps_policies(ss);
B = wps_simulate(pg, wg, ss, 70003, pols, ests, opt);
assert(abs(B.t_loss - 6001*0.005) < 1e-12 && abs(B.t_det - 30.2) < 1e-9);
for i = [1 2 3 5 6 7 10]
    U = wps_simulate(pg, wg, ss, 70003, pols(i), ests, opt);
    assert(isequal(B.pol(i).est, U.pol.est) && isequal(B.pol(i).x_true, U.pol.x_true));
    assert(isequal(B.pol(i).cost, U.pol.cost) && isequaln(B.pol(i).since, U.pol.since));
end
i60 = find(strcmp({pols.name}, 'P2_60'));
assert(isequal(B.pol(i60).est, B.pol(2).est) && isnan(B.pol(i60).since));
assert(isnan(B.pol(1).since) && isnan(B.pol(2).since));
assert(B.pol(1).cost.rot_rev_h == 0 && B.pol(1).cost.post_rot_rev == 0 && B.pol(2).cost.post_rot_rev > 0);
% P2_25: cycle 25-49 s in progress at t_loss; P2_15: cycle 15-39 s, also in progress; P3, P4, H1 rotating
for nm = {'P2_15', 'P2_25', 'P3', 'P4_5', 'H1'}
    assert(B.pol(strcmp({pols.name}, nm{1})).since == 0);
end
% the policies differ after t_loss
e = arrayfun(@(r) norm(r.est.A1.x_hat(:, end) - r.x_true(:, end)), B.pol);
assert(numel(unique(e([1 2 3 4 6 7 10]))) == 7);

%% Heading: no t_loss before t_det for P0-P3; phase-continuous at t_det; H1 = P4 with L = 48 s
pols = wps_policies(s);
tg = 0:0.05:400;
for i = 1:numel(pols)
    if any(strcmp(pols(i).kind, {'P0', 'P1', 'P2', 'P3'}))
        a = arrayfun(@(t) wps_heading(pols(i), t, 300, 300.2, 0), tg(tg < 300));
        b = arrayfun(@(t) wps_heading(pols(i), t, 250, 300.2, 0), tg(tg < 300));
        assert(isequal(a, b));
    end
    if ~strcmp(pols(i).kind, 'P0')
        for td = [300.2, 317.4, 333.0]
            [h0, r0] = wps_heading(pols(i), td - 1e-9, td - 0.1, td, 0);
            [h1, r1] = wps_heading(pols(i), td, td - 0.1, td, 0);
            assert(abs(h1 - h0) < 1e-6 && abs(abs(r1) - pols(i).rate) < 1e-12);
            if r0 ~= 0
                assert(sign(r1) == sign(r0));
            end
        end
    end
end
h1 = pols(strcmp({pols.name}, 'H1'));
p4 = pols(strcmp({pols.name}, 'P4_5'));
p4.L = 48;
a = arrayfun(@(t) wps_heading(h1, t, 300, 300.2, 0), tg);
b = arrayfun(@(t) wps_heading(p4, t, 300, 300.2, 0), tg);
assert(isequal(a, b));
% the old H1 (WPR_REFERENCE pre-sweep from t_loss - 48 s) up to round-off
q = p.proto2d;
wo = w;
wo.pre_sweep_start = 300 - 48;
for t = 250:0.37:400
    ref = wpr_reference(t, q, wo, 300);
    assert(abs(wps_heading(h1, t, 300, 300.2, 0) - ref(7)) < 1e-9);
end

%% Magnetometer: level field, disturbance angle, heading channel of the disturbance
Bn = p.mag.B_ned(:);
m = mag3_body([0; 0], 0.7, Bn);
assert(norm(m - [cos(0.7), sin(0.7), 0; -sin(0.7), cos(0.7), 0; 0, 0, 1]*Bn) < 1e-12);
assert(abs(norm(mag3_body([0.3; -0.2], 1.1, Bn)) - 1) < 1e-12);
% tilt: thrust toward North (th_N > 0) pitches the body z toward South
m = mag3_body([0.1; 0], 0, Bn);
assert(abs(m(3) - [-0.1, 0, 1]*Bn/sqrt(1.01)) < 1e-12);
for delta = s.mag_delta
    o = wps_simulate(pg, wg, ss, 70004, wps_policies(s, {'P1'}), wps_ests({'E0', 'E0on', 'A1', 'A1on'}, qc), ...
        setfield(opt, 'delta', delta));
    Bd = cos(delta)*Bn + sin(delta)*cross(cos(o.alpha)*[0; 1; 0] + sin(o.alpha)*cross(Bn, [0; 1; 0])/norm(cross(Bn, [0; 1; 0])), Bn);
    assert(abs(acos(Bd.'*Bn) - delta) < 1e-9);
    assert(abs(o.d_psi + atan2(Bd(2), Bd(1))) < 1e-12);
    mb = mag3_body([0; 0], 0.4, Bd);
    assert(abs(wrap_pi(-atan2(mb(2), mb(1)) - (0.4 + o.d_psi))) < 1e-12);
    assert(isequal(fieldnames(o.pol.est).', {'E0', 'E0on', 'A1', 'A1on'}));
    e = structfun(@(r) norm(r.x_hat(:, end) - o.pol.x_true(:, end)), o.pol.est);
    assert(all(isfinite(e)) && e(1) ~= e(2) && e(3) ~= e(4));
end

%% Jobs: Part A levels, Part B level x delta, Part C 9 cells x {dev, fresh}
ja = wps_jobs(s, 'A');
assert(numel(ja) == 2 && numel(ja(1).pols) == 10 && isequal(ja(1).ests, {'E0', 'A1'}));
ch = struct('best', 'P4_15', 'best_b', 'P2_60');
jb = wps_jobs(s, 'B', ch);
assert(numel(jb) == 4 && isequal(jb(1).pols, {'P1', 'P2_60'}) && isequal(jb(1).ests, {'E0', 'E0on', 'A1', 'A1on'}));
jc = wps_jobs(s, 'C', ch);
assert(numel(jc) == 18 && all(cellfun(@(c) isequal(c, {'P4_15'}), {jc.pols})));
assert(sum(strcmp({jc.set}, 'dev')) == 9 && isequal(jc(1).seeds, s.dev_seeds) && isequal(jc(end).seeds, s.fresh_seeds));

%% Landing (Part E): trunk = no landing, branch = separate run, contact holds the truth
sl = s;
sl.outage = 30;
sl.log_tau = 0:30;
sl.full_tau = [0 15 30];
ol = struct('t_loss', 30.0031, 't_draw', 70, 'trunk', 'P1');
B = wps_simulate(pg, wg, sl, 70005, wps_policies(s, {'P1', 'P1_L5'}), ests, ol);
U = wps_simulate(pg, wg, sl, 70005, wps_policies(s, {'P1_L5'}), ests, ol);
V = wps_simulate(pg, wg, sl, 70005, wps_policies(s, {'P1'}), ests, rmfield(ol, 'trunk'));
assert(isequal(B.pol(2).est, U.pol.est) && isequal(B.pol(1).est.A1.x_hat, V.pol.est.A1.x_hat));
assert(all(isnan(B.pol(1).x_true_land(:))) && all(isfinite(B.pol(2).x_true_land(:))));
xl = B.pol(2).x_true_land;
assert(all(xl(3:4, 2) == 0) && norm(xl(5:6, 2)) < 1e-6);
for e = {'E0', 'A1'}
    d = B.pol(2).est.(e{1}).x_hat_land - xl;
    assert(norm(d(3:4, 2)) < 0.05);
end
assert(~isfield(V.pol, 'x_true_land'));
