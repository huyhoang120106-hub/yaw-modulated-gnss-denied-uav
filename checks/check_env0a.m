function ok = check_env0a(od)
%CHECK_ENV0A Stage ENV0a checks K1-K7 (analysis/staged/env/ENV0a_criteria.md) on results/env/env0a_*.
if nargin < 1
    od = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'results', 'env');
end
seeds = 92101:92110;
t_k = 120;                      % [s] CHECK: ratio time after the loss
rmax = 47.25*pi/180;            % [rad/s] CHECK: 45 deg/s + 5 %
tol = 2*pi/180;                 % [rad] CHECK: heading tolerance
ok = true;
B = ld(od, 'light_v5_base_Y0', seeds);
dmax = 0;
for i = 1:numel(B)
    dmax = max(dmax, max(abs(B{i}.e(1, :) - B{i}.e(2, :))));
end
ok = rep(ok, 'K1', numel(B) == 10 && dmax < 1e-6, sprintf('n %d, max |e_E0 - e_std| = %.3g m', numel(B), dmax));
r = ratio(B, 'ins', 'std', t_k);
ok = rep(ok, 'K2', numel(B) == 10 && median(r) >= 2, sprintf('median e_ins/e_std(%d s) = %.2f [%.2f, %.2f]', ...
    t_k, median(r), min(r), max(r)));
L = ld(od, 'calm_v5_lintruth_Y0', seeds);
r = ratio(L, 'lin', 'std', t_k);
ok = rep(ok, 'K3', numel(L) == 10 && median(r) <= 1.5, sprintf('n %d, median e_lin/e_std(%d s) = %.2f [%.2f, %.2f]', ...
    numel(L), t_k, median(r), min(r), max(r)));
H = ld(od, 'steady5_v5_base_Y0', seeds);
r = ratio(H, 'hold', 'std', t_k);
ok = rep(ok, 'K4', numel(H) == 10 && median(r) >= 0.67 && median(r) <= 1.5, ...
    sprintf('n %d, median e_hold/e_std(%d s) = %.2f [%.2f, %.2f]', numel(H), t_k, median(r), min(r), max(r)));
ys = {'Y1', 'Y2'};
ks = {'K5', 'K6'};
tc = [10 26];                   % [s] CHECK: time after detection
dpsi = [pi/2 0];                % [rad] CHECK: heading change at that time
for iy = 1:2
    Y = ld(od, ['light_v5_base_' ys{iy}], seeds);
    eh = zeros(numel(Y), 1);
    rr = zeros(numel(Y), 1);
    for i = 1:numel(Y)
        e = Y{i};
        ps = interp1(e.t, unwrap(e.psi), e.t_det + tc(iy));
        eh(i) = abs(mod(ps - (e.psi0 + dpsi(iy)) + pi, 2*pi) - pi);
        rr(i) = e.rate_max;
    end
    ok = rep(ok, ks{iy}, numel(Y) == 10 && max(eh) <= tol && max(rr) <= rmax, sprintf( ...
        'n %d, max heading error at t_det + %d s = %.2f deg, max |yaw rate| = %.2f deg/s', ...
        numel(Y), tc(iy), max(eh)*180/pi, max(rr)*180/pi));
end
w = zeros(numel(B), 1);
for i = 1:numel(B)
    w(i) = B{i}.wall;
end
fprintf('K7 REPORT: wall per flight (600 s after the loss, 6 members) median %.0f s [%.0f, %.0f]\n', ...
    median(w), min(w), max(w));
nm = names();
for i = 1:numel(B)
    s = '';
    for j = 1:numel(nm)
        s = [s, sprintf(' %s %.0f/%.0f', nm{j}, at(B{i}, nm{j}, t_k), B{i}.e(j, end))]; %#ok<AGROW>
    end
    fprintf('  light Y0 #%d, e at %d s / end:%s\n', i, t_k, s);
end
if ~ok
    error('check_env0a:fail', 'ENV0a: at least one check FAILED');
end
end

function nm = names()
nm = {'E0', 'std', 'ins', 'hold', 'kd', 'cons15', 'lin'};
end

function E = ld(od, tag, seeds)
E = {};
for sd = seeds
    f = fullfile(od, sprintf('env0a_%s_%d.mat', tag, sd));
    if exist(f, 'file')
        Z = load(f);
        e = Z.r.mis.S0(1).env;
        e.wall = Z.r.wall;
        E{end + 1} = e; %#ok<AGROW>
    end
end
end

function v = at(e, name, t)
j = find(abs(e.t - t) < 1e-6, 1);
v = e.e(strcmp(names(), name), j);
end

function r = ratio(E, a, b, t)
r = zeros(numel(E), 1);
for i = 1:numel(E)
    r(i) = at(E{i}, a, t)/at(E{i}, b, t);
end
end

function ok = rep(ok, id, pass, msg)
s = 'FAIL';
if pass
    s = 'PASS';
end
fprintf('%s %s: %s\n', id, s, msg);
ok = ok && pass;
end
