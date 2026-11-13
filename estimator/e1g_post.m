function E = e1g_post(E, x, acc, zv, k, k_loss, ge, dt, gust_tau)
%E1G_POST Estimator E1g, block 2 (E1_gates.md): gust intensity measured online in the GNSS phase from
%   the GNSS velocity zv (NED, NaN between fixes) and the filter's own air velocity, bias estimate and
%   heading (x after the step; requirement 3), with the G1 statistic (E1G_GUST); every E.g.T_upd s
%   from E.g.t0 + E.g.T_min on, the gust-state process noise is set to the measured intensity.
%   Blocks: the fix at step m ge owns the steps m ge - ge/2 .. m ge + ge/2 - 1 (as G1_STAT, at the
%   filter rate); the bias estimate enters as its window mean (the mean of f, hence m_x, is unchanged).
%   Nothing is accumulated or updated from k_loss on (the gust model then stays as set).
t = k*dt;
g = E.g;
if k >= k_loss || t < g.t0
    return;
end
R = rot2d(x(7));
E.sv = E.sv + R.'*(x(3:4) - x(13:14) - x(15:16));
E.sb = E.sb + x(8:9);
E.ns = E.ns + 1;
E.as = E.as + acc;
E.nb = E.nb + 1;
if all(isfinite(zv))
    E.kf = k;
    E.uf = R.'*zv;
end
if mod(k - ge/2 + 1, ge) == 0
    if E.nb == ge && isfinite(E.kf)
        E.T(end + 1) = E.kf*dt;
        E.U(:, end + 1) = E.uf;
        E.A(:, end + 1) = E.as/E.nb;
    end
    E.as = [0; 0];
    E.nb = 0;
    E.kf = NaN;
end
if t >= g.t0 + g.T_min && t >= E.tu + g.T_upd
    E.tu = t;
    [s, ab] = e1g_gust(E.T, E.U, E.A - E.sb/E.ns, E.sv/E.ns, g);
    E.abst = ab;
    if ~ab && isfinite(s)
        E.s = s;
        [~, s_g] = gauss_markov_coeffs(dt, gust_tau, max(s, g.sig_floor));
        E.oc.Qd(15:16, 15:16) = s_g^2*eye(2);
    end
end
end
