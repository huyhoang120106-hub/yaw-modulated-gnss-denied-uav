% TEST_E3O_ORACLE Stage C0, ticket C0-1 (analysis/staged/env/C0_criteria.md Section 2): the 3D oracle flyers e2oi3 (O-init) and e2of3 (O-full).
%   1  isolation, static: the argument name orc (and calls of the e3o_* functions) appear in code only in estimator/e3o_*.m, p3n_flyer_step.m,
%      p3n_flyer_make.m (e3o_init), experiments/p3d/p3n_advance.m, p3n_orc.m; a planted file with each is found by the same scan
%   2  configuration: kind e3o, fc.oracle with the floors written here (NUMERIC), e2oi3 = e2cm in every other field, no real flyer has the
%      field oracle, p3n_flyers.m tags
%   3  isolation, run time: every non-oracle flyer handed an orc errors (p3n_flyer_step:orc); the oracle flyer accepts it; with orc = [] and
%      before the final-pass entry the oracle flyer is the e2cm flyer, bit for bit
%   4  O-init read on a synthetic orc: the one read at the first missed fix epoch, state / wind / drag / covariance written, nothing read
%      after (a different orc later changes nothing); a read check that sees a planted bug (state not written)
%   5  O-full: the wind slots equal the truth wind at every step of the outage, n_future counts them
%   6  a short scripted mission (TEST ONLY settings of test_p3n_mission 4): e2cm, e2oi3, e2of3 fly the same mission; the oracles equal e2cm
%      until the entry, read once after it, log r.params.mode = 'oracle' and r.oracle; e2cm's file has neither
% Seeds: 92820 (dev block 92801-92850, mechanics only, no result). No flight on GitHub; the filter inputs are TEST ONLY values.
% Every %% section runs alone (bug L14).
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
ix = e3x_index();                       % the filter's state layout (shared by the sections)
sh = numel(ix.nq) - numel(ix.th);
ge = round(pw.imu.rate/p3.gnss.rate);
% the floors of C0_criteria Section 2 ("written into the test, NUMERIC"): the test holds its own copy
FL = struct('p_pos', 1e-4, 'p_vel', 1e-4, 'p_att', 1e-8, 'p_ba', 1e-6, 'p_bg', 1e-10, 'p_wind', 1e-4, 'p_kd', 1e-6);
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);   % TEST ONLY: hover sample
cfg4 = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5), 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, ...                                    % TEST ONLY: as test_p3n_mission section 4
    'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
% a flyer as P3N_SETUP builds it, from the estimator-side inputs only (TEST ONLY draws)
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
real = {'e3x0', 'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'iaer100', 'iaert100', 'e0p', 'e0p_def'};   % non-oracle flyers (preamble: L14)
sens = struct('t', dt, 'k', 1, 'gyro', zeros(3, 1), 'acc', [0; 0; -p.g], 'head', 0, 'zb', [], 'zg', [], 'zv', []);   % TEST ONLY sample (preamble: L14)

%% 1 isolation, static
tdir = tempname();
mkdir(tdir);
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(F, orc)\ny = e3o_step(F, [], orc); %% orc in a comment is ignored\nend\n');
fclose(fid);
allow_orc = {fullfile('experiments', 'p3d', 'p3n_advance.m'), fullfile('experiments', 'p3d', 'p3n_orc.m'), fullfile('estimator', 'p3n_flyer_step.m')};
allow_fn = {fullfile('estimator', 'p3n_flyer_step.m'), fullfile('estimator', 'p3n_flyer_make.m')};
rx_orc = '(^|[^A-Za-z0-9])orc([^A-Za-z0-9]|$)';
rx_fn = 'e3o_';
dirs = {'config', 'model', 'wind', 'sensors', 'control', 'estimator', 'excitation', 'retrodiction', 'bound', 'analysis', 'experiments', 'checks', 'figures'};
files = {};
st = cellfun(@(d) fullfile(root, d), dirs, 'UniformOutput', false);
while ~isempty(st)
    d = st{end};
    st(end) = [];
    L = dir(d);
    for i = 1:numel(L)
        if strcmp(L(i).name, '.') || strcmp(L(i).name, '..')
            continue;
        end
        if L(i).isdir
            st{end + 1} = fullfile(d, L(i).name); %#ok<AGROW>
        elseif numel(L(i).name) > 2 && strcmp(L(i).name(end-1:end), '.m')
            files{end + 1} = fullfile(d, L(i).name); %#ok<AGROW>
        end
    end
end
assert(numel(files) > 300, 'the scan must see the code base');
nbad = 0;
nallowed = 0;
for pass = 1:2
    if pass == 1
        fl = files;
    else
        fl = {pf};
    end
    nh = 0;
    for i = 1:numel(fl)
        rel = strrep(fl{i}, [root filesep], '');
        isE3o = ~isempty(regexp(rel, ['^estimator' regexprep(filesep, '\\', '\\\\') 'e3o_[^/\\]*\.m$'], 'once'));
        ok_orc = isE3o || any(strcmp(rel, allow_orc));
        ok_fn = isE3o || any(strcmp(rel, allow_fn)) || any(strcmp(rel, allow_orc));
        lines = regexp(fileread(fl{i}), '\r?\n', 'split');
        for j = 1:numel(lines)
            code = lines{j};
            k = strfind(code, '%');
            if ~isempty(k)
                code = code(1:k(1) - 1);
            end
            h1 = ~isempty(regexp(code, rx_orc, 'once'));
            h2 = ~isempty(strfind(code, rx_fn));
            if (h1 && ~ok_orc) || (h2 && ~ok_fn)
                nh = nh + 1;
                if pass == 1
                    fprintf('test_e3o_oracle 1: %s line %d reaches the oracle: %s\n', rel, j, strtrim(lines{j}));
                end
            elseif pass == 1 && (h1 || h2)
                nallowed = nallowed + 1;
            end
        end
    end
    if pass == 1
        nbad = nh;
    else
        nplanted = nh;
    end
end
delete(pf);
rmdir(tdir);
fprintf('test_e3o_oracle 1: %d files scanned, %d lines outside the allowed files, %d lines inside; the scan finds %d on the planted file\n', numel(files), nbad, nallowed, nplanted);
assert(nbad == 0);
assert(nallowed >= 6, 'the allowed files do use the oracle names (the scan is not vacuous)');
assert(nplanted == 2, 'the planted file has two lines with the names (the signature and the call)');

%% 2 configuration
fa = p3n_flyers('e2cm', pw, p3);
for nm = {'e2oi3', 'e2of3'}
    fc = p3n_flyers(nm{1}, pw, p3);
    assert(strcmp(fc.kind, 'e3o') && strcmp(fc.name, nm{1}) && strcmp(fc.path, 'ours'));
    assert(fc.oracle.wfull == strcmp(nm{1}, 'e2of3') && fc.oracle.T_lp == 10);
    for f = fieldnames(FL).'
        assert(fc.oracle.(f{1}) == FL.(f{1}), 'floor %s differs from the test copy', f{1});
    end
    assert(isequal(fc.post, fa.post) && isequal(fc.em, fa.em), '%s is e2cm in post block and model', nm{1});
    assert(isequal(rmfield(fc, {'kind', 'name', 'oracle'}), rmfield(fa, {'kind', 'name'})), '%s differs from e2cm elsewhere', nm{1});
end
real = {'e3x0', 'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'iaer100', 'iaert100', 'e0p', 'e0p_def'};
for i = 1:numel(real)
    assert(~isfield(p3n_flyers(real{i}, pw, p3), 'oracle'), '%s has the field oracle', real{i});
end
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));
fprintf('test_e3o_oracle 2: e2oi3 / e2of3 = e2cm + fc.oracle; %d real flyers without the field; %d tagged values in p3n_flyers.m\n', numel(real), nval);

%% 3 isolation, run time
sens = struct('t', dt, 'k', 1, 'gyro', zeros(3, 1), 'acc', [0; 0; -p.g], 'head', 0, 'zb', [], 'zg', [], 'zv', []);
orc = c0_test_helper('orc', mp.pl);
ne = 0;
for i = 1:numel(real)
    F = mk(real{i});
    try
        p3n_flyer_step(F, sens, orc);
        msg = 'no error';
    catch err
        msg = err.identifier;
    end
    assert(strcmp(msg, 'p3n_flyer_step:orc'), '%s handed an orc: %s', real{i}, msg);
    ne = ne + 1;
    if ~strncmp(real{i}, 'e0p', 3)                     % (the e3p step needs the magnetometer fields of a full sample)
        Fq = p3n_flyer_step(F, sens, []);             % the empty argument and the old call are the same
        Fo = p3n_flyer_step(F, sens);
        assert(isequal(Fq.x, Fo.x) && isequal(Fq.P, Fo.P));
    end
end
Fa = mk('e2oi3');
Fb = p3n_flyer_step(Fa, sens, orc);                   % accepted (k = 1 is not a fix epoch: no read yet)
assert(~Fb.o.done);
% before the entry (orc = []) and with orc at the non-epoch steps the oracle flyer equals e2cm, bit for bit
Fc = mk('e2cm');
Fo = mk('e2oi3');
Fw = mk('e2of3');
for k = 1:ge - 1
    s = sens;
    s.k = k;
    s.t = k*dt;
    Fc = p3n_flyer_step(Fc, s);
    Fo = p3n_flyer_step(Fo, s, []);
    Fw = p3n_flyer_step(Fw, s, []);
    assert(isequal(Fc.x, Fo.x) && isequal(Fc.P, Fo.P) && isequal(Fc.x, Fw.x) && isequal(Fc.P, Fw.P));
end
fprintf('test_e3o_oracle 3: %d real flyers refuse orc (p3n_flyer_step:orc); e2oi3 / e2of3 = e2cm for %d steps without orc\n', ne, ge - 1);

%% 4 O-init: the one read on a synthetic orc
orc = c0_test_helper('orc', mp.pl);
Fo = mk('e2oi3');
Fn = mk('e2oi3');                                      % the same flyer, never handed an orc, for the planted-bug check
for k = 1:ge
    s = sens;
    s.k = k;
    s.t = k*dt;
    Fo = p3n_flyer_step(Fo, s, orc);
    Fn = p3n_flyer_step(Fn, s, []);
    if k < ge
        assert(~Fo.o.done && isequal(Fo.x, Fn.x), 'no read before the first missed epoch');
    end
end
o = Fo.o;
assert(o.done && o.n_read == 1 && o.n_future == 0 && o.k_read == ge && abs(o.t_read - ge*dt) < 1e-12);
e = c0_test_helper('err', Fo, orc);
assert(max(e) <= 1e-6, 'read errors %s', mat2str(e));
assert(max(o.e_read) <= 1e-6);
assert(max(c0_test_helper('err', Fn, orc)) > 1e-3, 'planted bug: a flyer that did not read must be seen by the check');
x = Fo.x;
assert(norm(x(ix.nrest(1:3)) - orc.ba) <= 1e-12 && norm(x(ix.nrest(4:6)) - orc.bg) <= 1e-12);
tot = [x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh);
assert(norm(tot - orc.wlp) <= 1e-12 && all(x(ix.wg + sh) == 0) && norm(o.w_read - orc.wlp) <= 1e-12 && norm(o.wlp_read - orc.wlp) <= 1e-12);
assert(all(x(ix.kd + sh) == 1));
s = Fo.em.m/mp.pl.m;
assert(isequal(Fo.em.dm.D2, Fo.em.D2) && norm(Fo.em.dm.D2 - mp.pl.D2*s, 'fro') <= 1e-12*norm(mp.pl.D2, 'fro') && norm(Fo.em.dm.D1 - mp.pl.D1*s, 'fro') <= 1e-12*max(1, norm(mp.pl.D1, 'fro')) ...
    && norm(Fo.em.dm.d0 - mp.pl.d0(:)*s) <= 1e-12*max(1, norm(mp.pl.d0)));
% the covariance: floors on the diagonal, the written states decorrelated from everything else, symmetric
P = Fo.P;
ig = [ix.p, ix.v, ix.th, ix.ba, ix.bg, ix.wbar, ix.wg, ix.wz, ix.kd];
oth = setdiff(1:ix.n, ig);
assert(max(max(abs(P(ig, oth)))) == 0 && norm(P - P.', 'fro') <= 1e-12*norm(P, 'fro'));
dg = diag(P);
assert(all(abs(dg(ix.p) - FL.p_pos) < 1e-9*FL.p_pos) && all(abs(dg(ix.v) - FL.p_vel) < 1e-9*FL.p_vel) && all(abs(dg(ix.th) - FL.p_att) < 1e-9*FL.p_att));
assert(all(abs(dg(ix.ba) - FL.p_ba) < 1e-9*FL.p_ba) && all(abs(dg(ix.bg) - FL.p_bg) < 1e-9*FL.p_bg));
assert(all(abs(dg([ix.wbar, ix.wz]) - FL.p_wind) < 1e-9*FL.p_wind) && all(abs(dg(ix.kd) - FL.p_kd) < 1e-9*FL.p_kd));
assert(all(abs(dg(ix.wg) - [Fo.em.sig_h; Fo.em.sig_h; Fo.em.sig_v].^2) < 1e-9));
% nothing read after: a different orc afterwards, or none, gives the same flyer, bit for bit
orc2 = orc;
orc2.p = orc.p + 5;
orc2.w = orc.w + 3;
orc2.wlp = orc.wlp - 2;
orc2.ba = orc.ba + 1;
for k = ge + 1:2*ge + 3
    s = sens;
    s.k = k;
    s.t = k*dt;
    Fp = p3n_flyer_step(Fo, s, orc2);
    Fq = p3n_flyer_step(Fo, s, []);
    assert(isequal(Fp.x, Fq.x) && isequal(Fp.P, Fq.P), 'O-init read something after its read (step %d)', k);
    Fo = Fq;
end
assert(Fo.o.n_read == 1 && Fo.o.t_read == ge*dt && Fo.o.n_future == 0);
% a fix at the epoch is no loss: no read
Fz = mk('e2oi3');
for k = 1:ge
    s = sens;
    s.k = k;
    s.t = k*dt;
    if k == ge
        s.zg = [0; 0; 0];
        s.zv = [0; 0; 0];
    end
    Fz = p3n_flyer_step(Fz, s, orc);
end
assert(~Fz.o.done && Fz.o.n_read == 0);
fprintf('test_e3o_oracle 4: O-init read at step %d, errors %s (<= 1e-6), once; the planted no-read flyer shows %.3g m\n', o.k_read, mat2str(e, 3), max(c0_test_helper('err', Fn, orc)));

%% 5 O-full: the future wind at every outage step
orc = c0_test_helper('orc', mp.pl);
Ff = mk('e2of3');
nout = 0;
for k = 1:3*ge
    s = sens;
    s.k = k;
    s.t = k*dt;
    ok = orc;
    ok.w = [2 + 0.01*k; -1 + 0.02*k; 0.1*sin(k)];     % the truth wind of each step (it changes every step)
    Ff = p3n_flyer_step(Ff, s, ok);
    if k >= ge
        nout = nout + 1;
        x = Ff.x;
        tot = [x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh);
        assert(norm(tot - ok.w) <= 1e-12, 'step %d: filter wind differs from the truth wind', k);
        iw = [ix.wbar, ix.wg, ix.wz];
        assert(all(abs(diag(Ff.P(iw, iw)) - FL.p_wind) < 1e-9*FL.p_wind) && max(max(abs(Ff.P(iw, setdiff(1:ix.n, iw))))) == 0);
    else
        assert(~Ff.o.done && Ff.o.n_future == 0);
    end
end
assert(Ff.o.done && Ff.o.n_read == 1 && Ff.o.n_future == nout && Ff.o.k_read == ge);
assert(Ff.o.ew_post_max <= 1e-6 && Ff.o.ew_pre_max > 1e-3, 'the error before the write is the wind change of a step, after it zero');
assert(norm(Ff.o.wlp_read - orc.wlp) <= 1e-12, 'the read itself used the low-pass wind');
fprintf('test_e3o_oracle 5: O-full wind = truth wind on %d outage steps; max error after the write %.2e, before %.3g m/s\n', nout, Ff.o.ew_post_max, Ff.o.ew_pre_max);

%% 6 a short scripted mission: e2cm, e2oi3, e2of3
names = {'e2cm', 'e2oi3', 'e2of3'};
Rr = cell(1, 3);
rr = cell(1, 3);
for i = 1:3
    t0 = tic;
    Rr{i} = p3n_mission(struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg4), 92820, names{i});
    rr{i} = p3n_result(Rr{i}, names{i});
    fprintf('test_e3o_oracle 6: %s flew %.1f s of mission in %.1f s wall, entered %d\n', names{i}, Rr{i}.S.k*dt, toc(t0), Rr{i}.entered);
    assert(Rr{i}.entered && rr{i}.regained);
end
assert(strcmp(rr{1}.params.mode, 'flyer') && ~isfield(rr{1}, 'oracle'), 'the real flyer''s file has neither the label nor the field');
for i = 2:3
    r = rr{i};
    o = r.oracle;
    assert(strcmp(r.params.mode, 'oracle') && o.done && o.n_read == 1);
    te = Rr{i}.events.t_entry;
    assert(isequaln(Rr{i}.events, Rr{1}.events), 'the mission events do not depend on the flyer up to the entry');
    assert(o.t_read > te && o.t_read - te <= ge*dt + 1e-9 && mod(round(o.t_read/dt), ge) == 0, 't_read %.4f vs entry %.4f', o.t_read, te);
    assert(max(o.e_read) <= 1e-6 && norm(o.w_read - o.wlp_read) <= 1e-12);
    % equal to e2cm until the read: the estimate minus the truth of the 1 Hz log, every sample before the entry
    n = find(r.env.t + r.t_loss < te - 1e-9);
    assert(numel(n) > 30 && isequaln(r.env.ev(:, n), rr{1}.env.ev(:, n)) && isequaln(r.env.Pp(:, n), rr{1}.env.Pp(:, n)) && isequaln(r.env.pt(:, n), rr{1}.env.pt(:, n)), ...
        '%s differs from e2cm before the final-pass entry', names{i});
end
assert(rr{2}.oracle.n_future == 0, 'O-init: no future wind');
nS = Rr{3}.S.k - rr{3}.oracle.k_read + 1;
assert(rr{3}.oracle.n_future == nS, 'O-full: one write per step from the read to the end (%d vs %d)', rr{3}.oracle.n_future, nS);
assert(rr{3}.oracle.ew_post_max <= 1e-6);
fprintf('test_e3o_oracle 6: reads at %.3f (O-init) and %.3f (O-full) after the entry at %.3f; O-full wrote the wind on %d steps, max error after the write %.2e\n', ...
    rr{2}.oracle.t_read, rr{3}.oracle.t_read, Rr{2}.events.t_entry, rr{3}.oracle.n_future, rr{3}.oracle.ew_post_max);

%% 7 the read against an independent record of the truth (TEST ONLY: the entry is declared at step k_e by hand, on a short straight flight)
%   O-init: the wind slots equal the mean of the truth wind of the last 10 s recorded step by step here; position / velocity / attitude errors of the
%   filter at the read <= 1e-6. O-full: the accelerometer x, y the filter predicts at the written state equal the noise-free accelerometer of the
%   sensor model (the biases, drag law and wind are the truth's)
cfg7 = struct('mode', 'flyer', 'c', c, 'T_draw', 20, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5), 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 11.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6));      % TEST ONLY: straight at 5 m/s from 11 s
k_e = round(12/dt);
for nm = {'e2oi3', 'e2of3'}
    [S, C] = p3n_setup(pw, p3, mp, n3, 92820, nm{1}, [], cfg7);
    assert(C.oracle && C.nlp == round(10/dt));
    hist = zeros(3, k_e + 3*ge);
    while ~S.F.o.done && S.k < size(hist, 2)
        S = p3n_advance(S, S.k + 1, C);
        hist(:, S.k) = S.wtot;
        if S.k == k_e
            S.k_entry = S.k;                              % TEST ONLY: the final-pass entry declared by hand
        end
        assert(S.k <= k_e || S.F.o.n_read <= 1);
    end
    o = S.F.o;
    assert(o.done && o.k_read > k_e && o.k_read - k_e <= ge && mod(o.k_read, ge) == 0, 'read at step %d, entry %d', o.k_read, k_e);
    ix = S.F.em.ix;
    sh = numel(ix.nq) - numel(ix.th);
    x = S.F.x;
    % what the filter holds against the simulator's own state (this test may read the truth)
    q = x(ix.nq);
    et = [norm(x(ix.np) - S.x(1:3)); norm(x(ix.nv) - S.x(4:6)); 2*acos(min(abs(q.'*S.x(7:10)), 1))];
    assert(max(et) <= 1e-6, 'read errors %s', mat2str(et));
    wl = mean(hist(:, o.k_read - C.nlp + 1:o.k_read), 2);
    tot = [x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh);
    [hm, ~] = e3x_meas(x, S.F.em);
    ie = C.D.ie;
    dT = pw.imu.temp.dT*min(max((o.k_read*dt - C.D.t_loss)/pw.outage.duration, 0), 1);
    anf = S.f + ie.Sa*S.f + ie.ba0 + ie.ca*dT;            % the noise-free accelerometer of the sensor model
    if strcmp(nm{1}, 'e2oi3')
        assert(norm(o.wlp_read - wl) <= 1e-9*max(1, norm(wl)) && norm(tot - wl) <= 1e-9*max(1, norm(wl)), 'low-pass %s vs %s', mat2str(tot, 6), mat2str(wl, 6));
        assert(o.n_future == 0);
    else
        assert(norm(tot - S.wtot) <= 1e-12 && o.n_future >= 1);
        eh = norm(hm(1:2) - anf(1:2));
        fprintf('test_e3o_oracle 7: O-full accelerometer x, y predicted at the written state minus the noise-free sensor: %.2e m/s^2 (|acc| %.3g)\n', eh, norm(anf(1:2)));
        assert(eh <= 1e-3, 'the biases / drag / wind written do not reproduce the accelerometer');
    end
    fprintf('test_e3o_oracle 7: %s read at step %d (entry declared at %d); filter minus simulator at the read: %.2e m, %.2e m/s, %.2e rad\n', nm{1}, o.k_read, k_e, et);
end
disp('test_e3o_oracle: pass');
