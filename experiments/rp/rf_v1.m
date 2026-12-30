function ok = rf_v1(rec5, conv)
%RF_V1 Check V1 of RF_criteria.md: a simulated flight written in the log format (RF_V1.PY) and replayed gives the simulator's own position errors within 1 cm, to 60 s after the loss.
q = load(rec5);
d = rf_load(conv);
d.k0 = double(d.k0);
F = q.rec.F0;
F.x = F.x(:);
% F0 is the filter BEFORE the step with sample k0 of the record; the first replayed step is the one after the first GNSS epoch, so those steps come from the record itself
n0 = find(q.rec.M(1, :) == d.k0);
for n = 1:n0
    z = q.rec.M(:, n);
    F = p3n_flyer_step(F, struct('t', z(1)*d.dt, 'k', z(1), 'gyro', z(2:4), 'acc', z(5:7), 'head', z(8), 'zb', some(z(9)), 'zg', some(z(10:12)), 'zv', some(z(13:15)), 'zm', some(z(16:18))));
end
kl = round((q.r.env.t + q.r.t_loss)/d.dt) - d.k0;                       % the flight's own 1 Hz log
d.kx = kl(1);
[~, o] = rf_fly(F, d, d.cut, 40*floor(d.n/40), false);
[a, i] = ismember(kl, o.px(1, :));
f = find(a);
df = o.px(2:3, i(f)) - q.r.x_true(1:2, f) - q.r.env.ev(3:4, f);
w = max(sqrt(sum(df.^2, 1)));
ok = w < 0.01 && numel(f) > 40 && o.n_after == 0;
fprintf('V1 %s: %d log points, largest difference %.2e m, GNSS after the cut %d -> %d\n', q.r.flyer, numel(f), w, o.n_after, ok);
end

function z = some(v)
z = v;
if any(isnan(v))
    z = [];
end
end
