function txt = wp1bs_tables(res, res1b, out_md)
%WP1BS_TABLES Markdown tables of WP1b-sourced, side by side with WP1b (from results/ only).
%   txt = WP1BS_TABLES(res, res1b, out_md): res from WP1BS_RUN / WP1BS_MERGE, res1b
%   from WP1B_RUN / WP1B_MERGE (with series), out_md written if given.
%   Table S0  sourced IMU levels and platforms (drag-to-mass ratio)
%   Table S1  per platform: trajectory x aid, IMU levels G0 / G1 / G2: position PCRB
%             60 / 120 s and class
%   Table S2  uplink range detail at G0 (IEC / Davenport), A0 and the best trajectory
%   Table S3  G1 tau sensitivity
%   Table S4  T_safe (G0, each platform; RMS / 95 % bound)
%   Table S5  WP1b and WP1b-sourced side by side (P1)
%   Table S6  conclusions: which hold on P1 and P2, which change from WP1b
%   Table S7  P3 cross-check of the drag-to-mass ratio
if nargin < 3
    out_md = '';
end
s = res.params;
w = s.w;
R = res.rows;
L = {};
L{end+1} = sprintf(['Criterion unchanged (decision_criterion_wp1b.md): horizontal position PCRB at t_loss + 60 s; ', ...
    'STRONG <= %g m, USEFUL <= %g m; infeasible cannot be STRONG; uplink and UWB are external information. ', ...
    'G0 is the main IMU level, P1 the main platform.'], w.class.strong, w.class.useful);
L{end+1} = '';

% S0
L{end+1} = '### Table S0. Sourced IMU levels and platforms';
L{end+1} = '';
L{end+1} = '| IMU | source | gyro white [deg/s/sqrt(Hz)] | gyro bias: turn-on / random walk / Gauss-Markov | gyro bias std after 120 s (in-run) [deg/h] | accel white [m/s^2/sqrt(Hz)] | accel bias in-run |';
L{end+1} = '|---|---|---|---|---|---|---|';
for g = s.imu
    inrun = sqrt(g.q_bg^2*120 + gm_var(g.bg_gm_q, g.bg_gm_tau, g.bg_gm_sig0, 120));
    L{end+1} = sprintf('| %s | %s | %.4f | %.3g deg/s / %.3g deg/s/sqrt(s) / sigma %.3g deg/s, tau %g s | %.0f | %.4f | RW %.3g, GM PSD^0.5 %.3g, tau %g s |', ...
        g.name, g.desc, g.gyro_density*180/pi, g.sig0_bg*180/pi, g.q_bg*180/pi, ...
        sqrt(g.bg_gm_q*g.bg_gm_tau/2)*180/pi, g.bg_gm_tau, inrun*180/pi*3600, g.acc_noise, g.q_ba, sqrt(g.ba_gm_q), g.ba_gm_tau); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = '| platform | source | mass [kg] | drag | drag/mass at 7 m/s airspeed [1/s] | inertia |';
L{end+1} = '|---|---|---|---|---|---|';
for pl = s.plat
    if any(pl.D2(:))
        dm = diag(pl.D2)*7/pl.m;
        dr = sprintf('quadratic D2 = diag(%s)', strjoin(arrayfun(@(x) sprintf('%.2f', x), diag(pl.D2), 'UniformOutput', false), ', '));
    else
        dm = diag(pl.D1)/pl.m;
        dr = sprintf('linear D1 = diag(%s) N s/m', strjoin(arrayfun(@(x) sprintf('%.3f', x), diag(pl.D1), 'UniformOutput', false), ', '));
    end
    L{end+1} = sprintf('| %s | %s | %.3f | %s | %s | %s |', pl.name, pl.desc, pl.m, dr, ...
        strjoin(arrayfun(@(x) sprintf('%.3f', x), dm, 'UniformOutput', false), ' / '), pl.inertia); %#ok<AGROW>
end
L{end+1} = '';

aids = {'none', [], 0, ''; 'uplink', w.uplink_sigma(1), 0, ''; 'uplink', w.uplink_sigma(1), 100, 'iec'; ...
    'uplink', w.uplink_sigma(1), 100, 'davenport'; 'uwb', [], s.uwb_range(1), ''; 'uwb', [], s.uwb_range(2), ''};
aid_lab = {'none', sprintf('uplink %g m/s at r = 0', w.uplink_sigma(1)), sprintf('uplink %g m/s at 100 m, IEC', w.uplink_sigma(1)), ...
    sprintf('uplink %g m/s at 100 m, Davenport', w.uplink_sigma(1)), sprintf('UWB at %g m', s.uwb_range(1)), ...
    sprintf('UWB at %g m', s.uwb_range(2))};
imus = {s.imu.name};

% S1
for pl = {'P1', 'P2'}
    trajs = unique({R(strcmp({R.plat}, pl{1})).traj}, 'stable');
    L{end+1} = sprintf('### Table S1-%s. %s: position PCRB 60 / 120 s [m] and class, by IMU level', pl{1}, ...
        s.plat(strcmp({s.plat.name}, pl{1})).desc);
    L{end+1} = '';
    L{end+1} = ['| trajectory | aid | ', strjoin(imus, ' | '), ' | tilt at 60 s, G0 [mrad] |'];
    L{end+1} = ['|', repmat('---|', 1, numel(imus) + 3)];
    for t = trajs
        for a = 1:size(aids, 1)
            c = cell(1, numel(imus));
            r0 = [];
            for k = 1:numel(imus)
                r = pick(R, pl{1}, imus{k}, t{1}, aids(a, :));
                if isempty(r)
                    c{k} = '-';
                    continue;
                end
                if k == 1
                    r0 = r;
                end
                c{k} = sprintf('%.1f / %.1f %s', r.pos, short_cls(r, w));
            end
            tl = '-';
            if ~isempty(r0)
                tl = sprintf('%.2f / %.2f', 1e3*r0.tilt);
            end
            L{end+1} = sprintf('| %s | %s | %s | %s |', t{1}, aid_lab{a}, strjoin(c, ' | '), tl); %#ok<AGROW>
        end
    end
    L{end+1} = '';
    L{end+1} = 'S = STRONG, U = USEFUL, W = WEAK; U* = PCRB meets STRONG but the trajectory is infeasible.';
    L{end+1} = '';
end

% S2
L{end+1} = '### Table S2. Uplink range at G0: position PCRB at 60 s [m], IEC / Davenport coherence';
L{end+1} = '';
L{end+1} = ['| platform | trajectory | uplink [m/s] | r = 0 | ', strjoin(arrayfun(@(r) sprintf('r = %g m', r), s.range(2:end), ...
    'UniformOutput', false), ' | '), ' | no aid |'];
L{end+1} = ['|', repmat('---|', 1, numel(s.range) + 4)];
for pl = {'P1', 'P2'}
    for t = {'A0', best_traj(R, pl{1}, w)}
        for su = w.uplink_sigma
            r0 = pick(R, pl{1}, 'G0', t{1}, {'uplink', su, 0, ''});
            rn = pick(R, pl{1}, 'G0', t{1}, {'none', [], 0, ''});
            if isempty(r0)
                continue;
            end
            c = cell(1, numel(s.range) - 1);
            for j = 2:numel(s.range)
                ri = pick(R, pl{1}, 'G0', t{1}, {'uplink', su, s.range(j), 'iec'});
                rd = pick(R, pl{1}, 'G0', t{1}, {'uplink', su, s.range(j), 'davenport'});
                c{j - 1} = sprintf('%.1f / %.1f', ri.pos(1), rd.pos(1));
            end
            L{end+1} = sprintf('| %s | %s | %g | %.1f | %s | %.1f |', pl{1}, t{1}, su, r0.pos(1), strjoin(c, ' | '), rn.pos(1)); %#ok<AGROW>
        end
    end
end
L{end+1} = '';

% S3
L{end+1} = '### Table S3. G1 bias correlation time: position PCRB 60 / 120 s [m]';
L{end+1} = '';
taus = [{'G1-tau20'}, {'G1'}, {'G1-tau150'}];
L{end+1} = '| platform | trajectory | aid | tau = 20 s | tau = 100 s | tau = 150 s | class changes |';
L{end+1} = '|---|---|---|---|---|---|---|';
for pl = {'P1', 'P2'}
    trajs = unique({R(strcmp({R.plat}, pl{1})).traj}, 'stable');
    for t = trajs
        for a = [1 2 5]
            c = cell(1, 3);
            cl = cell(1, 3);
            for k = 1:3
                r = pick(R, pl{1}, taus{k}, t{1}, aids(a, :));
                c{k} = sprintf('%.1f / %.1f', r.pos);
                cl{k} = wp1b_class(r.pos(1), r.feas, w);
            end
            L{end+1} = sprintf('| %s | %s | %s | %s | %s |', pl{1}, t{1}, aid_lab{a}, strjoin(c, ' | '), ...
                yesno(numel(unique(cl)) > 1)); %#ok<AGROW>
        end
    end
end
L{end+1} = '';

% S4
wid = s.tsafe_widths;
L{end+1} = sprintf('### Table S4. T_safe [s] at G0 (RMS bound / 95 %% bound = 2.45 x larger principal std); Inf = not within %g s', w.b.T_end);
L{end+1} = '';
L{end+1} = ['| platform | trajectory | aid | ', strjoin(arrayfun(@(x) sprintf('w = %g m', x), wid, 'UniformOutput', false), ' | '), ' |'];
L{end+1} = ['|', repmat('---|', 1, numel(wid) + 3)];
for pl = {'P1', 'P2', 'P3'}
    trajs = unique({R(strcmp({R.plat}, pl{1})).traj}, 'stable');
    for t = trajs
        for a = 1:size(aids, 1)
            r = pick(R, pl{1}, 'G0', t{1}, aids(a, :));
            if isempty(r)
                continue;
            end
            L{end+1} = sprintf('| %s | %s | %s | %s |', pl{1}, t{1}, aid_lab{a}, tsafe_cells(r.ser, wid)); %#ok<AGROW>
        end
    end
end
L{end+1} = '';

% S5
L{end+1} = '### Table S5. WP1b and WP1b-sourced side by side (P1 SK8): position PCRB 60 / 120 s [m], class; T_safe at w = 15 / 30 m (RMS)';
L{end+1} = '';
L{end+1} = '| trajectory | aid | WP1b q_bg x 1 | WP1b q_bg x 0.25 | WP1b q_bg x 0.1 | sourced G2 | sourced G1 | sourced G0 (main) |';
L{end+1} = '|---|---|---|---|---|---|---|---|';
R1 = res1b.rows;
trajs = unique({R(strcmp({R.plat}, 'P1')).traj}, 'stable');
for t = trajs
    for a = [1 2 4 3]
        c = {};
        for q = res1b.params.qbg_scale
            r = pick1b(R1, t{1}, q, aids(a, :));
            if isempty(r)
                c{end+1} = '-'; %#ok<AGROW>
            else
                c{end+1} = cell_str(r, w); %#ok<AGROW>
            end
        end
        for k = [3 2 1]
            r = pick(R, 'P1', imus{k}, t{1}, aids(a, :));
            c{end+1} = cell_str(r, w); %#ok<AGROW>
        end
        L{end+1} = sprintf('| %s | %s | %s |', t{1}, aid_lab{a}, strjoin(c, ' | ')); %#ok<AGROW>
    end
end
L{end+1} = '';
L{end+1} = ['WP1b at 100 m uses the Davenport coherence; the sourced rows use IEC (main) and Davenport. ', ...
    'Note: WP1b has no IEC case, so the "uplink at 100 m, IEC" row of WP1b shows "-".'];
L{end+1} = '';

% S6
L{end+1} = '### Table S6. Conclusions: counts of trajectories per class (STRONG / USEFUL / WEAK), feasible trajectories only';
L{end+1} = '';
L{end+1} = '| set | platform | IMU | no aid | uplink 0.2 at r = 0 | uplink 0.2 at 100 m (IEC) | uplink 0.2 at 100 m (Davenport) | UWB at 100 m |';
L{end+1} = '|---|---|---|---|---|---|---|---|';
for q = res1b.params.qbg_scale
    c = cell(1, 5);
    sel = [1 2 3 4 5];
    for j = 1:5
        a = aids(sel(j), :);
        if any(j == [3 5])
            c{j} = '-';
            continue;
        end
        rows = R1(arrayfun(@(r) abs(r.q_scale - q) < 1e-12 && match1b(r, a) && r.feas.ok, R1));
        c{j} = counts(rows, w);
    end
    L{end+1} = sprintf('| WP1b | P1 | q_bg x %g | %s |', q, strjoin(c, ' | ')); %#ok<AGROW>
end
for pl = {'P1', 'P2', 'P3'}
    for k = 1:numel(imus)
        c = cell(1, 5);
        for j = 1:5
            rows = R(arrayfun(@(r) strcmp(r.plat, pl{1}) && strcmp(r.imu, imus{k}) && match(r, aids(j, :)) && r.feas.ok, R));
            c{j} = counts(rows, w);
        end
        L{end+1} = sprintf('| sourced | %s | %s | %s |', pl{1}, imus{k}, strjoin(c, ' | ')); %#ok<AGROW>
    end
end
L{end+1} = '';

% S7
L{end+1} = '### Table S7. P3 cross-check (drag-to-mass ratio only): position PCRB 60 / 120 s [m] next to P1 and P2';
L{end+1} = '';
L{end+1} = '| trajectory | aid | IMU | P1 | P2 | P3 |';
L{end+1} = '|---|---|---|---|---|---|';
for t = {'A0', 'M2-60', 'aggressive-nose'}
    for a = [1 2 3 5]
        for k = 1:numel(imus)
            c = cell(1, 3);
            pls = {'P1', 'P2', 'P3'};
            for j = 1:3
                r = pick(R, pls{j}, imus{k}, t{1}, aids(a, :));
                if isempty(r)
                    c{j} = '-';
                else
                    c{j} = sprintf('%.1f / %.1f %s', r.pos, short_cls(r, w));
                end
            end
            L{end+1} = sprintf('| %s | %s | %s | %s |', t{1}, aid_lab{a}, imus{k}, strjoin(c, ' | ')); %#ok<AGROW>
        end
    end
end
txt = strjoin(L, sprintf('\n'));
fprintf('%s\n', txt);
if ~isempty(out_md)
    fid = fopen(out_md, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
    fprintf('Wrote %s\n', out_md);
end
end

function v = gm_var(q, tau, sig0, t)
% Variance at t of a Gauss-Markov process (driving PSD q, time constant tau, std sig0 at 0).
v = sig0^2*exp(-2*t/tau) + q*tau/2*(1 - exp(-2*t/tau));
end

function r = pick(R, pl, imu, traj, a)
i = find(arrayfun(@(x) strcmp(x.plat, pl) && strcmp(x.imu, imu) && strcmp(x.traj, traj) && match(x, a), R), 1);
r = R(i);
end

function ok = match(x, a)
ok = strcmp(x.aid, a{1});
if ~ok
    return;
end
switch a{1}
    case 'none'
        ok = true;
    case 'uplink'
        ok = abs(x.uplink - a{2}) < 1e-12 && x.range == a{3} && (a{3} == 0 || strcmp(x.coh, a{4}));
    case 'uwb'
        ok = x.range == a{3};
end
end

function r = pick1b(R1, traj, q, a)
i = find(arrayfun(@(x) strcmp(x.traj, traj) && abs(x.q_scale - q) < 1e-12 && match1b(x, a), R1), 1);
r = R1(i);
end

function ok = match1b(x, a)
switch a{1}
    case 'none'
        ok = isnan(x.uplink);
    case 'uplink'
        ok = ~isnan(x.uplink) && abs(x.uplink - a{2}) < 1e-12 && x.range == a{3} && (a{3} == 0 || strcmp(a{4}, 'davenport'));
    otherwise
        ok = false;
end
end

function t = best_traj(R, pl, w)
% Feasible trajectory (not a hover reference) with the smallest no-aid G0 position PCRB at 60 s.
sel = R(arrayfun(@(x) strcmp(x.plat, pl) && strcmp(x.imu, 'G0') && strcmp(x.aid, 'none') && x.feas.ok ...
    && ~any(strcmp(x.traj, {'A0', 'M2-60', 'M2-120'})), R));
[~, j] = min(arrayfun(@(x) x.pos(1), sel));
t = sel(j).traj;
end

function s = cell_str(r, w)
a = wp1b_tsafe(r.ser, [15 30], 'rms');
s = sprintf('%.1f / %.1f %s; T_safe %s / %s', r.pos, short_cls(r, w), ts_str(a(1)), ts_str(a(2)));
end

function s = tsafe_cells(ser, wid)
a = wp1b_tsafe(ser, wid, 'rms');
b = wp1b_tsafe(ser, wid, '95');
s = strjoin(arrayfun(@(k) sprintf('%s / %s', ts_str(a(k)), ts_str(b(k))), 1:numel(wid), 'UniformOutput', false), ' | ');
end

function s = counts(rows, w)
if isempty(rows)
    s = '-';
    return;
end
c = arrayfun(@(r) wp1b_class(r.pos(1), r.feas, w), rows, 'UniformOutput', false);
s = sprintf('%d / %d / %d', sum(strcmp(c, 'STRONG')), sum(strcmp(c, 'USEFUL')), sum(strcmp(c, 'WEAK')));
end

function s = short_cls(r, w)
[c, b] = wp1b_class(r.pos(1), r.feas, w);
s = c(1);
if ~strcmp(c, b)
    s = [s, '*'];
end
end

function s = ts_str(x)
if isinf(x)
    s = 'Inf';
else
    s = sprintf('%.0f', x);
end
end

function s = yesno(x)
if x
    s = 'yes';
else
    s = 'no';
end
end
