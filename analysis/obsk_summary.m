function S = obsk_summary(files, dtc)
%OBSK_SUMMARY Stage OBS-K readings, checks and decision (analysis/staged/env/OBSK_criteria.md).
%   S = OBSK_SUMMARY(files, dtc): files = cell list of OBSK_RUN outputs (the parts), dtc = the
%   OBSK_DTCHECK result (V4). Prints the tables and the decision.
%   Readings per (case, sigma_u, t_loss, dwdt, wind direction), from the CRB at t_loss:
%     s_k   std of the mean horizontal drag scale (k_x + k_y) / 2 (relative; kdall's logged quantity)
%     s_w   rms std of the mean wind (N, E) [m/s];  s_b  rms std of b_a (x, y) [m/s^2]
%     r_kw  correlation of the mean drag scale with the along-course (North) mean wind
%     r_kb  correlation of the mean drag scale with b_a x (along-course body axis at t_loss)
%   Primary: t_loss = g.t_loss_primary, dwdt = g.dwdt_primary, sigma_u = 0.5 and 1.0; median over
%   the wind directions (ratios are taken per direction, then the median).
[~, ~, g] = obsk_params();
C = [];
Gm = [];
for i = 1:numel(files)
    Z = load(files{i});
    C = [C, Z.R.cases]; %#ok<AGROW>
    Gm = [Gm, Z.R.gram]; %#ok<AGROW>
end
z_info = 2;                         % [-] CHECK: e_kd within 2 sigma -> INFO-LIMITED
z_bias = 5;                         % [-] CHECK: e_kd beyond 5 sigma -> MODEL-BIAS
g_eff = 2;                          % [-] CHECK: excitation gain >= 2 -> EFFECTIVE
g_none = 1.25;                      % [-] CHECK: excitation gain < 1.25 -> NONE
trim_max = 1e-6;                    % [m/s^2] CHECK: V2 largest trim residual
dt_tol = 0.05;                      % [-] CHECK: V4 relative change of s_k with dt halved
reuse_tol = 1e-6;                   % [-] CHECK: V4b relative difference, re-used against fresh Jacobians
b = obsk_params();
nd = numel(g.w_dir);
rd = @(x) round(x*1e6)/1e6;
key = @(c) sprintf('%s|%g|%d|%g', c.case, c.sigma_u, c.t_loss, c.dwdt);
rd_dir = arrayfun(@(c) rd(c.dir), C);
% per case value table
val = @(c) readings(c);
F = struct();
for i = 1:numel(C)
    k = matlab.lang.makeValidName(key(C(i)));
    if ~isfield(F, k)
        F.(k) = NaN(nd, 5);
    end
    j = find(abs(rd(g.w_dir) - rd_dir(i)) < 1e-9, 1);
    F.(k)(j, :) = val(C(i));
end
getf = @(cs, s, t, w) F.(matlab.lang.makeValidName(sprintf('%s|%g|%d|%g', cs, s, t, w)));
nmiss = 0;
fn = fieldnames(F);
for i = 1:numel(fn)
    nmiss = nmiss + sum(isnan(F.(fn{i})(:, 1)));
end
% checks
trim = max(arrayfun(@(c) c.feas.trim_res, C));
ok2 = trim <= trim_max;
feas_ok = struct();
for cs = g.cases
    f = arrayfun(@(c) c.feas.acc <= b.feas.acc + 1e-9 && c.feas.bank <= b.feas.bank + 1e-9, ...
        C(strcmp({C.case}, cs{1})));
    feas_ok.(cs{1}) = all(f);
end
ok4 = isstruct(dtc) && all(abs(dtc.rel) <= dt_tol);
reuse = NaN(2, 1);                  % V4b: OBSK_RUN (Jacobian re-use, A(wg, wg) set per sigma_u) against
if isstruct(dtc)                    % OBSK_DTCHECK (fresh linearisation) at the same setting, step b.dt
    cs0 = {'S0', 'S1'};
    for i = 1:2
        X = F.(matlab.lang.makeValidName(sprintf('%s|%g|%d|%g', cs0{i}, 0.5, g.t_loss_primary, g.dwdt_primary)));
        j = find(abs(rd(g.w_dir)) < 1e-9, 1);
        reuse(i) = (X(j, 1) - dtc.sk(i, 1))/dtc.sk(i, 1);
    end
    ok4 = ok4 && all(abs(reuse) <= reuse_tol);
end
t1 = g.t_loss_primary;
w1 = g.dwdt_primary;
fprintf('OBS-K: posterior CRB at t_loss of the drag scale, mean wind and b_a (truth model, GNSS phase)\n');
fprintf('files %d; missing direction entries %d; cases %d\n\n', numel(files), nmiss, numel(C));
fprintf('V2 trim residual max %.2g m/s^2 (<= %g): %s\n', trim, trim_max, pf(ok2));
for cs = g.cases
    fa = arrayfun(@(c) c.feas.acc, C(strcmp({C.case}, cs{1})));
    fb = arrayfun(@(c) c.feas.bank, C(strcmp({C.case}, cs{1})));
    fprintf('V3 feasibility %s: acc max %.2f m/s^2 (<= %g), bank max %.1f deg (<= %.0f): %s\n', cs{1}, ...
        max(fa), b.feas.acc, max(fb)*180/pi, b.feas.bank*180/pi, pf(feas_ok.(cs{1})));
end
if isstruct(dtc)
    fprintf('V4 dt halved (S0, S1; dir 0, sigma 0.5, primary t_loss, dwdt): s_k change %s (<= %g): %s\n', ...
        sprintf('%+.3f ', dtc.rel), dt_tol, pf(all(abs(dtc.rel) <= dt_tol)));
    fprintf('V4b re-used against fresh Jacobians (S0, S1): %s (<= %g): %s\n', sprintf('%+.1e ', reuse), ...
        reuse_tol, pf(all(abs(reuse) <= reuse_tol)));
else
    fprintf('V4 dt check: not available: FAIL\n');
end
fprintf('(V1: tests/test_bnd.m, run separately)\n\n');
% primary readings
lab = {'s_k', 's_w [m/s]', 's_b [m/s^2]', 'r_kw', 'r_kb'};
for t = g.t_loss
    for w = g.dwdt
        tag = '';
        if t == t1 && w == w1
            tag = '  (PRIMARY)';
        end
        fprintf('t_loss %d s, dwdt %g m/s^2%s: median over %d wind directions\n', t, w, tag, nd);
        fprintf('  %-6s %-8s %10s %10s %12s %8s %8s | gain S0/case: s_k  s_w  s_b\n', 'case', 'sigma_u', lab{:});
        for s = g.sigma_u
            X0 = getf('S0', s, t, w);
            for cs = g.cases
                X = getf(cs{1}, s, t, w);
                gk = median(X0(:, 1)./X(:, 1));
                gw = median(X0(:, 2)./X(:, 2));
                gb = median(X0(:, 3)./X(:, 3));
                fprintf('  %-6s %-8.2f %10.4f %10.4f %12.2e %8.2f %8.2f | %5.2f %5.2f %5.2f\n', cs{1}, s, ...
                    median(X(:, 1)), median(X(:, 2)), median(X(:, 3)), median(X(:, 4)), median(X(:, 5)), gk, gw, gb);
            end
        end
    end
end
% structural Gramian (excitation window, primary t_loss)
fprintf('\nStructural Gramian of the last %g s before t_loss (t_loss %d): median over directions\n', g.T_exc, t1);
for cs = g.cases
    q = Gm(strcmp({Gm.case}, cs{1}) & [Gm.t_loss] == t1);
    fprintf('  %s: rank %s of %d, k_d separability %.3g [min %.3g, max %.3g]\n', cs{1}, ...
        mat2str(unique([q.rank])), q(1).n, median([q.sep_kd]), min([q.sep_kd]), max([q.sep_kd]));
end
% decision
fprintf('\nDECISION (primary: t_loss %d s, dwdt %g, median over directions)\n', t1, w1);
iz = find(g.sigma_u > 0);
zz = NaN(1, numel(iz));
Gy = NaN(1, numel(iz));
Gs = NaN(1, numel(iz));
for j = 1:numel(iz)
    s = g.sigma_u(iz(j));
    X0 = getf('S0', s, t1, w1);
    zz(j) = g.e_kd(iz(j))/median(X0(:, 1));
    X1 = getf('S1', s, t1, w1);
    X2 = getf('S2', s, t1, w1);
    Gy(j) = median(X0(:, 1)./X1(:, 1));
    Gs(j) = median(X0(:, 1)./X2(:, 1));
    fprintf('  sigma_u %.1f: kdall error %.2f = %.1f x s_k(S0); gain yaw S1 %.2f, speed S2 %.2f\n', ...
        s, g.e_kd(iz(j)), zz(j), Gy(j), Gs(j));
end
if all(zz <= z_info)
    q1 = 'INFO-LIMITED';
elseif all(zz >= z_bias)
    q1 = 'MODEL-BIAS';
else
    q1 = 'PARTIAL';
end
q2y = gain_class(Gy, g_eff, g_none, feas_ok.S1);
q2s = gain_class(Gs, g_eff, g_none, feas_ok.S2);
valid = ok2 && ok4;
fprintf('  Q1 (is kdall''s drag-scale error within the information of the GNSS phase?): %s\n', q1);
fprintf('  Q2 yaw sweep separates k_d: %s; speed modulation: %s\n', q2y, q2s);
if ~valid
    fprintf('  -> INCONCLUSIVE (validity check failed; V1 is checked separately)\n');
end
S = struct('F', F, 'gram', Gm, 'z', zz, 'Gy', Gy, 'Gs', Gs, 'q1', q1, 'q2y', q2y, 'q2s', q2s, ...
    'valid', valid, 'trim', trim, 'feas_ok', feas_ok);
end

function x = readings(c)
% s_k, s_w, s_b, r_kw, r_kb of one case (P_sel order: kd x, y; wm N, E; ba x, y).
P = c.P_sel;
a = [0.5; 0.5; 0; 0; 0; 0];
sk = sqrt(a.'*P*a);
sw = sqrt(trace(P(3:4, 3:4))/2);
sb = sqrt(trace(P(5:6, 5:6))/2);
rkw = (a.'*P(:, 3))/(sk*sqrt(P(3, 3)));
rkb = (a.'*P(:, 5))/(sk*sqrt(P(5, 5)));
x = [sk, sw, sb, rkw, rkb];
end

function c = gain_class(G, g_eff, g_none, feas)
if ~feas
    c = 'INFEASIBLE';
elseif all(G >= g_eff)
    c = 'EFFECTIVE';
elseif all(G < g_none)
    c = 'NONE';
else
    c = 'PARTIAL';
end
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
