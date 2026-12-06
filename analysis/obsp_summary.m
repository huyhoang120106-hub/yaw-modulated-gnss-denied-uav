function S = obsp_summary(files, dtc)
%OBSP_SUMMARY Stage OBS-P readings, checks and decision (analysis/staged/env/OBSP_criteria.md).
%   S = OBSP_SUMMARY(files, dtc): files = OBSP_RUN outputs (parts), dtc = OBSP_DTCHECK result.
%   Per cell, the bound is the median of |e| over the mixture of the CRB Gaussians of all wind
%   directions and t_loss values (equal weights; ENV draws both per seed), at each second after
%   the loss: e300_b = at 300 s, T50_b = first second it reaches g.eps50 (300 if never, as ENV-G).
%   Ratios against the ENV-G medians: rho = e300_X / e300_b, tau = T50_X / T50_b.
[~, ~, g] = obsp_params();
C = [];
for i = 1:numel(files)
    Z = load(files{i});
    C = [C, Z.R.cases]; %#ok<AGROW>
end
beyond = 1;                         % [-] CHECK: rho_kdall < 1 -> BEYOND the bound
far = 2;                            % [-] CHECK: rho >= 2 -> FAR / LARGE headroom
small = 1.25;                       % [-] CHECK: rho_khgm < 1.25 -> SMALL headroom
trim_max = 1e-6;                    % [m/s^2] CHECK: V2
dt_tol = 0.05;                      % [-] CHECK: V4
reuse_tol = 1e-6;                   % [-] CHECK: V4b
dec = {'dry05', 'dry10'};           % decision cells (synthetic turbulence with an OU / Dryden-longitudinal match)
trim = max([C.trim_res]);
ok2 = trim <= trim_max;
ok4 = isstruct(dtc) && abs(dtc.rel) <= dt_tol;
sel = strcmp({C.cell}, 'dry05') & abs([C.dir]) < 1e-9 & [C.t_loss] == 360 & [C.dwdt] == g.dwdt_primary;
reuse = NaN;
if isstruct(dtc) && any(sel)
    reuse = (obsp_medr(C(find(sel, 1)).P_ph(:, :, end)) - dtc.m300(1))/dtc.m300(1);
end
ok4b = abs(reuse) <= reuse_tol;
fprintf('OBS-P: CRB of the horizontal position after the loss (truth model, ENV branch) against ENV-G\n');
fprintf('files %d; cases %d\n', numel(files), numel(C));
fprintf('V2 trim residual max %.2g m/s^2 (<= %g): %s\n', trim, trim_max, pf(ok2));
if isstruct(dtc)
    fprintf('V4 dt halved (dry05, dir 0, t_loss 360): median radius at 300 s %.2f -> %.2f m, change %+.3f (<= %g): %s\n', ...
        dtc.m300(1), dtc.m300(2), dtc.rel, dt_tol, pf(ok4));
end
fprintf('V4b re-used against fresh Jacobians: %+.1e (<= %g): %s\n', reuse, reuse_tol, pf(ok4b));
fprintf('(V1: tests/test_bnd.m, run separately)\n');
Bd = struct();
for w = g.dwdt
    tag = '';
    if w == g.dwdt_primary
        tag = ' (PRIMARY)';
    end
    fprintf('\nwind-rate std %g m/s^2%s; bound = mixture median over directions and t_loss\n', w, tag);
    fprintf('  %-8s | bound: med|e| at 60 / 120 / 300 s [m], T50 [s] | E0, kdall, khgm: e300 / bound, T50 / bound\n', 'cell');
    for c = g.cells
        q = C(strcmp({C.cell}, c.name) & [C.dwdt] == w);
        mt = zeros(1, numel(g.t_out));
        for k = 1:numel(g.t_out)
            P = arrayfun(@(x) x.P_ph(:, :, k), q, 'UniformOutput', false);
            mt(k) = obsp_medr(cat(3, P{:}));
        end
        i50 = find(mt >= g.eps50, 1);
        T50b = g.t_out(end);
        if ~isempty(i50)
            T50b = g.t_out(i50);
        end
        e300b = mt(end);
        ix = @(t) find(g.t_out == t, 1);
        E = g.emp.(c.name);
        fprintf('  %-8s | %6.1f / %6.1f / %6.1f, T50 %3d | rho %s | tau %s\n', c.name, mt(ix(60)), mt(ix(120)), ...
            e300b, T50b, sprintf('%5.2f ', E.e300/e300b), sprintf('%5.2f ', E.T50/T50b));
        if w == g.dwdt_primary
            Bd.(c.name) = struct('m', mt, 'e300', e300b, 'T50', T50b, 'rho', E.e300/e300b, 'tau', E.T50/T50b);
            if strcmp(c.name, 'dry05')
                fprintf('  %-8s | (dry05 bound)                                | rho %s | tau %s\n', 'vk05', ...
                    sprintf('%5.2f ', g.emp.vk05.e300/e300b), sprintf('%5.2f ', g.emp.vk05.T50/T50b));
            end
        end
    end
end
% sensitivity: per t_loss (primary wind-rate std)
fprintf('\nper t_loss (primary): bound median |e| at 300 s [m] (mixture over directions)\n');
for c = g.cells
    v = zeros(1, numel(g.t_loss));
    for it = 1:numel(g.t_loss)
        q = C(strcmp({C.cell}, c.name) & [C.dwdt] == g.dwdt_primary & [C.t_loss] == g.t_loss(it));
        P = arrayfun(@(x) x.P_ph(:, :, end), q, 'UniformOutput', false);
        v(it) = obsp_medr(cat(3, P{:}));
    end
    fprintf('  %-8s %s\n', c.name, sprintf('t_loss %d: %7.1f   ', [g.t_loss; v]));
end
% decision
rk = arrayfun(@(i) Bd.(dec{i}).rho(2), 1:numel(dec));
rh = arrayfun(@(i) Bd.(dec{i}).rho(3), 1:numel(dec));
if all(rk < beyond)
    q1 = 'BEYOND';
elseif all(rk >= far)
    q1 = 'FAR';
else
    q1 = 'NEAR';
end
if all(rh >= far)
    q2 = 'LARGE';
elseif all(rh < small)
    q2 = 'SMALL';
else
    q2 = 'MODERATE';
end
valid = ok2 && ok4 && ok4b;
fprintf('\nDECISION (primary, cells %s)\n', strjoin(dec, ', '));
fprintf('  Q1 kdall e300 / bound: %s -> %s\n', sprintf('%.2f ', rk), q1);
fprintf('  Q2 headroom of an honest filter, khgm e300 / bound: %s -> %s\n', sprintf('%.2f ', rh), q2);
if ~valid
    fprintf('  -> INCONCLUSIVE (validity check failed)\n');
end
S = struct('B', Bd, 'q1', q1, 'q2', q2, 'valid', valid, 'trim', trim, 'reuse', reuse);
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
