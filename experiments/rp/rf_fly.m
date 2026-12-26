function [F, o] = rf_fly(F, d, cut, k_end, keep)
%RF_FLY The recorded sensor stream through one filter, one 200 Hz step at a time; no GNSS sample measured after CUT [s] reaches it.
%   [F, o] = RF_FLY(F, d, cut, k_end, keep): k_end = last step; keep true = also store what the vehicle layer needs at the GNSS epochs.
%   The compass heading is made here from the magnetometer sample and the filter's OWN roll and pitch, turned to true north, and used once, in the step of that sample (RF_STEP; S8 gave a new heading at every step).
%   o, at the GNSS epochs (every 40 steps): k, e (2 x n, filter minus logged GNSS position, north and east; NaN without a fix), p (the filter's own), Ppp (3 x n: NN, NE, EE), n_after (GNSS samples passed after the cut: must be 0).
nk = double(d.n);
ig = zeros(1, nk); ig(d.kg(d.kg >= 1 & d.kg <= nk)) = find(d.kg >= 1 & d.kg <= nk);
ib = zeros(1, nk); ib(d.kb(d.kb >= 1 & d.kb <= nk)) = find(d.kb >= 1 & d.kb <= nk);
im = zeros(1, nk); im(d.km(d.km >= 1 & d.km <= nk)) = find(d.km >= 1 & d.km <= nk);
ix = F.em.ix;
dt = d.dt;
n = floor(k_end/40);
o = struct('k', 40*(1:n), 'e', NaN(2, n), 'p', NaN(2, n), 'Ppp', NaN(3, n), 'n_after', 0);
if keep
    o.R = NaN(9, n); o.ba = NaN(2, n); o.dn = NaN(2, n);
end
decl = atan2(d.B(2), d.B(1));
R = quat2rot_hamilton(F.x(ix.nq));
head = atan2(R(2, 1), R(1, 1));
gm = isfield(d, 'head');                                    % simulated record (check V1): the heading itself is recorded, and the filter starts in mid-flight at step k0
k0 = 0;
if isfield(d, 'k0')
    k0 = d.k0;
    o.px = zeros(3, 0);
end
for k = 1:k_end
    gy = d.gyro(:, k);
    s = struct('t', (k0 + k)*dt, 'k', k0 + k, 'gyro', gy, 'acc', d.acc(:, k), 'head', head, 'zb', [], 'zg', [], 'zv', [], 'zm', []);
    if gm
        s.head = d.head(k);
    else
        R = quat2rot_hamilton(F.x(ix.nq));
        head = head + dt*yawrate(R, gy - bg(F, ix));
        s.head = head;
    end
    if im(k)
        s.zm = d.zm(:, im(k));
        if ~gm
            m = tilt(R)*s.zm;
            head = atan2(-m(2), m(1)) + decl;
            s.head = head;
        end
    end
    if ib(k)
        s.zb = d.zb(ib(k));
    end
    i = ig(k);
    if i && d.t_last(i) <= cut && all(isfinite(d.zg(:, i)))
        s.zg = d.zg(:, i);
        s.zv = d.zv(:, i);
    end
    if ~isempty(s.zg) && k*dt > cut
        o.n_after = o.n_after + 1;
    end
    if gm
        F = p3n_flyer_step(F, s);
    else
        F = rf_step(F, s, im(k) > 0, dt);
    end
    if gm && mod(k - d.kx, 200) == 0
        o.px(:, end + 1) = [k; F.x(ix.np(1:2))];            % check V1: the filter's position at the flight's own 1 Hz log steps
    end
    if i
        j = k/40;
        o.p(:, j) = F.x(ix.np(1:2));
        o.e(:, j) = o.p(:, j) - d.zg(1:2, i);
        o.Ppp(:, j) = [F.P(ix.p(1), ix.p(1)); F.P(ix.p(1), ix.p(2)); F.P(ix.p(2), ix.p(2))];
        if keep
            o.R(:, j) = reshape(quat2rot_hamilton(F.x(ix.nq)), 9, 1);
            o.ba(:, j) = F.x(ix.ba(1:2) + numel(ix.nq) - numel(ix.th));
            o.dn(:, j) = F.post.dn;
        end
        if ~all(isfinite(F.x))
            return;                                         % diverged: the rest stays NaN
        end
    end
end
end

function r = yawrate(R, w)
% d/dt atan2(R21, R11) for the body rate w
b = R*w;
r = b(3) - R(3, 1)*(R(1, 1)*b(1) + R(2, 1)*b(2))/(R(1, 1)^2 + R(2, 1)^2);
end

function T = tilt(R)
% body -> the level frame of the same heading (3-2-1 roll and pitch only)
y = atan2(R(2, 1), R(1, 1));
T = [cos(y), sin(y), 0; -sin(y), cos(y), 0; 0, 0, 1]*R;
end

function b = bg(F, ix)
% the filter's own gyro bias
if strcmp(F.kind, 'e3p')
    b = F.x(ix.nbg);
else
    b = F.x(ix.bg + numel(ix.nq) - numel(ix.th));
end
end
