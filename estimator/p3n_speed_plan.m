function q = p3n_speed_plan(F, crs, g)
%P3N_SPEED_PLAN The flight speed after the GNSS loss, chosen by the flyer itself before it leaves the GNSS zone (stage SPEED,
%   analysis/staged/env/SPEED_criteria.md Section 3; user 2026-12-24).
%   q = P3N_SPEED_PLAN(F, crs, g): F the flyer (P3N_FLYER_MAKE) at the decision, crs (2 x 1) the unit course vector (N, E), g = n3.pass:
%     g.grid (1 x n) candidate ground speeds [m/s], g.W (1 x nw) corridor widths [m], g.k_gust, g.chi2_95, g.T_max [s], g.dt_check [s], g.tilt_max [rad],
%     g.sig_nom [m/s] the gust sigma of a flyer without a gust model (PX4).
%   1. Hold rule, every flyer: a candidate is FEASIBLE when the tilt that the flyer's OWN drag model needs to hold it against its OWN mean-wind estimate,
%      the airspeed raised by k_gust times its OWN gust sigma (E2: the law it identified in this flight), stays within the autopilot's tilt limit.
%   2. Distance, flyers of kind 'e3x' (E2 and its constant-law twin): the filter's own covariance is rolled forward without fixes in straight level flight at
%      each candidate (E5X_STEP with samples equal to their predictions, so only P moves; noise, law and drag scale as held now) until its 95 % position bound
%      reaches W/2: q.t(i, j) [s] for speed i and width j, q.D = speed x time [m]. NaN for the other kinds, whose noise adaptation has no such prediction.
%   3. Choice per width: the feasible candidate with the largest q.D (kinds without q.D: the fastest feasible one); none feasible: the slowest candidate.
%   q: v, feas, tilt (at the raised airspeed), va (airspeed), D, t, sel (1 x nw, index into v), v_sel (1 x nw), w (2 x 1), sig.
%   Reads the flyer only: no truth, no future wind. F is not changed.
crs = crs(:)/norm(crs);
nv = numel(g.grid);
nw = numel(g.W);
em = F.em;
dm = em.dm;
switch F.kind
    case {'e3x', 'akf3'}
        ix = em.ix;
        sh = numel(ix.nq) - numel(ix.th);           % nominal index = error index + sh for the states after the attitude
        w = F.x(ix.wbar + sh);
        K = diag(F.x(ix.kd + sh));
        dm.D1 = dm.D1*K;
        dm.D2 = dm.D2*K;
        sig = em.sig_h;
    case 'e3p'
        ix = em.ix;
        w = F.x(ix.nw);
        sig = g.sig_nom;
    otherwise
        error('p3n_speed_plan:kind', 'flyer kind "%s" has no speed plan', F.kind);
end
R = quat2rot_hamilton(F.x(ix.nq));
psi = atan2(R(2, 1), R(1, 1));
roll = strcmp(F.kind, 'e3x') && isfield(em, 'strapdown') && em.strapdown;
q = struct('v', g.grid(:).', 'feas', false(1, nv), 'tilt', NaN(1, nv), 'va', NaN(1, nv), 'D', NaN(nv, nw), 't', NaN(nv, nw), ...
    'sel', ones(1, nw), 'v_sel', NaN(1, nw), 'w', w, 'sig', sig);
for i = 1:nv
    va = [g.grid(i)*crs - w; 0];
    q.va(i) = norm(va);
    if q.va(i) > 0
        vg = va*(1 + g.k_gust*sig/q.va(i));
    else
        vg = [g.k_gust*sig*crs; 0];
    end
    Rg = a3_trim(dm.D1, dm.D2, em.m, em.g, vg, psi);
    q.tilt(i) = acos(min(max(Rg(3, 3), -1), 1));
    q.feas(i) = isfinite(q.tilt(i)) && q.tilt(i) <= g.tilt_max;
    if roll
        q.t(i, :) = own_time(F, em, dm, g.grid(i)*crs, w, psi, g);
        q.D(i, :) = g.grid(i)*q.t(i, :);
    end
end
[~, slow] = min(q.v);
for j = 1:nw
    s = q.v;
    if roll
        s = q.D(:, j).';
    end
    s(~q.feas | isnan(s)) = -Inf;
    [m, i] = max(s);
    if isinf(m)
        i = slow;
    end
    q.sel(j) = i;
    q.v_sel(j) = q.v(i);
end
end

function t = own_time(F, em, dm, vh, w, psi, g)
% the time until the filter's own 95 % bound reaches each W/2 in an outage flown straight and level at the ground velocity vh
ix = em.ix;
[R0, ~, fb] = a3_trim(dm.D1, dm.D2, em.m, em.g, [vh; 0] - [w; 0], psi);
x = F.x;
x(ix.nv) = [vh; 0];
x(ix.nq) = rot2q(R0);
r = x(ix.nrest);
r(9:11) = 0;                                        % the gust decays: the mean wind is what holds over the outage
x(ix.nrest) = r;
x(ix.nwz) = 0;
Sa = [r(22) r(23); r(24) r(25)];
acc = [fb(1:2) + Sa*fb(1:2); fb(3)] + r(1:3);      % the samples of this trim, equal to the filter's own predictions
gyro = r(4:6);
head = psi;
zb0 = -x(3) + r(15);
P = F.P;
n = round(g.T_max/em.dt);
nc = max(round(g.dt_check/em.dt), 1);
t = NaN(1, numel(g.W));
for k = 1:n
    zb = [];
    if mod(k, em.baro_every) == 0
        zb = zb0;
    end
    [~, P] = e5x_step(x, P, gyro, acc, head, zb, [], [], em);
    if mod(k, nc) == 0
        Ph = P(ix.p(1:2), ix.p(1:2));
        b = sqrt(g.chi2_95*max(eig((Ph + Ph.')/2)));
        t(isnan(t) & b >= g.W/2) = k*em.dt;
        if all(~isnan(t))
            return;
        end
    end
end
t(isnan(t)) = g.T_max;                              % the bound did not reach W/2 within T_max: the distance is a lower limit
end

function q = rot2q(R)
% rotation matrix (body -> NED) to a Hamilton quaternion [w x y z]; level flight, so the trace is positive
s = 2*sqrt(1 + trace(R));
q = [s/4; (R(3, 2) - R(2, 3))/s; (R(1, 3) - R(3, 1))/s; (R(2, 1) - R(1, 2))/s];
q = q/norm(q);
end
