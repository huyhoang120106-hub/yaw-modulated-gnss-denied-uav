function T = dx2_rq(fh, f1, Wh)
%DX2_RQ Stage DX2 (analysis/staged/env/DX_criteria.md): split of the flyer's position error after the final entry
%   into the wind-error and the air-velocity-error parts, from the state log (env.dbg, e1over.dbg_log; truth used
%   for evaluation only). fh / f1: the honest / set 1 % flight files on one segment; Wh [m]: the error level.
%   env.dbg rows: t; x(idg), idg = [1:4, 8:9, 13:16, 22:25] (p, v, b_a, wind mean, gust, drag scale, e_a); P(idg, idg)
%   (196); truth p, v (4); truth wind (2); truth effective accelerometer bias (2); revision 1: per-step integrals since
%   t_loss of the air-velocity error (2) and the wind error (2). Revision 1 uses these (the 1 Hz samples alias the gust
%   response and did not close on the position error); T.clos = |Iw + Ia - (ep(t*) - ep(0))|/|ep(t*) - ep(0)| per flyer.
%   Revision 2: the last 4 rows are the position moved by the accelerometer / magnetometer update (2) and the GNSS
%   update (2), summed every step; U = their sum since the entry; T.clos = |Iw + Ia + U - (ep(t*) - ep(0))|/|...|.
H = rd(fh);
O = rd(f1);
k = find(H.en >= Wh, 1);
if isempty(k)
    k = numel(H.t);
end
ts = H.t(k);
u = H.ep(k, :)/max(norm(H.ep(k, :)), eps);   % the honest flyer's error direction at t*
T = struct('ts', ts, 'eh', H.ep(k, :)*u.', 'Iw_h', at(H, ts)*u.', 'Ia_h', at(H, ts, 1)*u.', ...
    'U_h', at(H, ts, 3)*u.', 'e1', at(O, ts, 2)*u.', 'Iw_1', at(O, ts)*u.', 'Ia_1', at(O, ts, 1)*u.', ...
    'U_1', at(O, ts, 3)*u.', 'Ug_h', at(H, ts, 4)*u.', 'Ug_1', at(O, ts, 4)*u.', ...
    'clos', [H.clos, O.clos], 'ewh0', H.ew(1, :), 'ew10', O.ew(1, :), 'dbh0', H.db(1, :), 'db10', O.db(1, :), 'kdh0', H.kd(1, :), 'kd10', O.kd(1, :));
end

function v = at(F, ts, which)
% value at t*: the wind integral (default), the air-velocity integral (1) or the position error (2)
j = find(F.t >= ts, 1);
if isempty(j)
    j = numel(F.t);
end
if nargin < 3
    v = F.Iw(j, :);
elseif which == 1
    v = F.Ia(j, :);
elseif which == 3
    v = F.U(j, :);
elseif which == 4
    v = F.Ug(j, :);
else
    v = F.ep(j, :);
end
end

function F = rd(f)
Z = load(f);
E = Z.r.mis.mr.S.env;
D = E.dbg;
t0 = Z.r.mis.mr.t_entry - Z.r.mis.t_loss;
m = D(1, :) >= t0 - 0.5;
D = D(:, m);
F.t = (D(1, :) - t0).';
x = D(2:15, :).';
nP = 14^2;
tr = D(15 + nP + (1:8), :).';
F.ep = x(:, 1:2) - tr(:, 1:2);
F.ew = (x(:, 7:8) + x(:, 9:10)) - tr(:, 5:6);
I = D(end - 7:end - 4, :).';
G = D(end - 3:end, :).';
F.U = (G(:, 1:2) + G(:, 3:4)) - (G(1, 1:2) + G(1, 3:4));   % position moved by all updates since the entry
F.Ug = G(:, 3:4) - G(1, 3:4);                              % of which the GNSS update
F.Ia = I(:, 1:2) - I(1, 1:2);
F.Iw = I(:, 3:4) - I(1, 3:4);
F.en = sqrt(sum(F.ep.^2, 2));
k = find(F.en >= 100, 1);
if isempty(k)
    k = numel(F.t);
end
dp = F.ep(k, :) - F.ep(1, :);
F.clos = norm(F.Iw(k, :) + F.Ia(k, :) + F.U(k, :) - dp)/max(norm(dp), eps);
F.db = x(:, 5:6) - tr(:, 7:8);
F.kd = x(:, 11:12);
end
