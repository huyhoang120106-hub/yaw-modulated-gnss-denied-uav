function P = wpn_train_path(u, n, wbar)
%WPN_TRAIN_PATH Random smooth training path of WP-N from uniform draws u (column, >= 26).
%   P = WPN_TRAIN_PATH(u, n), n = WPN_PARAMS: hover n.path.hover s at the origin, then
%   p = e(tau) f(tau), tau = t - hover, with the minimum-jerk envelope e over n.path.ramp
%   and per axis f = vc tau + sum_k A_k (sin(om_k tau + ph_k) - sin(ph_k)). vc in a disc
%   of radius vc_max, A_k in [0, amp_max], periods in n.path.period, phases uniform.
%   The whole path is scaled down if the speed or acceleration limit is exceeded on a
%   grid of n.path.check_dt s over n.T_train, or if the mean airspeed |v_ref - wbar|
%   exceeds n.path.air_max (the velocity scaled about zero; criterion amendment 1).
%   P.psi0 heading, uniform in [0, 2 pi).
pp = n.path;
ns = pp.n_sin;
r = pp.vc_max*sqrt(u(1));
P.vc = r*[cos(2*pi*u(2)); sin(2*pi*u(2))];
P.A = pp.amp_max*reshape(u(3:2 + 2*ns), 2, ns);
P.om = 2*pi./(pp.period(1) + diff(pp.period)*reshape(u(3 + 2*ns:2 + 4*ns), 2, ns));
P.ph = 2*pi*reshape(u(3 + 4*ns:2 + 6*ns), 2, ns);
P.psi0 = 2*pi*u(3 + 6*ns);
P.hover = pp.hover;
P.ramp = pp.ramp;
P.scale = 1;
tg = 0:pp.check_dt:n.T_train;
V = zeros(2, numel(tg));
am = 0;
for i = 1:numel(tg)
    ref = wpn_path_ref(tg(i), P);
    V(:, i) = ref(3:4);
    am = max(am, norm(ref(5:6)));
end
vm = max(sqrt(sum(V.^2, 1)));
sc = min([1, pp.v_max/max(vm, eps), pp.a_max/max(am, eps)]);
% largest scale c <= sc with max |c v - wbar| <= air_max (bisection; c = 0 gives |wbar|)
lo = 0;
hi = sc;
if max(sqrt(sum((hi*V - wbar).^2, 1))) > pp.air_max
    for it = 1:40
        c = (lo + hi)/2;
        if max(sqrt(sum((c*V - wbar).^2, 1))) > pp.air_max
            hi = c;
        else
            lo = c;
        end
    end
    sc = lo;
end
P.scale = sc;
end
