% TEST_TWS Script-based matlab.unittest tests for the tilt-wind separation analysis (analysis/tws_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_tws.m')
% (GNU Octave: run('tests/test_tws.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
p = params_default();
t = tws_params(p);
hp = obs_hover_point(p);
names19 = tws_state_names('const');
names22 = tws_state_names('ramp');
% Polynomial rotation, as TWS_LIE (same values on the unit sphere).
mdl_poly = obs_model_params(p);
mdl_poly.normalize_q = false;

%% Settings cite a source; four cases, two dips, two wind models
[untagged, n_values] = param_source_tags(fullfile(root, 'analysis', 'tws_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 20);
assert(isequal({t.cases.name}, {'T1', 'T2', 'T3', 'T4'}));
assert(isequal([t.cases.sweep], [false true false true]));
assert(isequal([t.cases.modulated], [false false true true]));
assert(isequal(t.sensor_sets, {'none', 'hanoi', '60'}));
assert(isequal(t.wind_models, {'const', 'ramp'}));
assert(abs(t.gram_T - 24) < 1e-12);

%% Magnetic field: unit vector with the requested dip and declination
for name = {'hanoi', '60'}
    B = tws_mag(t, name{1});
    m = t.(['mag_' name{1}]);
    assert(abs(norm(B) - 1) < 1e-14);
    assert(abs(asin(B(3)) - m.dip) < 1e-12);
    assert(abs(atan2(B(2), B(1)) - m.dec) < 1e-12);
end
assert(abs(t.mag_60.dip - pi/3) < 1e-12);

%% TWS_F is OBS_F for constant wind and drifts the wind by wd for the ramp
mdl = obs_model_params(p);
u.omega_m = hp.x0(14:16) + [0.01; -0.02; 0.3];
u.T = 1.05*hp.T;
x = hp.x0 + 0.01*sin(1:19).';
assert(norm(tws_f(x, u, mdl) - obs_f(x, u, mdl)) == 0);
wd = [0.1; -0.2; 0.05];
xd = tws_f([x; wd], u, mdl);
f19 = obs_f(x, u, mdl);
assert(numel(xd) == 22);
assert(norm(xd([1:16, 20:22]) - [f19(1:16); zeros(3, 1)]) == 0);
assert(norm(xd(17:19) - wd) == 0);
assert(isequal(names22(20:22), {'wd_N', 'wd_E', 'wd_D'}) && numel(names19) == 19);

%% TWS_LIE block 0 is the measurement Jacobian of OBS_H
cs = t.cases(4);
tl = t;
tl.lie_order = 1;
L = tws_lie(p, tl, cs, 'ramp', 'hanoi', t.wd0);
mdl = mdl_poly;
mdl.B = tws_mag(t, 'hanoi');
u.T = hp.T*(1 + t.mod_a*sin(t.mod_phase));
u.omega_m = hp.x0(14:16) + [0; 0; t.lie_yaw_rate];
sensors = {'acc', 'baro', 'qnorm', 'mag'};
ny = 8;
x0 = L.x0;
J = zeros(ny, 22);
h = 1e-6;
for j = 1:22
    e = zeros(22, 1);
    e(j) = h;
    J(:, j) = (obs_h(x0(1:19) + e(1:19), u, mdl, sensors) - obs_h(x0(1:19) - e(1:19), u, mdl, sensors))/(2*h);
end
O0 = L.O(1:ny, :);
assert(norm(O0 - J) < 1e-7*norm(J));

%% TWS_LIE block 1 is the gradient of the first time derivative of the outputs
cs = t.cases(4);
tl = t;
tl.lie_order = 1;
L = tws_lie(p, tl, cs, 'ramp', 'hanoi', t.wd0);
mdl = mdl_poly;
mdl.B = tws_mag(t, 'hanoi');
u.T = hp.T*(1 + t.mod_a*sin(t.mod_phase));
u.omega_m = hp.x0(14:16) + [0; 0; t.lie_yaw_rate];
sensors = {'acc', 'baro', 'qnorm', 'mag'};
x0 = L.x0;
% y1(x) = dh/dx f(x) along the flow (the thrust term depends on the known
% exosystem only, so its gradient in the unknown states is zero).
sel = [eye(19), zeros(19, 3)];
y1 = @(x) (obs_h(x(1:19) + 1e-5*sel*tws_f(x, u, mdl), u, mdl, sensors) ...
    - obs_h(x(1:19) - 1e-5*sel*tws_f(x, u, mdl), u, mdl, sensors))/2e-5;
J1 = zeros(8, 22);
h = 1e-4;
for j = 1:22
    e = zeros(22, 1);
    e(j) = h;
    J1(:, j) = (y1(x0 + e) - y1(x0 - e))/(2*h);
end
O1 = L.O(9:16, :);
assert(norm(O1 - J1) < 1e-4*norm(J1));

%% At order 2, TWS_LIE gives the Phase 1 rank of case (c) (OBS_SYMBOLIC: 15 of 19)
c = p.analysis.cases(3);
B = p.analysis.B_ned;
tl = t;
tl.lie_order = 2;
tl.lie_yaw_rate = c.yaw_rate;
tl.mag_hanoi.dip = asin(B(3));
tl.mag_hanoi.dec = atan2(B(2), B(1));
cs = struct('name', 'c', 'desc', '', 'sweep', true, 'modulated', false);
L = tws_lie(p, tl, cs, 'const', 'hanoi', zeros(3, 1));
assert(L.rank == 15);
assert(isequal(L.ranks, [7 13 15]));
tl.lie_order = t.lie_order;
L = tws_lie(p, tl, cs, 'const', 'hanoi', zeros(3, 1));
assert(L.rank == 15);

%% Without magnetometer the turned scene is unobservable: TWS_STRUCTURAL directions are in the null space
for k = 1:numel(t.cases)
    L = tws_lie(p, t, t.cases(k), 'ramp', 'none', t.wd0);
    d = tws_structural(L.x0, L.names);
    S = [d.pos, d.off(:, 1:2), d.yaw];
    assert(norm(S - L.null*(L.null.'*S)) < 1e-8);
    assert(L.rank == 22 - size(L.null, 2));
end

%% Null summary: structural parts counted, a tilt-wind direction reported as rest
x0 = [hp.x0; 0; 0; 0];
d = tws_structural(x0, names22);
s = tws_null_summary(orth([d.pos, d.off]), x0, names22, t.null_tol);
assert(s.dim == 5 && s.n_pos == 2 && s.n_off == 3 && s.n_yaw == 0 && isempty(s.rest));
assert(s.tilt < 1e-12 && s.ba < 1e-12 && s.wd < 1e-12);
% world tilt about N by theta, wind rate along E of g*theta
q0 = x0(7:10);
v = zeros(22, 1);
v(7:10) = quat_mult([0; 1; 0; 0], q0)/2;
v(21) = 1;
v = v/norm(v);
s = tws_null_summary(orth([d.pos, v]), x0, names22, t.null_tol);
assert(s.dim == 3 && s.n_pos == 2 && size(s.rest, 2) == 1);
assert(s.tilt > 0.1 && s.wd > 0.1 && s.ba < 1e-12);
assert(~isempty(strfind(s.lines{1}, 'tilt_N')) && isempty(strfind(s.lines{1}, 'tilt_E')));

%% Gramian: sensor parts add up, symmetric positive semidefinite (short horizon)
tg = t;
tg.gram_T = 0.2;
G = tws_gramian(p, tg, t.cases(4), 'ramp', 'hanoi');
W = zeros(22);
for i = 1:numel(G.sensors)
    W = W + G.Ws.(G.sensors{i});
end
assert(norm(W - G.W) <= 1e-12*norm(G.W));
assert(norm(G.W - G.W.') == 0);
assert(min(eig(G.W)) > -1e-9*max(eig(G.W)));
assert(isequal(G.sensors, {'acc', 'baro', 'qnorm', 'mag'}));
assert(abs(G.thrust(1) - hp.T) < 1e-9*hp.T);

%% Cost of the modulation and the gust check follow the closed forms
res = tws_run(p, '', 1, {'none'});
c = res.cost;
W = 2*pi*c.f;
assert(abs(c.z_amp(1, 1) - p.g*0.1/(2*pi*0.2)^2) < 1e-12);
assert(abs(c.z_amp(2, 3) - p.g*0.2/(2*pi)^2) < 1e-12);
assert(norm(c.vz_amp - c.z_amp.*W) < 1e-12);
assert(norm(c.x_amp - tan(hp.tilt)*c.z_amp) < 1e-12);
G = 4*t.gust_sigma^2*t.gust_tau./(1 + (W*t.gust_tau).^2);
assert(norm(c.sigma_tilt_gust - sqrt(G/t.gram_T)./(p.g*c.a./W)) < 1e-12);
assert(isempty(res.rows(1).lie) && isempty(res.rows(1).gram));

%% Tilt bound: unit information gives |c| = 2 per axis; the structural directions carry no tilt
x0 = [hp.x0; 0; 0; 0];
Gt = struct('x0', x0, 'names', {names22}, 'sensors', {{'acc'}});
Gt.Ws.acc = eye(22)*(t.noise.acc/p.analysis.gramian.y_sigma.acc)^2;
Gt.W = Gt.Ws.acc;
for mag = {'hanoi', 'none'}
    sig = tws_tilt_bound(Gt, p, t, mag{1});
    assert(norm(sig - [2; 2]) < 1e-12);
end
Gt.Ws.acc = 9*Gt.Ws.acc;
assert(norm(tws_tilt_bound(Gt, p, t, 'hanoi') - [2; 2]/3) < 1e-12);
d = tws_structural(x0, names22);
q0 = x0(7:10);
ct = zeros(4, 2);
for k = 1:4
    r = quat_mult(double((1:4).' == k), [q0(1); -q0(2:4)]);
    ct(k, :) = 2*r(2:3).';
end
assert(norm(ct.'*d.yaw(7:10)) < 1e-14);

%% Tilt bound: a tilt along an exactly uninformed direction is not separable, the other axis is unaffected
x0 = [hp.x0; 0; 0; 0];
q0 = x0(7:10);
dec = t.mag_hanoi.dec;
u = zeros(22, 1);
u(7:10) = quat_mult([0; cos(dec); sin(dec); 0], q0)/2;   % small turn about magnetic north
u = u/norm(u);
Gt = struct('x0', x0, 'names', {names22}, 'sensors', {{'acc'}});
Gt.Ws.acc = (eye(22) - u*u.')*(t.noise.acc/p.analysis.gramian.y_sigma.acc)^2;
sig = tws_tilt_bound(Gt, p, t, 'hanoi');
assert(isinf(sig(1)) && abs(sig(2) - 2) < 1e-12);
