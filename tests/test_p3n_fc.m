% TEST_P3N_FC The rivals of the run fc (analysis/staged/env/FC_criteria.md Section 2): P3N_WLAW, the variants of P3N_FLYERS, their build, the clean magnetometer, the tag 'fc'.
%   1  the constants and their class tags; an unknown key is refused
%   2  a variant differs from its base flyer in exactly the named setting; e2cm5, the oracles and mismatched pairs are refused
%   3  the build: the law is in the filter (and the gust prior), nothing else moves, the adaptive block has the base flyer's settings; the law stays constant while the filter runs
%   4  the clean magnetometer reaches e0p_def_cm only, and changes only its zm; 'our' gives an IAE flyer the calibration path of e2cm5
%   5  the tag names 139 x 13 flights and writes the v5 header
% Seed 92842 (dev block 92801-92850, mechanics only). No flight. Every section runs alone (L14, L22, L26).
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
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);     % TEST ONLY: hover sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
laws = {'q05', 'q10', 'med', 'pool'};
bases = {'e0cm5', 'iaer1005', 'vb5'};
seed = 92842;
base = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5));     % TEST ONLY: a short Dryden set-up, not flown

%% 1 constants
a = p3n_wlaw('med');
b = p3n_wlaw('pool');
assert(isequal(p3n_wlaw('q05'), struct('q', 0.05)) && isequal(p3n_wlaw('q10'), struct('q', 0.1)));
assert(isequal([a.sig a.T a.q], [0.6458 7.206 0.03418]) && isequal([b.sig b.T b.q], [0.7495 7.4598 0.05831]));
bad = p3_param_classes(fullfile(root, 'config', 'p3n_wlaw.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));
id = 'none';
try
    p3n_wlaw('best');
catch err
    id = err.identifier;
end
assert(strcmp(id, 'p3n_wlaw:key'), id);

%% 2 one change per variant
for ib = 1:3
    f0 = p3n_flyers(bases{ib}, pw, p3);
    for il = 1:4
        f1 = p3n_flyers([bases{ib} '_' laws{il}], pw, p3);
        assert(isequal(f1.wlaw, p3n_wlaw(laws{il})) && strcmp(f1.base, bases{ib}) && strcmp(f1.name, [bases{ib} '_' laws{il}]));
        assert(isequal(rmfield(f1, {'wlaw', 'base', 'name'}), rmfield(f0, 'name')), f1.name);
    end
end
f0 = p3n_flyers('iaer1005', pw, p3);
f1 = p3n_flyers('iaer1005_our', pw, p3);
assert(strcmp(f0.path, 'nm') && strcmp(f1.path, 'ours') && isequal(rmfield(f1, {'path', 'base', 'name'}), rmfield(f0, {'path', 'name'})));
f0 = p3n_flyers('e0p_def', pw, p3);
f1 = p3n_flyers('e0p_def_cm', pw, p3);
assert(f1.mag_clean && ~isfield(f0, 'mag_clean') && isequal(rmfield(f1, {'mag_clean', 'base', 'name'}), rmfield(f0, 'name')));
no = {'e2cm5_med', 'e2oi5_q05', 'e0cm5_our', 'e0p_def_our', 'iaer1005_cm', 'e0p_cm', 'e0p_def_q05', 'iaer1002_pool', 'e0cm5_best'};
for i = 1:numel(no)
    id = 'none';
    try
        p3n_flyers(no{i}, pw, p3);
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_flyers:name'), '%s: %s', no{i}, id);
end

%% 3 build and constancy
for ib = 1:3
    G0 = mk(bases{ib});
    ig = G0.em.ix.wg(1:2);
    for il = 1:4
        G = mk([bases{ib} '_' laws{il}]);
        wl = p3n_wlaw(laws{il});
        want = G0.em;
        if isfield(wl, 'sig')
            want.sig_h = wl.sig;
            want.tau_h = wl.T;
            want.P0(ig, ig) = wl.sig^2*eye(2);
            assert(abs(G0.em.P0(ig(1), ig(1)) - G0.em.sig_h^2) < 1e-12 && max(max(abs(G.P(ig, ig) - wl.sig^2*eye(2)))) < 1e-12, 'gust prior');
        end
        want.q_wbar = wl.q;
        assert(isequaln(G.em, want), '%s %s: another model value moved', bases{ib}, laws{il});
        assert(strcmp(G.name, [bases{ib} '_' laws{il}]) && isequaln(G.akf_set, G0.akf_set) && G0.em.q_wbar ~= wl.q);
        for k = 1:400
            zg = [];
            zv = [];
            if mod(k, G.em.gnss_every) == 0
                zg = [0; 0; 0];
                zv = [0; 0; 0];
            end
            sens = struct('t', k*G.em.dt, 'k', k, 'gyro', zeros(3, 1), 'acc', [0; 0; -p.g], 'head', 0, 'zb', [], 'zg', zg, 'zv', zv, 'zm', []);
            G = p3n_flyer_step(G, sens);
        end
        assert(isequal([G.em.sig_h G.em.tau_h G.em.q_wbar], [want.sig_h want.tau_h want.q_wbar]) && all(isfinite(G.x)), 'the constant law changed in the flight');
    end
end
G = mk('iaer1005_q05');
assert(G.akf_set.N_used(1) == 100, 'the journal window of iaer1005');

%% 4 clean magnetometer and our path
[Sa, Ca] = p3n_setup(pw, p3, mp, n3, seed, 'e0p_def', [], base);
[Sb, Cb] = p3n_setup(pw, p3, mp, n3, seed, 'e0p_def_cm', [], base);
assert(~isfield(Ca.sc, 'mag_clean') && Cb.sc.mag_clean && isequaln(rmfield(Cb.sc, 'mag_clean'), Ca.sc) && isequaln(Ca.D, Cb.D));
sa = p3n_sensors(Sa.Ss, Sa.x, Sa.f, 1, Ca.D, Ca.sc);
sb = p3n_sensors(Sb.Ss, Sb.x, Sb.f, 1, Cb.D, Cb.sc);
if isempty(sa.zm)                               % the magnetometer runs at a fraction of the step rate
    k = Sa.Ss.mag_every;
    sa = p3n_sensors(Sa.Ss, Sa.x, Sa.f, k, Ca.D, Ca.sc);
    sb = p3n_sensors(Sb.Ss, Sb.x, Sb.f, k, Cb.D, Cb.sc);
end
ideal = quat2rot_hamilton(Sb.x(7:10)).'*p3.mag.B_ned;
tol = p3.mag.lsb/2 + 1e-9;
assert(max(abs(sb.zm - ideal - Sb.Ss.s_mag*Cb.D.Nm(:, 1))) <= tol, 'the clean magnetometer is the field plus white noise');
assert(norm(sa.zm - ideal) > 3*norm(sb.zm - ideal) && isequaln(rmfield(sa, 'zm'), rmfield(sb, 'zm')), 'only zm changes');
[~, C1] = p3n_setup(pw, p3, mp, n3, seed, 'iaer1005', [], base);
[~, C2] = p3n_setup(pw, p3, mp, n3, seed, 'iaer1005_our', [], base);
[~, C3] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm5', [], base);
assert(isequal(C2.f8, C3.f8) && ~isequal(C1.f8, C3.f8) && ~isfield(C2.sc, 'mag_clean') && isequaln(C1.D, C2.D));

%% 5 tag
tdir = tempname();
mkdir(tdir);
T5 = s5_check('v5', tdir);
T = s5_check('fc', tdir);
fl = {'e2cm5', 'e0cm5_q05', 'e0cm5_q10', 'e0cm5_med', 'e0cm5_pool', 'iaer1005_q05', 'iaer1005_q10', 'iaer1005_med', 'iaer1005_pool', 'iaer1005_our', 'vb5_q05', 'vb5_pool', 'e0p_def_cm'};
assert(size(T, 1) == 1 + 139*13 && isequal(T(1, :), T5(1, :)) && isequal(T(2:14, 3).', fl));
if exist('OCTAVE_VERSION', 'builtin')
    confirm_recursive_rmdir(false, 'local');
end
rmdir(tdir, 's');
disp('test_p3n_fc: ALL PASS');
