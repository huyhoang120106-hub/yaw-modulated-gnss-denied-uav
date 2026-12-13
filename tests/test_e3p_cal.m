% TEST_E3P_CAL Stage S5, ticket T-e0p1 follow-up (A): the in-flight drag calibration of the e0p competitor (director 2026-12-13).
%   1  mapping: cal (E3_DRAGFIT output) -> BCOEF / MCOEF per form (Q: BCOEF = 0.5 rho / c, MCOEF 0; M: both; L: MCOEF = mean c, no bluff
%      term); cal.ok = 0 keeps the nominal-law values and reports 'nominal'
%   2  end to end on planted data: a quadratic law c_true, random velocities and tilts: E3_DRAGFIT -> E3P_CAL_MAP gives BCOEF within 3 %
%      of 0.5 rho / c_true; the same pipeline with the DRAG law of E3P_MEAS reproduces the planted accelerations
%   3  the window: E3P_CAL collects the fixes inside [open, close) only, at the same block centring as E3G_POST, fits once at the first
%      call at or after the close, and E3P_STEP applies the coefficients to its drag fusion; hover data (no speed or heading change)
%      cannot calibrate: cal.ok = 0 and the flyer keeps the nominal values and says 'nominal'
%   4  the flyer: 'e0p' has the collector, 'e0p_def' has none; P3N_FLYER_CAL opens / closes the window; the log carries which values were used
% Random draws: dev block 92801-92850 (S5 unit checks only; this file takes 92830). No flight.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
dt = 1/pw.imu.rate;
g = pw.g;
rs = rand_stream(92830);
em = e3p_model(pw, c, p3, [0.2; -0.4; 0.1], n3.e3p, struct('drag_ctrl', 1, 'bcoef_from_dm', true, 'mcoef', 0));
ix = em.ix;
rho = em.rho;
b0 = [13.5; 17.3];
% The planted data of section 2 and its fit, shared by 2 and 3 (every %% section runs alone under runtests, bug L14)
n = 300;
ctrue = [0.045; 0.036];                            % 1/m: BCOEF = 0.5 rho / c = 13.6, 17.0 kg/m^2
wt = [-2; 1];
U = zeros(3, n); RB = zeros(3, 3, n); A = zeros(2, n);
for j = 1:n
    psi = 2*pi*stream_rand(rs, 1, 1);
    th = 0.3*(stream_rand(rs, 1, 1) - 0.5);
    ph = 0.3*(stream_rand(rs, 1, 1) - 0.5);
    Rz = [cos(psi), -sin(psi), 0; sin(psi), cos(psi), 0; 0, 0, 1];
    Ry = [cos(th), 0, sin(th); 0, 1, 0; -sin(th), 0, cos(th)];
    Rx = [1, 0, 0; 0, cos(ph), -sin(ph); 0, sin(ph), cos(ph)];
    RB(:, :, j) = Rz*Ry*Rx;
    U(:, j) = [12*(stream_rand(rs, 2, 1) - 0.5); 0];
    vb = RB(:, :, j).'*(U(:, j) - [wt; 0]);
    A(:, j) = -ctrue.*vb(1:2)*norm(vb);
end
gc = e1g_params(pw, wpr_params(pw));
cal = e3_dragfit(U, RB, A, gc, repmat(wt, 1, n));
[bc, mc, used] = e3p_cal_map(cal, b0, 0, em);

%% 1 mapping
m0 = 0;
calQ = struct('ok', true, 'form', 'Q', 'c', [0.040; 0.030]);
[bc, mc, used] = e3p_cal_map(calQ, b0, m0, em);
assert(max(abs(bc - 0.5*rho./calQ.c)) <= 1e-12 && mc == 0 && used == 1);
calM = struct('ok', true, 'form', 'M', 'c', [0.1 0.04; 0.2 0.03]);
[bc, mc, used] = e3p_cal_map(calM, b0, m0, em);
assert(max(abs(bc - 0.5*rho./calM.c(:, 2))) <= 1e-12 && abs(mc - 0.15) <= 1e-12 && used == 1);
calL = struct('ok', true, 'form', 'L', 'c', [0.3; 0.1]);
[bc, mc, used] = e3p_cal_map(calL, b0, m0, em);
assert(all(bc == 0) && abs(mc - 0.2) <= 1e-12 && used == 1);
[bc, mc, used] = e3p_cal_map(struct('ok', false), b0, 0.15, em);
assert(all(bc == b0) && mc == 0.15 && used == 0, 'cal.ok = 0 keeps the nominal values');
[bc, mc, used] = e3p_cal_map([], b0, 0.15, em);
assert(all(bc == b0) && mc == 0.15 && used == 0);
fprintf('test_e3p_cal 1: mapping Q / M / L and the nominal fallback\n');

%% 2 end to end on planted data
assert(cal.ok, 'the planted data calibrate');
eb = max(abs(bc./(0.5*rho./ctrue) - 1));
fprintf('test_e3p_cal 2: planted Q law: form %s, BCOEF %.2f %.2f (true %.2f %.2f), MCOEF %.3g, rel. error %.3f\n', cal.form, bc, 0.5*rho./ctrue, mc, eb);
assert(strcmp(cal.form, 'Q') && eb <= 0.03 && used == 1);
% the DRAG law of E3P_MEAS with these coefficients reproduces the planted accelerations (units: BCOEF in kg/m^2, rho in kg/m^3)
% (PX4 blends BCOEF_x, BCOEF_y elliptically and uses the same value on both axes, so the x / y difference of a calibration is lost, E0P_spec.md
% Section 6; the law is reproduced exactly when both axes are equal)
c2 = 0.04;
[bc2, mc2] = e3p_cal_map(struct('ok', true, 'form', 'Q', 'c', [c2; c2]), b0, 0, em);
emc = em; emc.bcoef = bc2; emc.mcoef = mc2;
j = 17;
R17 = RB(:, :, j);
q4 = [sqrt(1 + trace(R17))/2; 0; 0; 0];
q4(2:4) = [R17(3, 2) - R17(2, 3); R17(1, 3) - R17(3, 1); R17(2, 1) - R17(1, 2)]/(4*q4(1));
xs = zeros(ix.nx, 1);
xs(ix.nq) = q4/norm(q4);
xs(ix.nv) = U(:, j);
xs(ix.nw) = wt;
vb = R17.'*(U(:, j) - [wt; 0]);
h = e3p_meas('drag', xs, emc);
assert(max(abs(h - (-c2*vb(1:2)*norm(vb)))) <= 1e-9, 'E3P_MEAS drag law = the planted law (equal axes)');
% unequal axes: the elliptic blend is between the two single-axis laws
emc.bcoef = bc;
h = e3p_meas('drag', xs, emc);
ha = -ctrue.*vb(1:2)*norm(vb);
assert(max(abs(h - ha)./abs(ha)) <= 0.3, 'unequal axes: within the blend');

%% 3 the window and the step
% hover with GNSS fixes: the window collects fixes but the data carry no speed or heading change
psi0 = 0.7;
Rt = [cos(psi0), -sin(psi0), 0; sin(psi0), cos(psi0), 0; 0, 0, 1];
pos0 = [5; -3; -40];
ge = em.ge;
be = round(pw.imu.rate/p3.baro.rate);
sel = @(cc, i) cc{i};
zm0 = Rt.'*p3.mag.B_ned;
mk = @(k) struct('t', k*dt, 'k', k, 'gyro', zeros(3, 1), 'acc', [0; 0; -g], 'head', psi0, 'zb', sel({[], -pos0(3)}, 1 + (mod(k, be) == 0)), ...
    'zg', sel({[], pos0}, 1 + (mod(k, ge) == 0)), 'zv', sel({[], zeros(3, 1)}, 1 + (mod(k, ge) == 0)), 'zm', zm0);
[x, P, s] = e3p_init([0; 0; -g], psi0, pos0, -pos0(3), em);
assert(~isfield(s, 'cal'), 'no collector unless the flyer was made with one');
s.cal = e3p_cal([], 'init', gc, em);
s.cal = e3p_cal(s.cal, 'open', 4);
s.cal = e3p_cal(s.cal, 'close', 30);
assert(s.bcoef(1) == em.bcoef(1) && s.mcoef == em.mcoef && s.cal_used == 0);
for k = 1:round(32/dt)
    [x, P, s, info] = e3p_step(x, P, s, mk(k), em);
    if k == round(3/dt)
        assert(isempty(s.cal.T));
    end
end
nexp = numel(4:1/p3.gnss.rate:30 - 1/p3.gnss.rate);     % the fixes of [4, 30) s
fprintf('test_e3p_cal 3: window [4, 30) s collected %d fixes (%d expected), fitted %d, ok %d, used %d\n', numel(s.cal.T), nexp, s.cal.done, s.cal.res.ok, s.cal_used);
assert(abs(numel(s.cal.T) - nexp) <= 1 && s.cal.done && ~s.cal.res.ok && s.cal_used == 0);
assert(all(s.cal.T >= 4 & s.cal.T < 30));
% the fit result is applied to the drag fusion (planted calibration set by hand, as the step does at the close)
s2 = s;
s2.cal.new = true;
s2.cal.res = cal;
[x2, P2, s2] = e3p_step(x, P, s2, mk(round(32/dt) + 1), em);
[x2, P2, s2] = e3p_step(x2, P2, s2, mk(round(32/dt) + 2), em);
assert(s2.cal_used == 1 && max(abs(s2.bcoef - bc)) <= 1e-12 && s2.mcoef == mc, 'the step takes the calibration''s coefficients');

% the drag fusion uses s.bcoef: the same moving state and sensors with two coefficient sets give different wind updates
xa = x; xa(ix.nv) = [8; 0; 0]; xb = xa; Pa = P; Pb = P;
sa = s; sa.cal.win = [Inf, Inf]; sa.cal.done = true; sb = sa; sb.bcoef = 2*sa.bcoef;
for kk = 1:10
    [xa, Pa, sa] = e3p_step(xa, Pa, sa, mk(kk), em);
    [xb, Pb, sb] = e3p_step(xb, Pb, sb, mk(kk), em);
end
assert(norm(xa(ix.nw) - xb(ix.nw)) > 1e-6, 'the drag fusion uses the coefficients in s');

%% 4 the flyer
fcj = p3n_flyers('e0p', pw, p3);
fcd = p3n_flyers('e0p_def', pw, p3);
assert(isfield(fcj.n3p_over, 'cal') && fcj.n3p_over.cal && ~(isfield(fcd.n3p_over, 'cal') && fcd.n3p_over.cal));
wind = struct('mean', [3; 1; 0], 'sigma_u', 1);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 40, 'wind', wind, 'wind_nom', struct('mean', [3; 1; 0], 'sigma', 1), ...
    'truth_drag', 'mp', 'pre_fig8', true);
[S, C] = p3n_setup(pw, p3, mp, n3, 92831, 'e0p', [], cfg);
assert(isfield(S.F.s, 'cal'));
S.F = p3n_flyer_cal(S.F, 'open', 2);
assert(S.F.s.cal.win(1) == 2 && isinf(S.F.s.cal.win(2)));
S.F = p3n_flyer_cal(S.F, 'close', 9);
assert(S.F.s.cal.win(2) == 9);
S = p3n_advance(S, round(12/dt), C);
lg = p3n_flyer_log(S.F);
assert(isstruct(lg.cal) && isfield(lg.cal, 'used') && ischar(lg.cal.used));
fprintf('test_e3p_cal 4: e0p logs the used coefficients: ''%s'' (cal.ok %d, %d fixes)\n', lg.cal.used, S.F.s.cal.res.ok, numel(S.F.s.cal.T));
[Sd, Cd] = p3n_setup(pw, p3, mp, n3, 92831, 'e0p_def', [], cfg);
assert(~isfield(Sd.F.s, 'cal'));
Sd.F = p3n_flyer_cal(Sd.F, 'open', 2);                  % no collector: unchanged
lgd = p3n_flyer_log(Sd.F);
assert(isempty(lgd.cal));
disp('test_e3p_cal: pass');
