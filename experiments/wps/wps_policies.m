function pols = wps_policies(s, names)
%WPS_POLICIES The WP-S heading policies (analysis/decision_criterion_wps.md).
%   pols = WPS_POLICIES(s) lists P0, P1, P2_<T>, P3, P4_<L> and H1; s = WPS_PARAMS.
%   pols = WPS_POLICIES(s, names) returns the named ones in that order. Fields:
%     name, kind ('P0' ... 'P4', 'H1'), T (P2 period), L (P4 / H1 lead before t_loss),
%     pre_rate (P3 rotation rate), amp, rate (sweep amplitude and rate), land
%     (Part E: landing at t_loss + land; NaN = none). A name '<policy>_L<s>' gives
%     the landing variant of <policy> at t_loss + s.
base = struct('name', '', 'kind', '', 'T', NaN, 'L', NaN, 'pre_rate', NaN, ...
    'amp', s.yaw_amp, 'rate', s.yaw_rate, 'land', NaN);
pols = repmat(base, 1, 0);
pols = [pols, setfields(base, 'P0', 'P0', NaN, NaN, NaN)];
pols = [pols, setfields(base, 'P1', 'P1', NaN, NaN, NaN)];
for T = s.p2_T
    pols = [pols, setfields(base, sprintf('P2_%d', T), 'P2', T, NaN, NaN)];
end
pols = [pols, setfields(base, 'P3', 'P3', NaN, NaN, s.p3_rate)];
for L = s.p4_L
    pols = [pols, setfields(base, sprintf('P4_%d', L), 'P4', NaN, L, NaN)];
end
pols = [pols, setfields(base, 'H1', 'H1', NaN, s.h1_lead, NaN)];
if nargin >= 2
    all_pols = pols;
    for i = 1:numel(names)
        tk = regexp(names{i}, '^(.+)_L(\d+)$', 'tokens', 'once');
        if ~isempty(tk)
            b = all_pols(strcmp({all_pols.name}, tk{1}));
            if isempty(b)
                error('wps_policies:name', 'Unknown policy ''%s''.', tk{1});
            end
            b.name = names{i};
            b.land = str2double(tk{2});
            pols(end + 1) = b; %#ok<AGROW>
        end
    end
    [ok, j] = ismember(names, {pols.name});
    if ~all(ok)
        error('wps_policies:name', 'Unknown policy ''%s''.', names{find(~ok, 1)});
    end
    pols = pols(j);
end
end

function b = setfields(b, nm, kind, T, L, pr)
b.name = nm;
b.kind = kind;
b.T = T;
b.L = L;
b.pre_rate = pr;
end
