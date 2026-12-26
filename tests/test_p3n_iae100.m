% TEST_P3N_IAE100 Stage S6, ticket W1 (analysis/staged/env/S6_criteria.md Sections 1-3, check A): the flyers iaer100 and iaert100 =
%   iaer / iaert with the IAE window N = 100 of the journal setting (Mohamed & Schwarz, J. Geodesy 73 (1999) p. 200), and the log of the
%   window actually used.
%   1  P3N_FLYERS: iaer100 / iaert100 equal iaer / iaert in every field except name and akf_mem (5); iaer, iaert, vb, vbt keep akf_mem 1
%   2  P3N_FLYER_MAKE builds the settings from the base name: the state windows are 100 epochs (iaer100) and round(100 s / step) per group
%      (iaert100); every other setting equals iaer's / iaert's; iaer, iaert, vb, vbt are built as before (20 epochs / 20 s, rho unscaled);
%      an unknown name still errors (akf3_settings:name)
%   3  the log: P3N_FLYER_LOG.akf_set carries the settings AS BUILT and the window read from the built state (N_used); P3N_LOG writes
%      env.akf_set at the first loss; a flyer without an adaptive block has none
%   4  planted bugs: a flyer built with the wrong memory (iaer100 at scale 1) and a settings struct with the wrong N are both caught by
%      the window check the test (and the S6 check A) use
%   5  S6_SEEDS: the 60 segments of S6_criteria Section 2 are distinct, in the segment table, QC-accepted, disjoint from RN_PRE_SEEDS,
%      from 92801-92850 and from the calibration / test blocks
% Seeds: none drawn (no flight, no random number); the filter inputs are TEST ONLY values. Every %% section runs alone (bug L14).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);   % TEST ONLY: hover sample
% the flyers as P3N_SETUP builds them, from the estimator-side inputs only (TEST ONLY draws); a memory scale given overrides akf_mem (planted bugs)
% keys: the names, bad1 = iaer100 at memory 1, bad2 = iaert100 at memory 1, bad3 = iaer100 at memory 2
specs = {'iaer', 'iaer', []; 'iaer100', 'iaer100', []; 'iaert', 'iaert', []; 'iaert100', 'iaert100', []; 'vb', 'vb', []; 'vbt', 'vbt', []; ...
    'e2cm', 'e2cm', []; 'bad1', 'iaer100', 1; 'bad2', 'iaert100', 1; 'bad3', 'iaer100', 2; 'unk1', 'iaer1000', []; 'unk2', 'iaeq100', []};   % the last two: a configuration of iaer100 handed to the constructor under an unknown name;
F = struct();
errid = struct();
for i = 1:size(specs, 1)
    cfgname = specs{i, 2};
    if strncmp(cfgname, 'unk', 3) || any(strcmp(cfgname, {'iaer1000', 'iaeq100'}))
        cfgname = 'iaer100';
    end
    fc = p3n_flyers(cfgname, pw, p3);
    if ~isempty(specs{i, 3})
        fc.akf_mem = specs{i, 3};
    end
    fc.n3e = n3.e3x;
    fc.n3p = n3.e3p;
    fc.u_drag = [0.3; -0.5; 0.8];
    fc.u_gust = [0.2; -0.1];
    fc.wbar_nom = [6; 3; 0];
    fc.sigma_nom = 1.5;
    fc.t_straight = 100;
    errid.(specs{i, 1}) = '';
    try
        F.(specs{i, 1}) = p3n_flyer_make(specs{i, 2}, pw, p3, c, fc, sens0);
    catch err
        errid.(specs{i, 1}) = err.identifier;
    end
end
win = @(F) [F.A.am.N, F.A.b.N, F.A.g.N];                      % the window of the built state
a0 = akf_params();
dt = F.iaer.em.dt;                                             % the filter step and the baro / GNSS steps (in dt) of the flyers
be = F.iaer.em.baro_every;
ge = F.iaer.em.gnss_every;
assert(dt > 0 && be >= 1 && ge >= 1);
sec = @(T) [round(T/dt), round(T/(be*dt)), round(T/(ge*dt))];  % the seconds reading, per group (accelerometer, baro, GNSS)
strip = @(s) rmfield(s, {'N_am', 'N_b', 'N_g', 'N_used'});

%% 1 the configurations
for pr = {{'iaer100', 'iaer'}, {'iaert100', 'iaert'}}
    f1 = p3n_flyers(pr{1}{1}, pw, p3);
    f0 = p3n_flyers(pr{1}{2}, pw, p3);
    assert(f1.akf_mem == 5 && f0.akf_mem == 1 && strcmp(f1.name, pr{1}{1}) && strcmp(f0.name, pr{1}{2}));
    assert(isequal(rmfield(f1, {'name', 'akf_mem'}), rmfield(f0, {'name', 'akf_mem'})), '%s equals %s except name and akf_mem', pr{1}{1}, pr{1}{2});
    assert(strcmp(f1.kind, 'akf3') && strcmp(f1.path, 'nm') && strcmp(f1.em.kd_meas, 'schmidt') && ~f1.post.e2 && ~f1.post.noise_adapt ...
        && f1.post.cal && strcmp(f1.post.cal_method, 'batch'));
end
for nm = {'iaer', 'iaert', 'vb', 'vbt'}
    fc = p3n_flyers(nm{1}, pw, p3);
    assert(fc.akf_mem == 1 && strcmp(fc.kind, 'akf3'), '%s unchanged', nm{1});
end
assert(akf_memory(a0, 5).iae_N == 100 && akf_memory(a0, 5).iae_T == 100, 'the memory scale 5 gives the journal window');

%% 2 the flyers as built
assert(isequal(win(F.iaer), [20 20 20]) && F.vb.A.am.rho == a0.vb_rho && F.vb.A.g.rho == a0.vb_rho);
assert(isequal(win(F.iaer100), [100 100 100]), 'iaer100: N = 100 epochs in every group');
assert(isequal(win(F.iaert), sec(20)) && abs(F.vbt.A.g.rho - a0.vb_rho^(ge*dt/a0.vb_dt_src)) < 1e-15);
assert(isequal(win(F.iaert100), sec(100)), 'iaert100: N = round(100 s / step) in every group');
assert(all(win(F.iaert100) == [round(100/dt), round(100/(be*dt)), round(100/(ge*dt))]));
% every other setting equals the base flyer's (rho is not scaled for an IAE flyer; the settings struct is compared field by field)
assert(isequal(strip(F.iaer100.akf_set), strip(F.iaer.akf_set)), 'iaer100: every field but N equals iaer');
assert(isequal(strip(F.iaert100.akf_set), strip(F.iaert.akf_set)), 'iaert100: every field but N equals iaert');
assert(F.iaer100.akf_set.rho_g == a0.vb_rho && F.iaer100.akf_set.n_iter == a0.vb_n_iter && F.iaer100.akf_set.alpha0 == a0.vb_alpha0);
% the four published flyers equal the settings AKF3_SETTINGS gives at the published AKF_PARAMS (unchanged behaviour)
for nm = {'iaer', 'iaert', 'vb', 'vbt'}
    s0 = akf3_settings(nm{1}, a0, F.(nm{1}).em);
    t = F.(nm{1}).akf_set;
    assert(isequal(rmfield(t, {'N_used', 'dt', 'baro_every', 'gnss_every'}), s0), '%s: the settings are the published ones', nm{1});
end
% the three published baselines of the 2D flyers are not touched: iaer's N_used is read from its state, vb has none
assert(isequal(F.iaer.akf_set.N_used, [20; 20; 20]) && all(isnan(F.vb.akf_set.N_used)));
assert(F.iaer100.akf_set.dt == dt && F.iaer100.akf_set.baro_every == be && F.iaer100.akf_set.gnss_every == ge);
% an unknown name still errors as before, with the same identifier
assert(strcmp(errid.unk1, 'akf3_settings:name') && strcmp(errid.unk2, 'akf3_settings:name'), 'an unknown flyer name still errors');
for nm = {'iaer', 'iaer100', 'iaert', 'iaert100', 'vb', 'vbt', 'e2cm', 'bad1', 'bad2', 'bad3'}
    assert(isempty(errid.(nm{1})) && isfield(F, nm{1}), 'built: %s', nm{1});
end

%% 3 the log
F100 = F.iaert100;
lg = p3n_flyer_log(F100);
assert(isequal(lg.akf_set, F100.akf_set) && isequal(lg.akf_set.N_used(:).', win(F100)));
Fe = F.e2cm;
assert(isempty(p3n_flyer_log(Fe).akf_set), 'a flyer without an adaptive block has no akf_set');
C = struct('dt', 0.005, 'D', struct('t_loss', 1));
S = struct('F', F100, 'x', [1; 2; 3; zeros(7, 1)], 'k', 0);
L = p3n_log([], [], C, 'init');
assert(isfield(L.env, 'akf_set') && isempty(L.env.akf_set));
L = p3n_log(L, S, C, 'loss');
assert(isequal(L.env.akf_set, F100.akf_set), 'env.akf_set written at the first loss');
% the 5f / 5g flyers write the field too (empty or as built): the log layout of the older flyers is otherwise unchanged
S.F = Fe;
Le = p3n_log(p3n_log([], [], C, 'init'), S, C, 'loss');
assert(isempty(Le.env.akf_set) && isempty(Le.env.akf));

%% 4 planted bugs: the wrong N is caught
good = [100 100 100];
chk = @(w, want) isequal(w, want);
Fbad = F.bad1;                                       % the memory scale forgotten: iaer100 built as iaer
assert(~chk([Fbad.A.am.N, Fbad.A.b.N, Fbad.A.g.N], good), 'planted: iaer100 at memory 1 (N = 20) is caught');
Fbad2 = F.bad2;
assert(~chk([Fbad2.A.am.N, Fbad2.A.b.N, Fbad2.A.g.N], sec(100)), 'planted: iaert100 at memory 1 (20 s) is caught');
Fbad3 = F.bad3;
assert(~chk([Fbad3.A.am.N, Fbad3.A.b.N, Fbad3.A.g.N], good), 'planted: memory 2 (N = 40) is caught');
assert(isequal(Fbad.akf_set.N_used(:).', [20 20 20]), 'the logged window shows the planted error, so a check can read it');
sb = F.iaer100.akf_set;
sb.N_am = 99;
assert(chk([F.iaer100.akf_set.N_am, F.iaer100.akf_set.N_b, F.iaer100.akf_set.N_g], good) && ~chk([sb.N_am, sb.N_b, sb.N_g], good), 'planted: N = 99 in the settings is caught');

%% 5 the S6 seeds
s = s6_seeds();
assert(numel(s) == 60 && numel(unique(s)) == 60 && all(s == round(s)));
fid = fopen(fullfile(root, 'data', 's3_segments.csv'));
C = textscan(fid, '%f %f %s %s %s %s %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);
fid = fopen(fullfile(root, 'data', 's3_qc.csv'));
Q = textscan(fid, '%f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);
[tf, k] = ismember(s, C{1});
assert(all(tf), 'in the segment table');
[tq, kq] = ismember(s, Q{1});
assert(all(tq) && all(Q{4}(kq) == 1), 'QC-accepted');
assert(isempty(intersect(s, rn_pre_seeds())) && isempty(intersect(s, 92801:92850)) && ~any(s >= 93201 & s <= 93800) && ~any(s >= 94001 & s <= 94600));
cl = C{3}(k);
assert(sum(strcmp(cl, 'light')) == 20 && sum(strcmp(cl, 'moderate')) == 20 && sum(strcmp(cl, 'strong')) == 20, '20 per class');
day = strcat(C{5}(k), '_', C{6}(k));
assert(numel(unique(day)) == 51, '51 distinct days (S6_criteria Section 2)');
assert(~any(strcmp(C{11}(k), 'test')), 'no test segment');

%% 6 the S5 gatherer knows the tag s6: 60 segments x the 10 flyers, no file needed (every row says "no file")
tdir = tempname();
mkdir(tdir);
addpath(fullfile(root, 'checks'));
T = s5_check('s6', tdir);
hd = T(1, :);
rows = T(2:end, :);
assert(size(rows, 1) == 600, '60 segments x 10 flyers');
fly = rows(:, strcmp(hd, 'flyer'));
sd = cell2mat(rows(:, strcmp(hd, 'seed')));
assert(isequal(unique(fly).', sort({'e2cm', 'e0cm', 'iaer', 'iaert', 'iaer100', 'iaert100', 'vb', 'vbt', 'e0p', 'e0p_def'})));
assert(isequal(sort(unique(sd)).', sort(s6_seeds())) && all(cell2mat(rows(:, strcmp(hd, 'exists'))) == 0));
assert(all(ismember({'akf_N_am', 'akf_N_b', 'akf_N_g', 'akf_Nu_am', 'akf_dt'}, hd)));
disp('test_p3n_iae100: pass');
