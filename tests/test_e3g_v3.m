% TEST_E3G_V3 E2 v3 (L28 fix; analysis/SO_LOI.md L28; the flyers e2cm3 / e0cm3): the sensor-only body z airspeed in E2's observed wind (E3_VBZ_FIXED), the
%   known tilt-dependent noise of the leaked vertical wind (E2_V3_NOISE) in the law fit (E2_WIND_LAW_V3), behind g.e2_v3.
%   REF   a flyer without the flag, or with it false, is bit-identical to the v2 base (tests/e3g_post_ref_v2.m = E3G_POST at bc4bb72): samples, law update, re-make;
%         the configurations of the existing flyers carry no v3 field; e2cm3 / e0cm3 = e2cm2 / e0cm2 + the three v3 fields
%   FIX   the fixed point converges, and with zero true vertical wind recovers the planted horizontal wind (1e-6 tight, 0.1 m/s with the flyer's 6 rounds)
%   SMP   the v3 sample is independent of the filter's wind states (planted perturbation of x(nwz), x(wbar), x(wg)); the v2 path is not
%   LAWE  the law update is E2_WIND_LAW_V3 with the known noise of the stored tilt
%   RMK   the L27 re-make of v3 is the fixed point with the calibrated model and the bias estimate
%   SHAPE shaped known noise: Dk, T_w = L_w / max(V, Vmin) with V the mean airspeed magnitude of the window's samples
%   NOISE r_w = tilt (ratio sigma_h)^2; the ratio is the MIL-F-8785C low-altitude sigma_w / sigma_u at the flight altitude
%   LAW   E2_WIND_LAW_V3 with zero known noise equals E2_WIND_LAW; with known coloured noise it is closer to the clean law (and the white floor is reported)
%   ISO   static scan: the v3 functions' arguments cannot carry the filter's state, their code names no wind state and no truth
%   MIS   the e2cm3 / e0cm3 flyers run a scripted mission; the ratio is set from the flight altitude
%   BUG   twelve deliberate bugs in copies of the files, each caught by its named check, the real files untouched
% Shared variables are in this preamble (every %% section runs alone under runtests, bugs L22 / L26). Seeds: dev block 92801-92850 (unit and mechanics only),
% this file takes 92831 (planted samples) and 92832 (law series). No flight. Values marked TEST ONLY are test settings, not mission values.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p2', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
em = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3.e3x);
ix = em.ix;
sh = numel(ix.nq) - numel(ix.th);
em_old = em;                                    % the model before a calibration: D2 20 % low (TEST ONLY)
em_old.dm.D2 = 0.8*em.dm.D2;
em_old.D2 = em_old.dm.D2;
dt = em.dt;
ge = em.gnss_every;
gv2 = e1g_params(pw, wpr_params(pw));           % the v2 settings of the E2 post block (as P3N_FLYER_MAKE builds them)
gv2.e2 = true; gv2.e2_obs = true; gv2.cal = false; gv2.cal_pre = false; gv2.t0 = 0; gv2.e2_reobs = false;
fc3 = p3n_flyers('e2cm3', pw, p3);
gv3 = gv2;
gv3.e2_v3 = fc3.post.e2_v3;                     % the shipped v3 settings
gv3.v3_iter = fc3.post.v3_iter;
gv3.v3_tol = fc3.post.v3_tol;
assert(fc3.post.v3_shape && fc3.post.v3_Vmin > 0);        % the shipped flyers use the shaped known noise
[~, gv3.v3_wratio] = mil_low_altitude(p3.wind.altitude, p3.wind.mil);
k_now = round(430/dt);                          % the law update: past T_min, not a block-end step
assert(mod(k_now - ge/2 + 1, ge) ~= 0 && 430 >= gv2.t0 + gv2.T_min);
% planted samples: nsmp attitudes (tilts up to about 0.4 rad), ground velocities and winds with zero vertical wind; the specific force the truth drag
% gives plus a planted bias estimate (what the accelerometer block mean would read)
nsmp = 60;
rs = rand_stream(92831);
Rs = zeros(3, 3, nsmp);
Q = zeros(4, nsmp);
Wt = zeros(2, nsmp);
Ug = zeros(3, nsmp);
Fm = zeros(2, nsmp);
ba_hat = [0.05; -0.04];
wi = [4; -2];
for i = 1:nsmp
    r = 0.25*stream_randn(rs, 3, 1);
    a = norm(r);
    Q(:, i) = [cos(a/2); sin(a/2)*r/a];
    Rs(:, :, i) = quat2rot_hamilton(Q(:, i));
    wi = 0.9*wi + 0.3*stream_randn(rs, 2, 1) + [0.4; -0.2];
    Wt(:, i) = wi;
    Ug(:, i) = [5; 1; 0.5] + 2*stream_randn(rs, 3, 1);
    fd = e3x_drag(Ug(:, i), Rs(:, :, i), [Wt(:, i); 0], em.dm, ones(3, 1), em.jac_floor);
    Fm(:, i) = fd(1:2)/em.m + ba_hat;
end
% law series: a clean horizontal wind (OU sigma 0.6 m/s, T 30 s) and the leak of a coloured vertical wind (OU sigma_wz, T_wz) along a slowly turning
% tilt direction with a time-varying tilt factor, per-sample known variance r = tilt * sigma_wz^2 (the form of E2_V3_NOISE) (TEST ONLY values)
nl = 10;
nt = 900;
tl = 0:nt - 1;
sig_l = 0.6; T_l = 30; Tw_l = 8; swz_l = 1.5;
Wc = cell(1, nl); Wl = cell(1, nl); rl = cell(1, nl);
rs2 = rand_stream(92832);
for is = 1:nl
    w2 = zeros(2, nt);
    for ax = 1:2
        w2(ax, :) = filter(sqrt(1 - exp(-2/T_l))*sig_l, [1 -exp(-1/T_l)], stream_randn(rs2, 1, nt));
    end
    wz = filter(sqrt(1 - exp(-2/Tw_l))*swz_l, [1 -exp(-1/Tw_l)], stream_randn(rs2, 1, nt));
    ph = 6*abs(stream_randn(rs2, 1, 1));
    ttl = 0.12*(1 + 0.9*sin(2*pi*tl/300 + ph));
    ang = stream_randn(rs2, 1, 1) + 0.3*sin(2*pi*tl/200);
    Wc{is} = w2;
    Wl{is} = w2 + [sqrt(ttl).*cos(ang).*wz; sqrt(ttl).*sin(ang).*wz];
    rl{is} = ttl*swz_l^2;
end

%% REF flag off = the v2 base, bit for bit; the configurations of the existing flyers
chk = 'REF';
e3v3_checks;
names = {'e3x0', 'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'iaer100', 'iaert100', 'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def', 'e2oi3', 'e2of3'};
for i = 1:numel(names)
    f = p3n_flyers(names{i}, pw, p3);
    assert(~isfield(f, 'post') || ~any(isfield(f.post, {'e2_v3', 'v3_iter', 'v3_tol', 'v3_wratio', 'v3_Tw', 'v3_shape', 'v3_Vmin', 'v3_Lw'})), 'REF: flyer %s carries a v3 field', names{i});
end
a2 = p3n_flyers('e2cm2', pw, p3);
a3 = p3n_flyers('e2cm3', pw, p3);
b2 = p3n_flyers('e0cm2', pw, p3);
b3 = p3n_flyers('e0cm3', pw, p3);
v3f = {'e2_v3', 'v3_iter', 'v3_tol', 'v3_shape', 'v3_Vmin'};
assert(isequal(rmfield(a3.post, v3f), a2.post) && isequal(rmfield(b3.post, v3f), b2.post), 'REF: e2cm3 / e0cm3 are not e2cm2 / e0cm2 plus the v3 fields');
assert(a3.vel && b3.vel && a3.post.e2_apply && ~b3.post.e2_apply && a3.post.e2_v3 && b3.post.e2_v3);
a3.name = 'x'; b3.name = 'x'; a3.post.e2_apply = false;
assert(isequal(a3, b3), 'REF: e2cm3 and e0cm3 differ in more than e2_apply');

%% FIX the fixed point recovers the planted wind
chk = 'FIX';
e3v3_checks;

%% SMP the sample does not read the filter's wind states
chk = 'SMP';
e3v3_checks;

%% LAWE the law update of the flyer
chk = 'LAWE';
e3v3_checks;

%% SHAPE the shaped known noise
chk = 'SHAPE';
e3v3_checks;

%% RMK the re-make
chk = 'RMK';
e3v3_checks;

%% NOISE the known variance and its ratio
chk = 'NOISE';
e3v3_checks;

%% LAW the law fit with known noise
chk = 'LAW';
e3v3_checks;

%% ISO static scan: no filter wind state and no truth in the v3 functions
files = {'e3_vbz_fixed.m', 'e2_v3_noise.m', 'e2_wind_law_v3.m'};
est = fullfile(root, 'estimator');
bad_tok = {'ix\.', 'nwz', 'wbar', '\<wg\>', 'em\.ix', '\<E\.x\>', 'F\.x\>', 'truth', 'truth_drag', 'p3n_params', 'x_true'};
ok_args = {'f2', 'U', 'R', 'dm', 'm', 'kd', 'g', 'tt', 'sig_h', 'ratio', 't', 'W', 'rw'};   % the only names a v3 function can be handed: sensor samples, model, settings
tdir = tempname();
mkdir(tdir);
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(f2, U, R, x)\ny = x(ix.nwz) + x(ix.wbar) + em.ix + truth; %% nwz in a comment is ignored\nend\n');
fclose(fid);
sets = {{est, files}, {tdir, {'planted.m'}}};
nhit = zeros(1, 2);
nargbad = zeros(1, 2);
for ps = 1:2
    for i = 1:numel(sets{ps}{2})
        txt = fileread(fullfile(sets{ps}{1}, sets{ps}{2}{i}));
        lines = regexp(txt, '\r?\n', 'split');
        sig = regexp(lines{1}, '=\s*\w+\(([^)]*)\)', 'tokens', 'once');
        if isempty(sig)
            sig = regexp(lines{1}, 'function\s+\w+\(([^)]*)\)', 'tokens', 'once');
        end
        args = strtrim(strsplit(sig{1}, ','));
        nargbad(ps) = nargbad(ps) + sum(~ismember(args, ok_args));
        for j = 2:numel(lines)
            code = lines{j};
            k = strfind(code, '%');
            if ~isempty(k)
                code = code(1:k(1) - 1);
            end
            for q = 1:numel(bad_tok)
                if ~isempty(regexp(code, bad_tok{q}, 'once'))
                    nhit(ps) = nhit(ps) + 1;
                    if ps == 1
                        fprintf('ISO: %s line %d names %s: %s\n', sets{ps}{2}{i}, j, bad_tok{q}, strtrim(lines{j}));
                    end
                end
            end
        end
    end
end
delete(pf);
rmdir(tdir);
fprintf('test_e3g_v3 ISO: %d files, %d state / truth names, %d arguments outside the allowed list; the scan finds %d and %d on the planted file\n', numel(files), nhit(1), nargbad(1), nhit(2), nargbad(2));
assert(nhit(1) == 0 && nargbad(1) == 0, 'ISO: a v3 function can reach the filter state or the truth');
assert(nhit(2) >= 3 && nargbad(2) >= 1, 'ISO: the scan does not find the planted names');

%% MIS the flyers run a scripted mission, the ratio comes from the flight altitude
seed = 92831;
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...   % TEST ONLY: as test_e3g_flyer
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));     % TEST ONLY
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
h_ft = p3.wind.altitude/p.wind.mil.ft;
rat = (p.wind.mil.a + p.wind.mil.b*h_ft)^p.wind.mil.e_s;
for nm = {'e2cm3', 'e0cm3'}
    R = p3n_mission(C0, seed, nm{1});
    po = R.S.F.post;
    fprintf('test_e3g_v3 MIS %s: regained %d, %d E2 samples, ratio %.4f\n', nm{1}, R.regained, numel(po.e2_t), po.g.v3_wratio);
    assert(R.regained && R.entered && po.g.e2_v3 && abs(po.g.v3_wratio - rat) <= 1e-12);
    assert(numel(po.e2_tt) == numel(po.e2_t) && numel(po.e2_t) > 5 && all(po.e2_tt >= 0 & po.e2_tt < 1));
    assert(all(isfinite(po.e2_W(:))) && all(isfinite(po.e2_Z)));
end

%% BUG deliberate bugs: each caught by its named check
mut = {
    'e3_vbz_fixed.m', 'wh = U(1:2) - R(1:2, :)*[va; vbz];', 'wh = U(1:2) + R(1:2, :)*[va; vbz];', 'FIX'
    'e3g_post.m', '[va, vbz] = e3_vbz_fixed(E.as/E.nb - ba(1:2), E.un, E.Rf, em.dm, em.m, kd, g);', ...
        'vb = R.''*(x(ix.nv) - ([x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh))); vbz = vb(3); va = e3_air_velocity(E.as/E.nb - ba(1:2), em.dm, em.m, kd, vbz, E.e2_va, g);', 'SMP'
    'e2_wind_law_v3.m', 'lsqnonneg(A, 1 - Dk(:)./D(:))', 'lsqnonneg(A, 1 + Dk(:)./D(:))', 'LAW'
    'e2_v3_noise.m', 'rw = tt.*(ratio*sig_h)^2;', 'rw = tt.*(sig_h)^2;', 'NOISE'
    'e3g_post.m', '[vi, zi] = e3_vbz_fixed(E.e2_F(:, i) - ba(1:2)', '[vi, zi] = e3_vbz_fixed(E.e2_F(:, i)', 'RMK'
    'e3g_post.m', 'v3 = e2 && isfield(g, ''e2_v3'') && g.e2_v3;', 'v3 = e2 && isfield(g, ''e2_v3'');', 'REF'
    'e3g_post.m', 'law = e2_wind_law_v3(E.e2_t, E.e2_W, gl, E.v3_rw);', 'law = e2_wind_law(E.e2_t, E.e2_W, g);', 'LAWE'
    'e3g_post.m', 'E.v3_Tw = g.v3_Lw/max(mean(E.e2_V), g.v3_Vmin);', 'E.v3_Tw = g.v3_Lw/max(mean(E.e2_V(1:end - 10)), g.v3_Vmin);', 'SHAPE'
    'e2_wind_law_v3.m', 'fk = @(L) 1 - exp(-L/g.v3_Tw);', 'fk = @(L) 1;', 'SHAPE'
    'e3g_post.m', 'E.e2_V(i) = norm([vi; zi]);', 'E.e2_V(i) = norm(vi);', 'RMK'
    'e3g_post.m', 'sig_h = E.e2_law.sig;', 'sig_h = em.sig_h;', 'LAWE'
    'e3g_post.m', 'E.e2_tt(end + 1) = E.Rf(1, 3)^2 + E.Rf(2, 3)^2;', 'E.e2_tt(end + 1) = E.Rf(3, 3)^2;', 'SMP'};
% the loop variable is ib: the check scripts run in this workspace and use i, is, ig
est = fullfile(root, 'estimator');
nc = 0;
for ib = 1:size(mut, 1)
    src = fileread(fullfile(est, mut{ib, 1}));
    assert(~isempty(strfind(src, mut{ib, 2})), 'BUG %d: the text to plant is not in %s', ib, mut{ib, 1});
    mt = strrep(src, mut{ib, 2}, mut{ib, 3});
    assert(~strcmp(mt, src));
    tdir = tempname();
    mkdir(tdir);
    fid = fopen(fullfile(tdir, mut{ib, 1}), 'w');
    fwrite(fid, mt);
    fclose(fid);
    addpath(tdir, '-begin');
    rehash;
    clear e3g_post e3_vbz_fixed e2_wind_law_v3 e2_v3_noise;
    lbl = {'NOT CAUGHT', 'caught'};
    chk = mut{ib, 4};
    caught = false;
    msg = '';
    try
        e3v3_checks;
    catch err
        caught = true;
        msg = strtok(err.message, newline);
    end
    rmpath(tdir);
    rehash;
    clear e3g_post e3_vbz_fixed e2_wind_law_v3 e2_v3_noise;
    delete(fullfile(tdir, mut{ib, 1}));
    rmdir(tdir);
    fprintf('test_e3g_v3 BUG %d (%s in %s): %s (%s)\n', ib, mut{ib, 4}, mut{ib, 1}, lbl{caught + 1}, msg);
    assert(caught, 'BUG %d in %s was not caught by check %s', ib, mut{ib, 1}, mut{ib, 4});
    nc = nc + 1;
end
% the real files again: the same checks pass once the plants are gone
for chk = {'FIX', 'SMP', 'RMK'}
    chk = chk{1};
    e3v3_checks;
end
fprintf('test_e3g_v3 BUG: %d of %d planted bugs caught, real files pass\n', nc, size(mut, 1));
assert(nc == size(mut, 1));
