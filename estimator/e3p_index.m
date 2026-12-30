function ix = e3p_index()
%E3P_INDEX Index sets of e3p, the PX4 EKF2 v1.15.4-class filter (E0P_spec.md Section 3): 23 error states, 24 nominal states.
%   Error: th (attitude error, NED, left-multiplied: q_true = dq(th) q_hat), v, p, bg, ba, mi (earth field, gauss), mb (body field),
%   w (wind N, E). Nominal x: quaternion [w x y z] in nq, then the same blocks (nv, np, nbg, nba, nmi, nmb, nw).
ix.n = 23;
ix.nx = 24;
ix.th = 1:3;
ix.v = 4:6;
ix.p = 7:9;
ix.bg = 10:12;
ix.ba = 13:15;
ix.mi = 16:18;
ix.mb = 19:21;
ix.w = 22:23;
ix.nq = 1:4;
ix.nv = 5:7;
ix.np = 8:10;
ix.nbg = 11:13;
ix.nba = 14:16;
ix.nmi = 17:19;
ix.nmb = 20:22;
ix.nw = 23:24;
end
