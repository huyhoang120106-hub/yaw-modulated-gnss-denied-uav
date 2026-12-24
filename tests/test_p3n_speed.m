% TEST_P3N_SPEED The stage SPEED (analysis/staged/env/SPEED_criteria.md): a flyer's final pass at another speed, or at the speed it chooses itself.
%   1  the names '<flyer>_v05' ... '_va': the estimator's configuration is the flyer's own, bit for bit; the oracle and doubled suffixes are refused; the 33 flyers of the run
%   2  the plan (P3N_SPEED_PLAN): the tilt is that of the flyer's own drag model, feasibility and choice in calm, tail and head wind, the slowest speed when nothing is feasible;
%      a larger learned gust sigma shortens the predicted distance; a flyer without a distance prediction takes the fastest feasible speed
%   3  the export with corr = true: a flight more than W/2 off the line is lost from there on, and nothing changes when it stays inside
%   4  a short closed-loop mission (mechanics only): old flyer without the option; '_va' the same flight until the decision, then the speed it chose, continuous reference, the tables of tag 'spd'
%   5  the waiting reference in a strong synthetic head wind: the reference stays within reach of a drone that cannot hold 14 m/s
%   6  static: the plan reads no truth
% Seeds 92844, 92845 (dev block 92801-92850, mechanics only). Every section runs alone (L14, L22, L26).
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
g = n3.pass;
s0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', []);
mcfg = @(w, h) struct('mode', 'flyer', 'c', c, 'T_draw', 200, 'wind', struct('mean', [w(1); w(2); 0], 'sigma_u', 0.5), 'wind_nom', struct('mean', [w(1); w(2); 0], 'sigma', 0.5), ...
    't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...        % TEST ONLY
    'mis', struct('Tfwd', 30, 'loops', [1 1], 'horizon', h, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));           % TEST ONLY

%% 1 names and configuration
F = spd_flyers();
assert(numel(F) == 33 && numel(unique(F)) == 33 && strcmp(F{end}, 'e2cm5_va'));
for i = 1:numel(F)
    f = p3n_flyers(F{i}, pw, p3);
    k = find(F{i} == '_', 1, 'last');
    b = p3n_flyers(F{i}(1:k - 1), pw, p3);
    assert(strcmp(f.name, F{i}) && f.pass.auto == strcmp(F{i}(k:end), '_va') && (f.pass.auto || any(f.pass.v == g.grid)));
    if ~isfield(b, 'base')
        assert(strcmp(f.base, F{i}(1:k - 1)));
        b.base = f.base;
    end
    assert(isequaln(rmfield(f, {'pass', 'name'}), rmfield(b, 'name')), '%s: the estimator changed', F{i});
end
no = {'e2oi5_v08', 'e2cm5_v08_v11', 'e2cm5_va_v05', 'e2cm5_v09', 'nobody_v08'};
for i = 1:numel(no)
    id = 'none';
    try
        p3n_flyers(no{i}, pw, p3);
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_flyers:name'), '%s: %s', no{i}, id);
end
assert(~isfield(p3n_flyers('e2cm5', pw, p3), 'pass') && ~isfield(p3n_flyers('iaer1005_q10', pw, p3), 'pass'));

%% 2 the plan
F2 = c0_test_helper('flyer', 'e2cm5', pw, p3, c, n3, s0);
g2 = g;
g2.T_max = 6;                               % TEST ONLY: a short roll is enough for the order of the distances
g2.W = [2 3];                               % [m] TEST ONLY: reached within g2.T_max
ix = F2.em.ix;
sh = numel(ix.nq) - numel(ix.th);
iw = ix.wbar + sh;
F2.P(ix.p(1:2), :) = 0;
F2.P(:, ix.p(1:2)) = 0;                     % TEST ONLY: the position is known, so the bound starts at zero
F2.P(ix.v(1:2), ix.v(1:2)) = 0.3^2*eye(2);  % TEST ONLY
F2.x(iw) = [0; 0];
q = p3n_speed_plan(F2, [1; 0], g2);
assert(isequal(q.v, g.grid) && isequal(size(q.D), [4 2]));
% the tilt from the flyer's own drag model, computed here
dm = F2.em.dm;
K = diag(F2.x(ix.kd + sh));
for i = 1:4
    vg = [g.grid(i) + g.k_gust*F2.em.sig_h; 0; 0];
    R = a3_trim(dm.D1*K, dm.D2*K, F2.em.m, F2.em.g, vg, atan2(0, 1));
    assert(abs(q.tilt(i) - acos(R(3, 3))) < 1e-6);
end
assert(all(diff(q.tilt) > 0) && isequal(q.feas, q.tilt <= g.tilt_max));
assert(all(abs(q.D(:) - reshape(diag(g.grid)*q.t, [], 1)) < 1e-9) && all(all(diff(q.D) > 0)) && all(q.t(:, 2) > q.t(:, 1)), 'faster is farther, a wider corridor is farther');
ff = find(q.feas, 1, 'last');
assert(isequal(q.v_sel, g.grid(ff)*[1 1]));
Fw = F2;
Fw.x(iw) = [-6; 0];                         % TEST ONLY: head wind
qh = p3n_speed_plan(Fw, [1; 0], g2);
Fw.x(iw) = [6; 0];                          % TEST ONLY: tail wind
qt = p3n_speed_plan(Fw, [1; 0], g2);
Fw.x(iw) = [-30; 0];                        % TEST ONLY: nothing can be held
qn = p3n_speed_plan(Fw, [1; 0], g2);
assert(sum(qh.feas) < sum(qt.feas) && qh.v_sel(1) < qt.v_sel(1) && all(abs(qh.va - (g.grid + 6)) < 1e-12));
assert(~any(qn.feas) && isequal(qn.v_sel, [5 5]));
Fs = F2;
Fs.em.sig_h = 3*F2.em.sig_h;                % the field E2 writes its identified law to (E3G_POST)
qs = p3n_speed_plan(Fs, [1; 0], g2);
assert(qs.sig > q.sig && all(qs.D(:, 2) <= q.D(:, 2)) && any(qs.D(:, 2) < q.D(:, 2)) && all(qs.tilt > q.tilt), 'a gustier law: shorter and steeper');
for nm = {'iaer1005_q10', 'vb5', 'e0p_def_cm', 'e0p_def_hd'}
    Fr = c0_test_helper('flyer', nm{1}, pw, p3, c, n3, s0);
    qr = p3n_speed_plan(Fr, [1; 0], g2);
    assert(all(isnan(qr.D(:))) && any(qr.feas) && isequal(qr.v_sel, g.grid(find(qr.feas, 1, 'last'))*[1 1]), nm{1});
end

%% 3 leaving the corridor
xp = p3n_export_params();
xc = xp;
xc.corr = true;
t = 1:60;
n = numel(t);
e = struct('t', t, 'pt', [5*t; zeros(1, n)], 'ev', [NaN(2, n); 0.05*t; zeros(1, n)], 'Pp', [NaN(3, n); ones(1, n); zeros(1, n); ones(1, n)], ...
    'e', [NaN(1, n); 0.05*t], 'kd', NaN(4, n), 'd', 5*t);     % TEST ONLY: planted straight flight, error 3 m at the end
qa = p3n_export_eval(e, 1, 10, [20 50], 'entry', xp);
qb = p3n_export_eval(e, 1, 10, [20 50], 'entry', xc);
assert(isequaln(qa, qb), 'inside the corridor nothing changes');
e.pt(2, t >= 30) = 12;                      % TEST ONLY: blown 12 m off the line at 30 s
qa = p3n_export_eval(e, 1, 10, [20 50], 'entry', xp);
qb = p3n_export_eval(e, 1, 10, [20 50], 'entry', xc);
ic = 40;                                    % the largest scale: bound 4 x 2.45 m = 9.8 m, no own stop in W 20
assert(qa.cen(1) == 1 && qb.cen(1) == 0 && abs(qb.L(1) - norm([5*20; 12])) < 1e-9 && qb.cen(2) == 1, 'lost at 30 s in the 20 m corridor only');
assert(qa.st(2*ic) == 0 || isnan(qa.st(2*ic)));
assert(qb.st(2*ic) == 1, 'the stop rule counts it as lost');
assert(isequaln(qa.st(2*numel(xp.CF) + 1:end), qb.st(2*numel(xp.CF) + 1:end)));

%% 4 a short mission, mechanics only
C1 = C0;
C1.cfg = mcfg([-2 1], 15);
Ra = p3n_mission(C1, 92844, 'e2cm5');
C1.cfg.pass = struct('horizon', 15);        % TEST ONLY
Rv = p3n_mission(C1, 92844, 'e2cm5_va');
assert(~isfield(Ra, 'speed') && ~isfield(Ra.S.mis, 'gov') && isempty(Ra.C.pass) && Ra.entered && Rv.entered);
sp = Rv.speed;
assert(sp.auto && sp.v_pass == sp.plan.v_sel(1) && any(sp.v_pass == g.grid) && abs(sp.t_speed - Rv.events.t_cal_end - g.delay) < 0.02);
ta = Ra.S.tr;
tv = Rv.S.tr;
k = find(ta.t > 0 & ta.t <= sp.t_speed);
assert(numel(k) > 50 && isequal(ta.p(:, k), tv.p(:, k)) && isequal(ta.pf(:, k), tv.pf(:, k)), 'the same flight until the decision');
s = Rv.S.mis.seg;
if sp.v_pass ~= 5
    m0 = Rv.S.mis;
    m0.seg = s(1:end - 1, :);               % the reference without the change of speed
    a = p3n_ref(sp.t_speed - 1e-6, m0, Rv.C);
    b = p3n_ref(sp.t_speed + 1e-6, Rv.S.mis, Rv.C);
    assert(norm(a.p - b.p) < 1e-3 && norm(a.v - b.v) < 1e-3 && s(end, 4) == sp.v_pass && abs(s(end, 5) - (sp.v_pass - 5)) < 1e-9, 'continuous reference, 1 m/s^2 on average');
end
te = Rv.events.t_entry;
j = find(tv.t > te & tv.t <= te + 15);
assert(abs(mean(tv.v(1, j)) - sp.v_pass) < 0.5, 'the pass is flown at the chosen speed (%.2f, %g m/s)', mean(tv.v(1, j)), sp.v_pass);
assert(sp.lag >= 0 && sp.lag < 3 && abs(Rv.S.k*Rv.C.dt - te - 15) < 0.05);
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
od = tempname();
mkdir(od);
r = p3n_result(Rv, 'e2cm5_va');
r.seed = tab(1).seed;                       % TEST ONLY: a listed seed for the tables
r.wall = 1;
r.commit = 'test';
assert(isequaln(r.speed.plan, sp.plan));
save(fullfile(od, sprintf('spd_e2cm5_va_%d.mat', tab(1).seed)), 'r', '-v7');
T = s5_check('spd', od, '', '', struct('seeds', tab(1).seed, 'flyers', {{'e2cm5_va', 'vb5_v14'}}));
assert(size(T, 1) == 3);
L = strsplit(strtrim(fileread(fullfile(od, 'spd_plan.csv'))), sprintf('\n'));
hd = strsplit(L{1}, ',');
v = strsplit(L{2}, ',');
val = @(nm) str2double(v{strcmp(hd, nm)});
assert(numel(L) == 2 && numel(v) == numel(hd) && val('v_pass') == sp.v_pass && val('v_sel20') == sp.v_pass && val('entered') == 1);
assert(abs(val('D50_3') - sp.plan.D(3, 2)) < 1e-3 && abs(val('tilt_4') - sp.plan.tilt(4)) < 1e-5 && abs(val('gs60') - sp.v_pass) < 0.6 && val('xt60') < 10);
for f = {'spd_corr.csv', 'spd_features.csv'}
    L = strsplit(strtrim(fileread(fullfile(od, f{1}))), sprintf('\n'));
    assert(numel(L) == 2 && ~isempty(strfind(L{2}, 'e2cm5_va')), f{1}); %#ok<STREMP>
end

%% 5 the waiting reference in a head wind
C1 = C0;
C1.cfg = mcfg([-9 5], 15);
C1.cfg.pass = struct('horizon', 15);        % TEST ONLY
Rh = p3n_mission(C1, 92845, 'e0p_def_hd_v14');
sp = Rh.speed;
assert(~sp.auto && sp.v_pass == 14 && sp.plan.v_sel(1) < 14 && ~sp.plan.feas(4), 'the PX4 port would not choose 14 m/s here');
assert(Rh.entered && sp.lag > 3, 'the drone falls behind and the reference waits');
tv = Rh.S.tr;
k = find(tv.t > sp.t_speed + 15);
sr = zeros(1, numel(k));
for i = 1:numel(k)
    rr = p3n_ref(tv.t(k(i)) - sp.lag, Rh.S.mis, Rh.C);      % a lower limit of the reference's position: the wait up to then is at most the final one
    sr(i) = rr.p(1);
end
assert(all(sr - tv.pf(1, k) < 8), 'the reference stays within reach of the own position');

%% 6 static: no truth
src = regexp(fileread(fullfile(root, 'estimator', 'p3n_speed_plan.m')), '\r?\n', 'split');
for i = 1:numel(src)
    code = src{i};
    k = strfind(code, '%');
    if ~isempty(k)
        code = code(1:k(1) - 1);
    end
    assert(isempty(regexp(code, '\<(xt|x_true|truth|wind_true|wind|S)\>', 'once')), 'line %d reads "%s"', i, code);
end
