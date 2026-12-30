function nav = p3n_flyer_nav(F)
%P3N_FLYER_NAV What the controller sees of a flyer (S5_design.md Section 1; ticket T-M).
%   nav = P3N_FLYER_NAV(F): p, v (3 x 1 NED), R (3 x 3, body to NED), om (3 x 1 body rate), wind (3 x 1 NED, mean +
%   gust), dm (the drag model of the feed-forward: d0, D1, D2 of the flyer's nominal law with its drag scale kd
%   applied, D1 diag(kd), D2 diag(kd)); the same struct P3_CONTROLLER takes as its state.
switch F.kind
    case {'e3x', 'akf3', 'e3o'}
        em = F.em;
        ix = em.ix;
        x = F.x;
        sh = numel(ix.nq) - numel(ix.th);       % the quaternion has one more entry than the attitude error
        K = diag(x(ix.kd + sh));
        nav.p = x(ix.np);
        nav.v = x(ix.nv);
        nav.R = quat2rot_hamilton(x(ix.nq));
        nav.om = F.om;
        nav.wind = [x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh);
        nav.dm = struct('d0', em.dm.d0, 'D1', em.dm.D1*K, 'D2', em.dm.D2*K);
    case 'e3p'
        % T-e0p1: the state of the last 100 Hz step (at most one 200 Hz sample old); wind N, E (zero vertical), the nominal drag law
        ix = F.em.ix;
        nav.p = F.x(ix.np);
        nav.v = F.x(ix.nv);
        nav.R = quat2rot_hamilton(F.x(ix.nq));
        nav.om = F.om;
        nav.wind = [F.x(ix.nw); 0];
        nav.dm = F.em.dm;
    otherwise
        error('p3n_flyer_nav:kind', 'flyer kind "%s" is not built yet (TODO T-A, T-e0p1)', F.kind);
end
end
