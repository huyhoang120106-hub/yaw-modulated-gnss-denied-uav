function R = check_b3a(which)
%CHECK_B3A Stage B3a (analysis/staged/B3a_criteria.md): 3D controller and plant checks A1-A7
%   with truth-state feedback. CHECK_B3A() runs all; CHECK_B3A({'A1', 'A3'}) a subset.
root = add_project_paths();
for d = {'wpr', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
if nargin < 1
    which = {'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7'};
end
p = params_default();
p3 = p3_params(p);
mp = p3_mission_params(p, p3);
pl = mp.pl;
g = p.g;
d2r = pi/180;
alt = -mp.alt;
R = struct();
ok = true;
dirs = [0 90 180 270]*d2r;
if any(strcmp(which, 'A1'))
    worst = [0 0];
    for s = [0 7 14]
        for dr = dirs
            if s == 0 && dr > 0
                continue;
            end
            w = s*[cos(dr); sin(dr); 0];
            ref = @(t) struct('p', [0; 0; alt], 'v', zeros(3, 1), 'a', zeros(3, 1), 'psi', 0);
            o = struct('T', 60, 'wind', struct('mean', w, 'sigma_u', 0), 'ref', ref);
            r = p3_mission(p, p3, mp, 92101, o);
            xt = p3_trim(pl, g, w, 0);
            Rt = quat2rot_hamilton(xt(7:10));
            k = r.log.t >= 20;
            ep = max(sqrt(sum((r.log.p(:, k) - r.log.p_ref(:, k)).^2, 1)));
            ea = max(arrayfun(@(j) rot_angle(Rt.'*r.log.R(:, :, j)), find(k)));
            worst = max(worst, [ep, ea/d2r]);
        end
    end
    pa = worst(1) <= 0.1 && worst(2) <= 0.5;
    ok = ok && pa;
    fprintf('A1 hover (0/7/14 m/s x 4 dir): max |e_p| %.3f m, max attitude vs trim %.3f deg -> %s\n', worst, pf(pa));
    R.A1 = worst;
end
if any(strcmp(which, 'A2')) || any(strcmp(which, 'A4'))
    tm = p2d_truth_model(p);
    worst = [0 0];
    a4 = 0;
    for s = [3 8 14]
        for dr = dirs
            w = s*[cos(dr); sin(dr); 0];
            vg = [mp.v; 0; 0];
            if norm(vg - w) > mp.va_max
                continue;
            end
            o = struct('T', 60, 'wind', struct('mean', w, 'sigma_u', 0), 'ref', @(t) ramp_ref(t, mp, alt));
            r = p3_mission(p, p3, mp, 92101, o);
            xt = p3_trim(pl, g, w - vg, 0);
            Rt = quat2rot_hamilton(xt(7:10));
            k = r.log.t >= 30;
            ep = max(sqrt(sum((r.log.p(:, k) - r.log.p_ref(:, k)).^2, 1)));
            ea = max(arrayfun(@(j) rot_angle(Rt.'*r.log.R(:, :, j)), find(k)));
            worst = max(worst, [ep, ea/d2r]);
            th2 = norm(p2d_trim_tilt(w(1:2) - vg(1:2), 0, tm));
            th3 = tan(mean(r.log.tilt(k)));
            if norm(w - vg) >= 3
                a4 = max(a4, abs(th3/th2 - 1));
            end
            fprintf('   A2 wind %2d m/s dir %3.0f: e_p %.3f m, att %.3f deg | A4 tan(tilt3D) %.4f vs 2D %.4f\n', s, dr/d2r, ep, ea/d2r, th3, th2);
        end
    end
    if any(strcmp(which, 'A2'))
        pa = worst(1) <= 0.2 && worst(2) <= 0.5;
        ok = ok && pa;
        fprintf('A2 straight flight: max |e_p| %.3f m, attitude vs trim %.3f deg -> %s\n', worst, pf(pa));
        R.A2 = worst;
    end
    if any(strcmp(which, 'A4'))
        pa = a4 <= 0.05;
        ok = ok && pa;
        fprintf('A4 2D consistency: max |tan(tilt3D)/tilt2D - 1| %.4f -> %s\n', a4, pf(pa));
        R.A4 = a4;
    end
end
if any(strcmp(which, 'A3'))
    w = 8*[cos(30*d2r); sin(30*d2r); 0];
    M = zeros(5, 4);
    for i = 1:5
        o = struct('T', 300, 'wind', struct('mean', w, 'sigma_u', 1.5), 'ref', @(t) ramp_ref(t, mp, alt));
        r = p3_mission(p, p3, mp, 92100 + i, o);
        k = r.log.t >= 30;
        e = r.log.p(:, k) - r.log.p_ref(:, k);
        M(i, :) = [sqrt(mean(sum(e(1:2, :).^2, 1))), sqrt(mean(e(3, :).^2)), r.frac_sat, r.frac_clamp];
    end
    m = max(M, [], 1);
    pa = m(1) <= 2 && m(2) <= 1 && m(3) <= 0.05 && m(4) <= 0.05;
    ok = ok && pa;
    fprintf('A3 gust sigma 1.5 (5 seeds, worst): horiz RMS %.3f m, alt RMS %.3f m, tilt-limit %.3f, clamp %.3f -> %s\n', m, pf(pa));
    R.A3 = M;
end
if any(strcmp(which, 'A5'))
    w = 8*[cos(30*d2r); sin(30*d2r); 0];
    o = struct('T', 120, 'wind', struct('mean', w, 'sigma_u', 0), 'ref', @(t) step_ref(t, mp, alt));
    r = p3_mission(p, p3, mp, 92101, o);
    e = r.log.p - r.log.p_ref;
    k1 = r.log.t >= 40 & r.log.t < 80;
    k2 = r.log.t >= 80;
    eh1 = max(sqrt(sum(e(1:2, k1).^2, 1)));
    ez1 = max(abs(e(3, k1)));
    eh2 = max(sqrt(sum(e(1:2, k2).^2, 1)));
    pa = eh1 <= 1 && ez1 <= 0.5 && eh2 <= 0.5;
    ok = ok && pa;
    fprintf('A5 coupling: heading step horiz %.3f m, alt %.3f m; altitude step horiz %.3f m -> %s\n', eh1, ez1, eh2, pf(pa));
    R.A5 = [eh1 ez1 eh2];
end
if any(strcmp(which, 'A6'))
    w = 8*[cos(30*d2r); sin(30*d2r); 0];
    o = struct('T', 60, 'wind', struct('mean', w, 'sigma_u', 1.5), 'ref', @(t) ramp_ref(t, mp, alt));
    r1 = p3_mission(p, p3, mp, 92101, o);
    o.h = 1e-3;
    r2 = p3_mission(p, p3, mp, 92101, o);
    d = max(sqrt(sum((r1.log.p - r2.log.p).^2, 1)));
    pa = d <= 0.05;
    ok = ok && pa;
    fprintf('A6 numerics h 2.5 ms vs 1 ms: max position difference %.4f m -> %s\n', d, pf(pa));
    R.A6 = d;
end
if any(strcmp(which, 'A7'))
    Dd = p3_draw_run(p, p3, 92101, 1);
    w = 8*[cos(30*d2r); sin(30*d2r); 0];
    o = struct('T', Dd.t_loss + 300, 'wind', struct('mean', w, 'sigma_u', 1.5));
    r = p3_mission(p, p3, mp, 92101, o);
    fin = all(isfinite(r.log.p(:)));
    k = r.log.t >= 60;
    e = r.log.p(:, k) - r.log.p_ref(:, k);
    pa = fin;
    ok = ok && pa;
    fprintf('A7 smoke mission (t_loss %.0f s, %.0f s flight): finite %d, horiz RMS %.3f m, wall %.0f s (%.2f x real time) -> %s\n', ...
        Dd.t_loss, o.T, fin, sqrt(mean(sum(e(1:2, :).^2, 1))), r.wall, r.wall/o.T, pf(pa));
    R.A7 = r.wall;
end
R.ok = ok;
fprintf('\nB3a (%s): %s\n', strjoin(which, ', '), pf(ok));
end

function r = ramp_ref(t, mp, alt)
% straight North: minimum-jerk speed-up from hover to mp.v over 10 s, then constant
T = 10;
x = min(t/T, 1);
if t < T
    d = mp.v*T*(2.5*x^4 - 3*x^5 + x^6);
    v = mp.v*(10*x^3 - 15*x^4 + 6*x^5);
    a = mp.v/T*(30*x^2 - 60*x^3 + 30*x^4);
else
    d = mp.v*T/2 + mp.v*(t - T);
    v = mp.v;
    a = 0;
end
r = struct('p', [d; 0; alt], 'v', [v; 0; 0], 'a', [a; 0; 0], 'psi', 0);
end

function r = step_ref(t, mp, alt)
% ramp_ref with a 90 deg heading step at 40 s and a 2 m climb step at 80 s
r = ramp_ref(t, mp, alt);
if t >= 40
    r.psi = pi/2;
end
if t >= 80
    r.p(3) = alt - 2;
end
end

function a = rot_angle(Rr)
a = acos(min(max((trace(Rr) - 1)/2, -1), 1));
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
