function S = tws_mod_sweep(p, t, cs, wind_model, mag)
%TWS_MOD_SWEEP Tilt bound of a modulated manoeuvre over the depths and frequencies of the cost table.
%   S = TWS_MOD_SWEEP(p, t, cs, wind_model, mag), t = TWS_PARAMS(p): for every
%   a in t.cost_a and f in t.cost_f, the Gramian of cs (TWS_GRAMIAN with
%   t.mod_a = a, t.mod_f = f) and its tilt bound (TWS_TILT_BOUND).
%   S.a, S.f, S.sigma(i, j, :) = tilt bound about magnetic north, east (rad), S.case, S.wind, S.mag.
S.case = cs.name;
S.wind = wind_model;
S.mag = mag;
S.a = t.cost_a(:);
S.f = t.cost_f(:).';
S.sigma = zeros(numel(S.a), numel(S.f), 2);
for i = 1:numel(S.a)
    for j = 1:numel(S.f)
        tt = t;
        tt.mod_a = S.a(i);
        tt.mod_f = S.f(j);
        G = tws_gramian(p, tt, cs, wind_model, mag);
        S.sigma(i, j, :) = tws_tilt_bound(G, p, tt, mag);
        fprintf('   sweep %s %s mag %-5s a %.1f f %.1f Hz: tilt bound mN %.3g mE %.3g mrad\n', ...
            cs.name, wind_model, mag, S.a(i), S.f(j), 1e3*S.sigma(i, j, :));
    end
end
end
