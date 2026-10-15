function txt = bnd_tables(res, out_md)
%BND_TABLES Markdown tables of WP1 (BND_RUN merged + BND_RUN_D), for analysis/break_null_direction.md.
%   txt = BND_TABLES(res, out_md) prints the tables and writes them to out_md
%   if given. Numbers are read from res only (CLAUDE.md rule 8).
%   Table 1  rank and null space (deterministic Gramian of the outage window)
%   Table 2  tilt CRB at the decision wind rate, feasibility and class
%   Table 3  tilt CRB at the other wind rates (reported, do not change the class)
%   Table 4  tau_wd sensitivity at the decision wind rate (class changes)
%   Table 5  wind-rate prior: largest prior error for 1 and 3 mrad
%   Table 6  out-and-back: shares that cancel
%   Table 7  error budget of A0 and M2-60 (BND_BUDGET, if run)
%   Table 8  ranking of the STRONG mechanisms (if any)
if nargin < 2
    out_md = '';
end
b = res.params;
E = res.cases;
if isfield(res, 'd_cases')
    E = [E, res.d_cases];
end
L = {};
L{end+1} = sprintf(['Decision: dw/dt = %g m/s^2, tau_wd = %g s; metric = larger / smaller principal tilt std (1 sigma) ', ...
    'at t_loss + %g s; STRONG <= %g mrad on both axes, USEFUL <= %g mrad on both or <= %g mrad on one.'], ...
    b.dwdt_decision, b.tau_wd, b.T_metric, 1e3*b.class.strong, 1e3*b.class.useful, 1e3*b.class.strong);
L{end+1} = '';

% Table 1
L{end+1} = '### Table 1. Rank and null space (deterministic Gramian of the outage window, 27 states, no prior, pure wind ramp)';
L{end+1} = '';
L{end+1} = sprintf(['Null: scaled eigenvalue below %g of the largest. Gap: log10 of the largest null and of the smallest ', ...
    'kept eigenvalue (relative); * = an eigenvalue within two decades of the threshold on either side, a weak direction ', ...
    '(exact zeros are below 1e-15).'], b.null_tol);
L{end+1} = '';
L{end+1} = ['| case | rank | null space, all unknown | gap | calibration known: tilt hidden by the ramp? (axis to air / to B) | ', ...
    'wind rate known: tilt hidden by the calibration? | exact tilt bound [mrad] | excitation index |'];
L{end+1} = ['|', repmat('---|', 1, 8)];
for i = 1:numel(E)
    G = E{i}.G;
    L{end+1} = sprintf('| %s | %d/%d | %s | %s | %s | %s | %s | %.2f |', E{i}.name, G.rank, G.n, split_str(G.full), ...
        gap_str(G.full.gap, b), ramp_str(G.cal_known), cal_str(G.wd_known), sig_str(G.tilt_sig), G.index); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'Tilt-carrying null directions with the calibration known (per 1 mrad of tilt; m/s, m/s^2, rad):';
L{end+1} = '';
L{end+1} = '| case | direction |';
L{end+1} = '|---|---|';
for i = 1:numel(E)
    s = E{i}.G.cal_known;
    for j = 1:numel(s.lines)
        L{end+1} = sprintf('| %s | %s |', E{i}.name, short(s.lines{j}, 10)); %#ok<AGROW>
    end
end
L{end+1} = '';

% Table 2
L{end+1} = sprintf('### Table 2. Tilt CRB at dw/dt = %g m/s^2, tau_wd = %g s; feasibility and class', b.dwdt_decision, b.tau_wd);
L{end+1} = '';
L{end+1} = ['| case | description | tilt std at t_loss [mrad] | **tilt std at +60 s, larger / smaller [mrad]** | ', ...
    'along / cross wind [mrad] | tilt std at +120 s [mrad] | implied drift 60 / 120 s [m] | position PCRB 60 / 120 s [m] | ', ...
    'max acc [m/s^2] / vert [m] / bank [deg] | energy / excursion [m] | class |'];
L{end+1} = ['|', repmat('---|', 1, 11)];
for i = 1:numel(E)
    e = E{i};
    s = bnd_var(e, b.dwdt_decision, b.tau_wd);
    [cls, base] = bnd_class(s, e.feas, b);
    L{end+1} = sprintf('| %s | %s | %.2f / %.2f | **%.2f / %.2f** | %.2f / %.2f | %.2f / %.2f | %.0f / %.0f | %.0f / %.0f | %s | %.3f / %.0f | %s |', ...
        e.name, e.case.desc, 1e3*s.tilt_loss, 1e3*s.metric, 1e3*s.tilt_aw, 1e3*s.tilt(:, end), s.drift, s.pos, ...
        feas_str(e.feas, b), e.cost.energy, e.cost.excursion, class_str(cls, base, e)); %#ok<AGROW>
end
L{end+1} = '';

% Table 3
L{end+1} = '### Table 3. Other wind rates (tau_wd = 100 s; reported, the class is decided at 0.01)';
L{end+1} = '';
hdr = arrayfun(@(d) sprintf('dw/dt = %g: tilt +60 s [mrad], class', d), b.dwdt, 'UniformOutput', false);
L{end+1} = ['| case | ', strjoin(hdr, ' | '), ' | drift 120 s at each [m] |'];
L{end+1} = ['|', repmat('---|', 1, numel(b.dwdt) + 2)];
for i = 1:numel(E)
    e = E{i};
    cells = cell(1, numel(b.dwdt));
    dr = zeros(1, numel(b.dwdt));
    for k = 1:numel(b.dwdt)
        s = bnd_var(e, b.dwdt(k), b.tau_wd);
        cells{k} = sprintf('%.2f / %.2f, %s', 1e3*s.metric, bnd_class(s, e.feas, b));
        dr(k) = s.drift(end);
    end
    L{end+1} = sprintf('| %s | %s | %s |', e.name, strjoin(cells, ' | '), strjoin(arrayfun(@(x) sprintf('%.0f', x), dr, ...
        'UniformOutput', false), ' / ')); %#ok<AGROW>
end
L{end+1} = '';

% Table 4
taus = sort([b.tau_wd, b.tau_wd_sens]);
L{end+1} = sprintf('### Table 4. Sensitivity to tau_wd at dw/dt = %g m/s^2', b.dwdt_decision);
L{end+1} = '';
hdr = arrayfun(@(t) sprintf('tau_wd = %g s [mrad], class', t), taus, 'UniformOutput', false);
L{end+1} = ['| case | ', strjoin(hdr, ' | '), ' | class changes |'];
L{end+1} = ['|', repmat('---|', 1, numel(taus) + 2)];
n_change = 0;
for i = 1:numel(E)
    e = E{i};
    cells = cell(1, numel(taus));
    cl = cell(1, numel(taus));
    for k = 1:numel(taus)
        s = bnd_var(e, b.dwdt_decision, taus(k));
        cl{k} = bnd_class(s, e.feas, b);
        cells{k} = sprintf('%.2f / %.2f, %s', 1e3*s.metric, cl{k});
    end
    ch = numel(unique(cl)) > 1;
    n_change = n_change + ch;
    L{end+1} = sprintf('| %s | %s | %s |', e.name, strjoin(cells, ' | '), yesno(ch)); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = sprintf('Mechanisms whose class changes with tau_wd: %d of %d.', n_change, numel(E));
L{end+1} = '';

% Table 5
if isfield(res, 'prior')
    L{end+1} = sprintf('### Table 5. Wind-rate prior fused at t_loss (dw/dt = %g m/s^2, tau_wd = %g s)', b.dwdt_decision, b.tau_wd);
    L{end+1} = '';
    L{end+1} = ['| configuration | metric without prior [mrad] | with a perfect prior (', sprintf('%g', b.prior_sweep(1)), ...
        ' m/s^2) [mrad] | with the W3 forecast (', sprintf('%g', b.forecast_sigma), ' m/s^2) [mrad] | ', ...
        'largest prior error for <= 1 mrad [m/s^2] | for <= 3 mrad [m/s^2] |'];
    L{end+1} = '|---|---|---|---|---|---|';
    for i = 1:numel(res.prior)
        pr = res.prior(i);
        yf = exp(interp1(log(pr.sigma), log(pr.metric), log(b.forecast_sigma)));
        L{end+1} = sprintf('| %s | %.2f | %.2f | %.2f | %s | %s |', pr.name, 1e3*pr.no_prior, 1e3*pr.metric(1), 1e3*yf, ...
            thr_str(pr.thr(1), b), thr_str(pr.thr(2), b)); %#ok<AGROW>
    end
    L{end+1} = '';
end

% Table 6
if isfield(res, 'outback') && ~isempty(res.outback)
    L{end+1} = sprintf(['### Table 6. Out-and-back (%.1f s after t_loss): horizontal position error from each t_loss error, ', ...
        'RMS out-and-back / straight [m] and share that cancels'], res.outback(1).T);
    L{end+1} = '';
    g = res.outback(1).group;
    L{end+1} = ['| heading | ', strjoin(g, ' | '), ' |'];
    L{end+1} = ['|', repmat('---|', 1, numel(g) + 1)];
    for i = 1:numel(res.outback)
        o = res.outback(i);
        c = cell(1, numel(g));
        for k = 1:numel(g)
            if o.rms_straight(k) >= 1
                c{k} = sprintf('%.1f / %.1f (%+.0f%%)', o.rms_outback(k), o.rms_straight(k), 100*o.cancel(k));
            else
                c{k} = sprintf('%.1f / %.1f', o.rms_outback(k), o.rms_straight(k));
            end
        end
        L{end+1} = sprintf('| %s | %s |', o.heading, strjoin(c, ' | ')); %#ok<AGROW>
    end
    L{end+1} = '';
end

% Table 7 (diagnostic)
if isfield(res, 'budget') && ~isempty(res.budget)
    B = res.budget;
    L8 = {};
    L8{end+1} = sprintf(['### Table 7. What sets the tilt CRB (diagnostic, BND_BUDGET): one noise source changed at a time, ', ...
        'dw/dt = %g m/s^2, tau_wd = %g s; larger / smaller principal tilt std [mrad]'], b.dwdt_decision, b.tau_wd);
    L8{end+1} = '';
    cs = unique({B.case}, 'stable');
    hdr = {};
    for j = 1:numel(cs)
        hdr{end+1} = sprintf('%s +%g s', cs{j}, b.T_drift(1)); %#ok<AGROW>
        hdr{end+1} = sprintf('%s +%g s', cs{j}, b.T_drift(2)); %#ok<AGROW>
    end
    L8{end+1} = ['| variant | ', strjoin(hdr, ' | '), ' |'];
    L8{end+1} = ['|', repmat('---|', 1, numel(hdr) + 1)];
    vs = unique({B.variant}, 'stable');
    for i = 1:numel(vs)
        c = {};
        for j = 1:numel(cs)
            k = find(strcmp({B.case}, cs{j}) & strcmp({B.variant}, vs{i}), 1);
            c{end+1} = sprintf('%.2f / %.2f', 1e3*B(k).tilt(:, 1)); %#ok<AGROW>
            c{end+1} = sprintf('%.2f / %.2f', 1e3*B(k).tilt(:, 2)); %#ok<AGROW>
        end
        L8{end+1} = sprintf('| %s | %s |', vs{i}, strjoin(c, ' | ')); %#ok<AGROW>
    end
    L8{end+1} = '';
    L = [L, L8];
end

% Table 8
L{end+1} = '### Table 8. STRONG mechanisms, ranked by tilt CRB, then cost';
L{end+1} = '';
rk = [];
for i = 1:numel(E)
    s = bnd_var(E{i}, b.dwdt_decision, b.tau_wd);
    if strcmp(bnd_class(s, E{i}.feas, b), 'STRONG')
        rk(end+1, :) = [i, s.metric(1), E{i}.cost.energy]; %#ok<AGROW>
    end
end
if isempty(rk)
    L{end+1} = 'None: no mechanism reaches the STRONG class.';
else
    rk = sortrows(rk, [2 3]);
    L{end+1} = '| rank | case | tilt +60 s [mrad] | energy | excursion [m] | external information | assumptions |';
    L{end+1} = '|---|---|---|---|---|---|---|';
    for j = 1:size(rk, 1)
        e = E{rk(j, 1)};
        L{end+1} = sprintf('| %d | %s | %.2f | %.3f | %.0f | %s | %s |', j, e.name, 1e3*rk(j, 2), rk(j, 3), ...
            e.cost.excursion, yesno(e.case.external), e.case.assume); %#ok<AGROW>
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

function s = split_str(n)
s = sprintf('%d = %d pos + %d off + %d yaw + %d cal + **%d tilt**', n.null_dim, n.n_pos, n.n_off, n.n_yaw, n.n_cal, n.n_tilt);
end

function s = gap_str(g, b)
s = sprintf('%.1f / %.1f', log10(max(g(1), 1e-30)), log10(g(2)));
if g(1) > 0.01*b.null_tol || g(2) < 100*b.null_tol
    s = [s, ' *'];
end
end

function s = ramp_str(n)
if n.n_tilt == 0
    s = 'no';
else
    a = arrayfun(@(j) sprintf('%.0f / %.0f deg', n.ang_air(j)*180/pi, n.ang_B(j)*180/pi), 1:n.n_tilt, 'UniformOutput', false);
    s = sprintf('**yes, %d** (%s)', n.n_tilt, strjoin(a, '; '));
end
end

function s = cal_str(n)
if n.n_tilt == 0
    s = 'no';
else
    s = sprintf('yes, %d', n.n_tilt);
end
end

function s = sig_str(x)
if all(isinf(x))
    s = 'not separable';
elseif isinf(x(1))
    s = sprintf('one axis %.3g, other not separable', 1e3*x(2));
else
    s = sprintf('%.3g / %.3g', 1e3*x);
end
end

function s = feas_str(f, b)
s = sprintf('%.2f / %.2f / %.1f', f.acc, f.vert, f.bank*180/pi);
bad = {};
if f.acc > b.feas.acc + 1e-9
    bad{end+1} = 'acc';
end
if f.vert > b.feas.vert + 1e-9
    bad{end+1} = 'vert';
end
if f.bank > b.feas.bank + 1e-9
    bad{end+1} = 'bank';
end
if ~isempty(bad)
    s = sprintf('%s (**violates %s**)', s, strjoin(bad, ', '));
end
end

function s = class_str(cls, base, e)
s = cls;
if ~strcmp(cls, base)
    s = sprintf('%s (CRB meets %s; infeasible)', cls, base);
end
if e.case.external
    s = sprintf('%s, external information', s);
end
end

function s = thr_str(x, b)
if isnan(x)
    s = sprintf('none (above even with %g)', b.prior_sweep(1));
elseif isinf(x)
    s = sprintf('any (<= at %g)', b.prior_sweep(end));
else
    s = sprintf('%.2g', x);
end
end

function s = short(line, k)
p = strsplit(line, ' ');
n = min(numel(p), 2*k);
s = strjoin(p(1:n), ' ');
if n < numel(p)
    s = [s, ' ...'];
end
end

function s = yesno(x)
if x
    s = 'yes';
else
    s = 'no';
end
end
