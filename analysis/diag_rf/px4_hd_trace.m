% Diagnosis (stage A, dev logs): why the PX4 port with the heading sample (e0p_def_hd) is off GNSS before the cut on a few logs. RFM = converted log, RFF = flyer, OUT = output.
root = '/home/user/yaw-modulated-gnss-denied-uav'; addpath(fullfile(root, 'checks')); add_project_paths();
for q = {'wpr', 'wpn', 'p3d', 'p2', 'rp'}, addpath(fullfile(root, 'experiments', q{1})); end
warning('off', 'all'); d = rf_load(getenv('RFM')); b = rf_build(d, 3);
F = rf_make(getenv('RFF'), b, d, []); ix = F.em.ix; dt = d.dt; nk = min(double(d.n), round(str2double(getenv('TEND'))/dt));
ig = zeros(1, nk); q = d.kg >= 1 & d.kg <= nk; ig(d.kg(q)) = find(q); ib = zeros(1, nk); q = d.kb >= 1 & d.kb <= nk; ib(d.kb(q)) = find(q); im = zeros(1, nk); q = d.km >= 1 & d.km <= nk; im(d.km(q)) = find(q);
decl = atan2(d.B(2), d.B(1)); head = atan2(2*(d.q(1)*d.q(4) + d.q(2)*d.q(3)), 1 - 2*(d.q(3)^2 + d.q(4)^2)); T = [];
for k = 1:nk
    s = struct('t', k*dt, 'k', k, 'gyro', d.gyro(:, k), 'acc', d.acc(:, k), 'head', head, 'zb', [], 'zg', [], 'zv', [], 'zm', []);
    R = quat2rot_hamilton(F.x(ix.nq)); w = R*(d.gyro(:, k) - F.x(ix.nbg));
    head = head + dt*(w(3) - R(3, 1)*(R(1, 1)*w(1) + R(2, 1)*w(2))/(R(1, 1)^2 + R(2, 1)^2)); s.head = head;
    if im(k)
        s.zm = d.zm(:, im(k)); y = atan2(R(2, 1), R(1, 1)); m = [cos(y) sin(y) 0; -sin(y) cos(y) 0; 0 0 1]*R*s.zm; head = atan2(-m(2), m(1)) + decl; s.head = head;
    end
    if ib(k), s.zb = d.zb(ib(k)); end
    i = ig(k);
    if i && all(isfinite(d.zg(:, i))), s.zg = d.zg(:, i); s.zv = d.zv(:, i); end
    F = rf_step(F, s, im(k) > 0, dt);
    if i
        qv = d.q(:, i)/norm(d.q(:, i)); yr = atan2(2*(qv(1)*qv(4) + qv(2)*qv(3)), 1 - 2*(qv(3)^2 + qv(4)^2));
        nr = [NaN NaN NaN]; if isfield(F.s, 'hd'), nr = [F.s.hd.n_fused F.s.hd.n_rej F.s.hd.n_reset]; end
        T(end + 1, :) = [k*dt, (F.x(ix.np(1:2)) - d.zg(1:2, i))', (F.x(ix.nv) - d.zv(:, i))', atan2(R(2, 1), R(1, 1)), head, yr, acos(max(min(R(3, 3), 1), -1)), F.x(ix.nba)', F.x(ix.nbg)', nr, F.s.t_pf, F.s.t_vf, sqrt(F.P(ix.th(3), ix.th(3))), sqrt(F.P(ix.p(1), ix.p(1)))]; %#ok<SAGROW>
        if ~all(isfinite(F.x)), break; end
    end
end
save('-v7', getenv('OUT'), 'T');
