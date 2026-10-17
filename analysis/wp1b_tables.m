function txt = wp1b_tables(res, out_md)
%WP1B_TABLES Markdown tables of WP1b (WP1B_RUN / WP1B_MERGE result), from res only (CLAUDE.md rule 8).
%   txt = WP1B_TABLES(res, out_md); writes out_md if given.
%   Table 0  trajectories: feasibility and cost
%   Table 1  gyro drift x trajectory, no uplink (cases 1, 2)
%   Table 2  uplink at the vehicle (r = 0, WP1 W2 model) x gyro drift (case 3)
%   Table 3  uplink range (case 4)
%   Table 4  largest gyro-drift level that reaches each class
%   Table 5  STRONG cases ranked by position PCRB at 60 s, then energy
%   Table 6  all rows
%   Table 7  T_safe for corridor half-widths 5 / 15 / 30 / 50 m (rows that carry a series)
if nargin < 2
    out_md = '';
end
w = res.params;
R = res.rows;
T = res.traj;
qs = w.qbg_scale;
L = {};
L{end+1} = sprintf(['Metric: horizontal position PCRB sqrt(P_NN + P_EE) at t_loss + %g s (class) and + %g s; ', ...
    'STRONG <= %g m, USEFUL <= %g m, WEAK otherwise; infeasible cannot be STRONG. dw/dt = %g m/s^2, tau_wd = %g s. ', ...
    'q_bg (100%%) = %.3g rad/s/sqrt(s).'], w.T_report, w.class.strong, w.class.useful, w.b.dwdt_decision, w.b.tau_wd, w.b.q_bg);
L{end+1} = '';

L{end+1} = '### Table 0. Trajectories: feasibility and cost (over the first 60 s of the outage)';
L{end+1} = '';
L{end+1} = '| trajectory | description | max acc [m/s^2] | vert [m] | bank [deg] | feasible | energy | excursion [m] |';
L{end+1} = '|---|---|---|---|---|---|---|---|';
for i = 1:numel(T)
    r = R(find(strcmp({R.traj}, T(i).name), 1));
    if isempty(r)
        continue;
    end
    L{end+1} = sprintf('| %s | %s | %.2f | %.2f | %.1f | %s | %.3f | %.0f |', T(i).name, T(i).desc, r.feas.acc, ...
        r.feas.vert, r.feas.bank*180/pi, yesno(r.feas.ok), r.cost.energy, r.cost.excursion); %#ok<AGROW>
end
L{end+1} = '';

L{end+1} = '### Table 1. Gyro thermal drift x trajectory, no uplink: position PCRB 60 / 120 s [m], tilt CRB at 60 s larger / smaller [mrad], class';
L{end+1} = '';
L{end+1} = ['| trajectory | ', strjoin(arrayfun(@(q) sprintf('q_bg x %g', q), qs, 'UniformOutput', false), ' | '), ' |'];
L{end+1} = ['|', repmat('---|', 1, numel(qs) + 1)];
for i = 1:numel(T)
    c = cell(1, numel(qs));
    for k = 1:numel(qs)
        r = pick(R, T(i).name, qs(k), NaN, 0);
        if isempty(r)
            c{k} = '-';
            continue;
        end
        c{k} = sprintf('%.1f / %.1f m, %.2f / %.2f mrad, %s', r.pos, 1e3*r.tilt, cls_str(r, w));
    end
    L{end+1} = sprintf('| %s | %s |', T(i).name, strjoin(c, ' | ')); %#ok<AGROW>
end
L{end+1} = '';

L{end+1} = '### Table 2. Uplink at the vehicle (r = 0, WP1 W2 model, external information): position PCRB 60 / 120 s [m], class';
L{end+1} = '';
L{end+1} = ['| trajectory | uplink [m/s] | ', strjoin(arrayfun(@(q) sprintf('q_bg x %g', q), qs, 'UniformOutput', false), ' | '), ' |'];
L{end+1} = ['|', repmat('---|', 1, numel(qs) + 2)];
for i = 1:numel(T)
    for su = w.uplink_sigma
        c = cell(1, numel(qs));
        for k = 1:numel(qs)
            r = pick(R, T(i).name, qs(k), su, 0);
            if isempty(r)
                c{k} = '-';
                continue;
            end
            c{k} = sprintf('%.1f / %.1f, %s', r.pos, cls_str(r, w));
        end
        L{end+1} = sprintf('| %s | %g | %s |', T(i).name, su, strjoin(c, ' | ')); %#ok<AGROW>
    end
end
L{end+1} = '';

L{end+1} = sprintf(['### Table 3. Uplink range (spatial decorrelation, ASSUMPTION model): position PCRB at 60 s [m] and class; ', ...
    'extra per-sample uplink noise %s m/s at r = %s m'], ...
    strjoin(arrayfun(@(r) sprintf('%.1f', sqrt(wp1b_uplink_range(w, r))), w.range, 'UniformOutput', false), ' / '), ...
    strjoin(arrayfun(@(r) sprintf('%g', r), w.range, 'UniformOutput', false), ' / '));
L{end+1} = '';
L{end+1} = ['| trajectory | q_bg | uplink [m/s] | ', strjoin(arrayfun(@(r) sprintf('r = %g m', r), w.range, 'UniformOutput', false), ' | '), ...
    ' | no uplink |'];
L{end+1} = ['|', repmat('---|', 1, numel(w.range) + 4)];
for i = 1:numel(T)
    for k = 1:numel(qs)
        r0 = pick(R, T(i).name, qs(k), NaN, 0);
        if isempty(r0)
            continue;
        end
        for su = w.uplink_sigma
            c = cell(1, numel(w.range));
            for j = 1:numel(w.range)
                r = pick(R, T(i).name, qs(k), su, w.range(j));
                c{j} = sprintf('%.1f %s', r.pos(1), short_cls(r, w));
            end
            L{end+1} = sprintf('| %s | x %g | %g | %s | %.1f %s |', T(i).name, qs(k), su, strjoin(c, ' | '), ...
                r0.pos(1), short_cls(r0, w)); %#ok<AGROW>
        end
    end
end
L{end+1} = '';
L{end+1} = 'S = STRONG, U = USEFUL, W = WEAK; U* = PCRB meets STRONG but the trajectory is infeasible.';
L{end+1} = '';

L{end+1} = '### Table 4. Largest gyro-drift level (fraction of q_bg) that reaches each class';
L{end+1} = '';
L{end+1} = '| trajectory | uplink | STRONG from | USEFUL from |';
L{end+1} = '|---|---|---|---|';
cfg = {NaN, 0, 'none'};
for su = w.uplink_sigma
    for rr = w.range
        cfg(end+1, :) = {su, rr, sprintf('%g m/s at %g m', su, rr)}; %#ok<AGROW>
    end
end
for i = 1:numel(T)
    for c = 1:size(cfg, 1)
        lev = {'none', 'none'};
        for k = 1:numel(qs)
            r = pick(R, T(i).name, qs(k), cfg{c, 1}, cfg{c, 2});
            if isempty(r)
                continue;
            end
            cl = wp1b_class(r.pos(1), r.feas, w);
            if strcmp(cl, 'STRONG') && strcmp(lev{1}, 'none')
                lev{1} = drift_str(qs(k), w);
            end
            if any(strcmp(cl, {'STRONG', 'USEFUL'})) && strcmp(lev{2}, 'none')
                lev{2} = drift_str(qs(k), w);
            end
        end
        L{end+1} = sprintf('| %s | %s | %s | %s |', T(i).name, cfg{c, 3}, lev{1}, lev{2}); %#ok<AGROW>
    end
end
L{end+1} = '';
L{end+1} = sprintf(['The level is the largest of q_bg x %s that reaches the class (the levels are tried from the largest); ', ...
    'the drift in brackets is the gyro bias std after %g s, q_bg sqrt(%g s).'], ...
    strjoin(arrayfun(@(q) sprintf('%g', q), qs, 'UniformOutput', false), ', '), w.b.T_end, w.b.T_end);
L{end+1} = '';

L{end+1} = '### Table 5. STRONG cases, ranked by position PCRB at 60 s, then energy';
L{end+1} = '';
st = find(arrayfun(@(r) strcmp(wp1b_class(r.pos(1), r.feas, w), 'STRONG'), R));
if isempty(st)
    L{end+1} = 'None.';
else
    P = reshape([R(st).pos], 2, []).';
    M = [st(:), P(:, 1), arrayfun(@(r) r.cost.energy, R(st)).'];
    M = sortrows(M, [2 3]);
    L{end+1} = '| rank | trajectory | q_bg | uplink | range [m] | position 60 / 120 s [m] | tilt [mrad] | energy | external information |';
    L{end+1} = '|---|---|---|---|---|---|---|---|---|';
    for j = 1:size(M, 1)
        r = R(M(j, 1));
        L{end+1} = sprintf('| %d | %s | x %g | %s | %g | %.1f / %.1f | %.2f | %.3f | %s |', j, r.traj, r.q_scale, up_str(r), ...
            r.range, r.pos, 1e3*r.tilt(1), r.cost.energy, yesno(r.external)); %#ok<AGROW>
    end
end
L{end+1} = '';

L{end+1} = '### Table 6. All cases';
L{end+1} = '';
L{end+1} = '| trajectory | q_bg | uplink [m/s] | range [m] | position 60 / 120 s [m] | tilt 60 s larger / smaller [mrad] | class | external information |';
L{end+1} = '|---|---|---|---|---|---|---|---|';
for i = 1:numel(R)
    r = R(i);
    L{end+1} = sprintf('| %s | x %g | %s | %g | %.1f / %.1f | %.2f / %.2f | %s | %s |', r.traj, r.q_scale, up_str(r), r.range, ...
        r.pos, 1e3*r.tilt, cls_str(r, w), yesno(r.external)); %#ok<AGROW>
end
if isfield(R, 'ser') && ~isempty(R)
    wid = [5 15 30 50];
    L{end+1} = '';
    L{end+1} = sprintf(['### Table 7. T_safe [s]: first time the position PCRB reaches the corridor half-width ', ...
        '(RMS bound / 95 %% bound = 2.45 x larger principal std); half-widths %s m; Inf = not within %g s'], ...
        strjoin(arrayfun(@(x) sprintf('%g', x), wid, 'UniformOutput', false), ' / '), w.b.T_end);
    L{end+1} = '';
    L{end+1} = ['| trajectory | q_bg | uplink [m/s] | range [m] | ', strjoin(arrayfun(@(x) sprintf('w = %g m', x), wid, ...
        'UniformOutput', false), ' | '), ' |'];
    L{end+1} = ['|', repmat('---|', 1, numel(wid) + 4)];
    for i = 1:numel(R)
        r = R(i);
        if ~(isnan(r.uplink) || (r.uplink == w.uplink_sigma(1) && any(r.range == [0 100])))
            continue;
        end
        a = wp1b_tsafe(r.ser, wid, 'rms');
        c = wp1b_tsafe(r.ser, wid, '95');
        cells = arrayfun(@(k) sprintf('%s / %s', ts_str(a(k)), ts_str(c(k))), 1:numel(wid), 'UniformOutput', false);
        L{end+1} = sprintf('| %s | x %g | %s | %g | %s |', r.traj, r.q_scale, up_str(r), r.range, strjoin(cells, ' | ')); %#ok<AGROW>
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

function r = pick(R, traj, q, su, rr)
if isnan(su)
    i = find(strcmp({R.traj}, traj) & abs([R.q_scale] - q) < 1e-12 & isnan([R.uplink]), 1);
else
    i = find(strcmp({R.traj}, traj) & abs([R.q_scale] - q) < 1e-12 & abs([R.uplink] - su) < 1e-12 & [R.range] == rr, 1);
end
r = R(i);
end

function s = cls_str(r, w)
[c, b] = wp1b_class(r.pos(1), r.feas, w);
s = c;
if ~strcmp(c, b)
    s = sprintf('%s (PCRB meets %s; infeasible)', c, b);
end
end

function s = short_cls(r, w)
[c, b] = wp1b_class(r.pos(1), r.feas, w);
s = c(1);
if ~strcmp(c, b)
    s = [s, '*'];
end
end

function s = drift_str(q, w)
s = sprintf('x %g (%.0f deg/h)', q, q*w.b.q_bg*sqrt(w.b.T_end)*180/pi*3600);
end

function s = up_str(r)
if isnan(r.uplink)
    s = 'none';
else
    s = sprintf('%g', r.uplink);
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
