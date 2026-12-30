function orc = p3n_orc(S, C)
%P3N_ORC The oracle's truth read of one S5 3D flight (stage C0, ticket C0-1; C0_criteria.md Section 2). ORACLE, harness side: built from the truth
%   state S.x of the flight loop and handed to P3N_FLYER_STEP as its separate argument, only for flyers of kind 'e3o' (C.oracle); never inside
%   fc. orc = P3N_ORC(S, C), after the step S.k (sensors made): [] while the final pass has not been entered (S.k <= S.k_entry, the mission sets
%   S.k_entry at its entry); then a struct with k, t, entered, p (3), v (3), q (4, Hamilton [w x y z]), ba (3), bg (3), w (3, the truth wind of the
%   step), wlp (3, mean of the truth wind of the last C.nlp steps = the last T_lp s), dm (truth drag law d0, D1, D2, m).
%   ba, bg are the biases the filter's measurement model needs for a zero innovation at the exact state: the truth's constant, temperature and
%   Gauss-Markov terms plus the scale / cross-axis terms the filter's consider states (held at 0) do not carry: Sa f and Sg om, at the specific
%   force S.f and the body rate S.x(11:13) of the step and the temperature of the step (the sensor model P3N_SENSORS).
orc = [];
if S.k <= S.k_entry
    return;
end
p = C.p;
dt = C.dt;
ie = C.D.ie;
t1 = S.k*dt;
dT = p.imu.temp.dT*min(max((t1 - C.D.t_loss)/p.outage.duration, 0), 1);
f = S.f(:);
om = S.x(11:13);
ba = ie.ba0 + ie.ca*dT + ie.Sa*f;
bg = ie.bg0 + ie.cg*dT + S.Ss.bgm + ie.Sg*om;
orc = struct('k', S.k, 't', t1, 'entered', true, 'p', S.x(1:3), 'v', S.x(4:6), 'q', S.x(7:10), 'ba', ba, 'bg', bg, ...
    'w', S.wtot(:), 'wlp', mean(S.whist(:, 1:S.nwh), 2), ...
    'dm', struct('d0', C.pl.d0(:), 'D1', C.pl.D1, 'D2', C.pl.D2, 'm', C.pl.m));
end
