function L = p3n_log(L, S, C, what)
%P3N_LOG The 1 Hz log of an S5 3D flight in the 2D env layout (S5_design.md Section 6; ticket T-L).
%   L = P3N_LOG([], [], C, 'init')   empty log;  L = P3N_LOG(L, S, C, what) with what
%     'loss'    at step k_loss: the first-loss point L.p0 (true N, E) and the flyer's own noise state at the first loss
%               (env.dn0, ram0, gust0 = [gust process noise per step; gust time constant], akf, akf_set)
%     'sample'  every n_log steps after k_loss: one column of L.env
%     'entry'   when the final entry is seen: the flyer's calibration / wind-law readings (env.e1cal, e2law, e2law_v) and, for the
%               S5 checks, env.em_entry, em0, n_law, dm_entry (P3N_FLYER_LOG emv, em0, n_law, dm)
%   Truth enters only here, as the error to the flyer's own estimate (logging only, CLAUDE.md rule 5).
%   L.env, the layout of WPN_SIMULATE's S.env with the flyer at bank index j = 1 (so OC_NEES, S3_SUMMARY and NM_SUMMARY
%   read it unchanged): t [s after the first loss], d [m from the first-loss point], pt (2 x n true N, E), e (2 x n:
%   row 1 = 2D's E0, NaN here; row 2 = |horizontal error|), ev (4 x n: rows 1:2 NaN, rows 3:4 est - truth N, E),
%   Pp (6 x n: rows 1:3 NaN, rows 4:6 P_NN, P_NE, P_EE), kd (4 x n: rows 3:4 the drag scale, x, y).
%   3D fields: ez (est - truth, down), Pz ([P_DD; P_ND; P_ED]), tilt (true), wind_hat (3), kd3 (3), ptz (true down).
if strcmp(what, 'init')
    L = struct('p0', [NaN; NaN], 'env', struct('t', zeros(1, 0), 'd', zeros(1, 0), 'pt', zeros(2, 0), 'e', zeros(2, 0), ...
        'ev', zeros(4, 0), 'Pp', zeros(6, 0), 'kd', zeros(4, 0), 'ez', zeros(1, 0), 'Pz', zeros(3, 0), 'tilt', zeros(1, 0), ...
        'wind_hat', zeros(3, 0), 'kd3', zeros(3, 0), 'ptz', zeros(1, 0), 'dn0', NaN(2, 1), 'ram0', NaN(2, 1), ...
        'gust0', NaN(2, 1), 'akf', [], 'akf_set', [], 'e1cal', [], 'e2law', [], 'e2law_v', [], 'em_entry', [], 'em0', [], 'n_law', [], 'dm_entry', [], 'v3_Tw', NaN));
    return;
end
lg = p3n_flyer_log(S.F);
env = L.env;
nn = NaN;
switch what
    case 'loss'
        L.p0 = S.x(1:2);
        env.dn0 = pad2(lg.dn);
        env.ram0 = pad2(lg.Racc);
        a = exp(-C.dt./lg.gust.tau(1));
        env.gust0 = [lg.gust.sig(1)*sqrt(1 - a^2); lg.gust.tau(1)];
        env.akf = lg.akf;
        env.akf_set = lg.akf_set;           % the settings the akf3 flyer was built with (S6 check A)
    case 'sample'
        x = S.x;
        ev = lg.p(1:2) - x(1:2);
        env.t(1, end + 1) = S.k*C.dt - C.D.t_loss;
        env.d(1, end + 1) = norm(x(1:2) - L.p0);
        env.pt(:, end + 1) = x(1:2);
        env.e(:, end + 1) = [nn; norm(ev)];
        env.ev(:, end + 1) = [nn; nn; ev];
        env.Pp(:, end + 1) = [nn; nn; nn; lg.Pp(1, 1); lg.Pp(1, 2); lg.Pp(2, 2)];
        env.kd(:, end + 1) = [nn; nn; lg.kd(1:2)];
        env.ez(1, end + 1) = lg.p(3) - x(3);
        env.Pz(:, end + 1) = [lg.Pp(3, 3); lg.Pp(1, 3); lg.Pp(2, 3)];
        Rt = quat2rot_hamilton(x(7:10));
        env.tilt(1, end + 1) = acos(min(Rt(3, 3), 1));
        env.wind_hat(:, end + 1) = lg.wind;
        env.kd3(:, end + 1) = lg.kd;
        env.ptz(1, end + 1) = x(3);
    case 'entry'
        env.e1cal = lg.cal;
        env.e2law = lg.law;
        env.e2law_v = lg.law_v;
        env.em_entry = lg.emv;              % the filter's law-driven settings at the entry (S5 checks C3, V)
        env.em0 = lg.em0;                   % the same at the flyer's build
        env.n_law = lg.n_law;               % E2 law updates [identified applied]
        env.v3_Tw = lg.v3_Tw;               % E2 v3's T_w at the entry, NaN without the v3 branch (DG2 flights table)
        env.dm_entry = lg.dm;               % the drag model held at the entry (check C2c)
    otherwise
        error('p3n_log:what', 'unknown log event "%s"', what);
end
L.env = env;
end

function v = pad2(a)
% the two horizontal entries of a flyer's noise state, NaN where the flyer has none
v = NaN(2, 1);
a = a(:);
v(1:min(2, numel(a))) = a(1:min(2, numel(a)));
end
