function txt = tws_tables(res)
%TWS_TABLES Markdown tables of a TWS_RUN result (for analysis/tilt_wind_sep.md).
%   txt = TWS_TABLES(res) returns, and prints, the tables
%     1  rank and null space of every case (Lie test at wd = 0 for both drag
%        models and at wd = t.wd0, Gramian along the manoeuvre);
%     2  the rest of the null space (beyond position, absolute-wind offset and
%        turned scene), largest physical components;
%     3  Cramer-Rao bound of tilt from the Gramian (white sensor noise only);
%     4  tilt bound of the modulated case over a x f (res.mod_sweep);
%     5  cost and signal of the thrust modulation, gust check.
t = res.tws;
rows = res.rows;
L = {};
has_lie = ~isempty(rows) && ~isempty(rows(1).lie);
has_gram = ~isempty(rows) && ~isempty(rows(1).gram);

if has_lie || has_gram
    L{end+1} = '| case | wind | mag | Lie, truth drag, wd = 0 | Lie, x = y drag, wd = 0 | Lie, truth drag, wd = wd0 | Gramian 24 s, truth drag | gap |';
    L{end+1} = '|---|---|---|---|---|---|---|---|';
    for k = 1:numel(rows)
        r = rows(k);
        c = {r.case, r.wind, r.mag};
        if has_lie
            c = [c, {lie_cell(r.lie(1, 1)), lie_cell(r.lie(2, 1)), lie_cell(r.lie(1, 2))}]; %#ok<AGROW>
        else
            c = [c, {'', '', ''}]; %#ok<AGROW>
        end
        if has_gram
            g = r.gram;
            c = [c, {sprintf('null %d = %s', g.dim, split_str(g)), ...
                sprintf('%.0e / %.0e', g.gap(1), g.gap(2))}]; %#ok<AGROW>
        else
            c = [c, {'', ''}]; %#ok<AGROW>
        end
        L{end+1} = ['| ', strjoin(c, ' | '), ' |']; %#ok<AGROW>
    end
    L{end+1} = '';
    L{end+1} = '| case | wind | mag | test | rest direction (largest components, scaled to 1) |';
    L{end+1} = '|---|---|---|---|---|';
    for k = 1:numel(rows)
        r = rows(k);
        tests = {};
        if has_lie
            tests = [tests, {{'Lie truth wd=0', r.lie(1, 1).lines}, {'Lie x=y wd=0', r.lie(2, 1).lines}}]; %#ok<AGROW>
        end
        if has_gram
            tests = [tests, {{'Gramian', r.gram.lines}}]; %#ok<AGROW>
        end
        for i = 1:numel(tests)
            lines = tests{i}{2};
            for j = 1:numel(lines)
                L{end+1} = sprintf('| %s | %s | %s | %s | %s |', r.case, r.wind, r.mag, tests{i}{1}, ...
                    short_line(lines{j}, 9)); %#ok<AGROW>
            end
        end
    end
    L{end+1} = '';
end
if has_gram
    L{end+1} = '| case | wind | mag | sigma tilt about magnetic north [mrad] | sigma tilt about magnetic east [mrad] |';
    L{end+1} = '|---|---|---|---|---|';
    for k = 1:numel(rows)
        r = rows(k);
        L{end+1} = sprintf('| %s | %s | %s | %s | %s |', r.case, r.wind, r.mag, ...
            bound_str(r.gram.sigma_tilt(1), t), bound_str(r.gram.sigma_tilt(2), t)); %#ok<AGROW>
    end
    L{end+1} = '';
end
if isfield(res, 'mod_sweep') && ~isempty(res.mod_sweep)
    S = res.mod_sweep;
    L{end+1} = ['| a | f [Hz] |', sprintf(' %s %s mag %s: sigma tilt about mag. north / east [mrad] |', S(1).case, S(1).wind, S(1).mag), ...
        sprintf(' mag %s |', S(2:end).mag)];
    L{end+1} = ['|---|---|', repmat('---|', 1, numel(S))];
    for i = 1:numel(S(1).a)
        for j = 1:numel(S(1).f)
            c = cell(1, numel(S));
            for m = 1:numel(S)
                c{m} = [bound_str(S(m).sigma(i, j, 1), t), ' / ', bound_str(S(m).sigma(i, j, 2), t)];
            end
            L{end+1} = sprintf('| %.1f | %.1f | %s |', S(1).a(i), S(1).f(j), strjoin(c, ' | ')); %#ok<AGROW>
        end
    end
    L{end+1} = '';
end
c = res.cost;
L{end+1} = '| a | f [Hz] | vertical displacement [m] | vertical speed [m/s] | horizontal displacement [m] | airspeed signal per mrad [mm/s] | gust-limited sigma tilt [mrad] |';
L{end+1} = '|---|---|---|---|---|---|---|';
for i = 1:numel(c.a)
    for j = 1:numel(c.f)
        L{end+1} = sprintf('| %.1f | %.1f | %.3f | %.3f | %.3f | %.2f | %.0f |', c.a(i), c.f(j), ...
            c.z_amp(i, j), c.vz_amp(i, j), c.x_amp(i, j), c.signal(i, j), 1e3*c.sigma_tilt_gust(i, j)); %#ok<AGROW>
    end
end
txt = strjoin(L, sprintf('\n'));
fprintf('%s\n', txt);
end

function s = lie_cell(l)
s = sprintf('%d/%d, null = %s', l.rank, l.n, split_str(l));
end

function s = split_str(g)
s = sprintf('%d pos + %d off', g.n_pos, g.n_off);
if g.n_yaw > 0
    s = [s, sprintf(' + %d yaw', g.n_yaw)];
end
if g.n_rest > 0
    s = [s, sprintf(' + **%d rest**', g.n_rest)];
end
end

function s = short_line(line, k)
parts = strsplit(strtrim(line), ' ');
parts = reshape(parts(1:2*floor(numel(parts)/2)), 2, []);
k = min(k, size(parts, 2));
s = strjoin(cellfun(@(a, b) [a, ' ', b], parts(1, 1:k), parts(2, 1:k), 'UniformOutput', false), ', ');
end

function s = bound_str(x, t)
if x > t.crlb_unbounded
    s = 'not separable';
else
    s = sprintf('%.3g', 1e3*x);
end
end
