function lg = p3n_flyer_log(F)
%P3N_FLYER_LOG The flyer's own estimate and covariance for the log (S5_design.md Section 1; ticket T-M).
%   lg = P3N_FLYER_LOG(F): p (3), Pp (3 x 3 position covariance), v (3), wind (3, mean + gust), kd (3, drag scale),
%   R (3 x 3, attitude), law, law_v, cal, dn, akf (law, cal, dn from the E2 post block when the flyer has one; akf the adapted noise of an akf3 flyer, else empty; akf_set its settings as built, S6 check A),
%   v3_Tw (E2 v3's T_w of the last law update, NaN without the v3 branch; the DG2 flights table),
%   Racc (accelerometer variance used), gust (struct sig, tau: the filter's gust model, horizontal and vertical).
%   For the S5 log (S5_criteria.md Section 5 item 3): emv (P3N_FLYER_EMV of the filter now), em0 (the same at the flyer's build), n_law
%   ([identified applied]: the E2 law updates counted by E3G_POST, [0 0] without a post block), dm (the drag model held now: d0, D1, D2, m
%   of an e3x / akf3 flyer; bcoef, mcoef, rho of an e3p flyer).
nav = p3n_flyer_nav(F);
switch F.kind
    case {'e3x', 'akf3', 'e3o'}
        em = F.em;
        ix = em.ix;
        sh = numel(ix.nq) - numel(ix.th);
        lg.p = nav.p;
        lg.Pp = F.P(ix.p, ix.p);
        lg.v = nav.v;
        lg.wind = nav.wind;
        lg.kd = F.x(ix.kd + sh);
        lg.R = nav.R;
        lg.law = [];
        lg.law_v = [];
        lg.cal = [];
        lg.dn = [];
        lg.v3_Tw = NaN;                     % E2 v3's Gauss-Markov window of the known noise (E3G_POST E.v3_Tw), NaN without the v3 branch
        if ~isempty(F.post)
            lg.law = F.post.e2_law;         % E2's horizontal law (sig, T, q, sn); the vertical law waits for Q1
            lg.cal = F.post.cal;
            lg.dn = F.post.dn;
            if isfield(F.post, 'v3_Tw')
                lg.v3_Tw = F.post.v3_Tw;
            end
        end
        lg.Racc = em.R_acc(:);
        lg.gust = struct('sig', [em.sig_h; em.sig_v], 'tau', [em.tau_h; em.tau_v]);
        lg.akf = [];
        lg.akf_set = [];
        lg.emv = p3n_flyer_emv(em, F.P);
        lg.em0 = F.em0;
        lg.n_law = [0 0];
        if ~isempty(F.post)
            lg.n_law = [F.post.n_id, F.post.n_app];
        end
        lg.dm = struct('d0', em.dm.d0, 'D1', em.dm.D1, 'D2', em.dm.D2, 'm', em.m);
        if strcmp(F.kind, 'akf3')
            lg.akf = akf3_snap(F.A);        % the adapted R of the three groups (T-A)
            lg.akf_set = F.akf_set;         % the settings as built and the window of the built state (S6 ticket W1, check A)
        end
    case 'e3p'
        % T-e0p1: no drag scale, no gust model, no E2 post block, no adapted noise
        ix = F.em.ix;
        lg.p = nav.p;
        lg.Pp = F.P(ix.p, ix.p);
        lg.v = nav.v;
        lg.wind = nav.wind;
        lg.kd = ones(3, 1);
        lg.R = nav.R;
        lg.law = [];
        lg.law_v = [];
        lg.cal = [];
        if isfield(F.s, 'cal')
            % which drag coefficients the flyer uses: the in-flight calibration ('cal') or the nominal law ('nominal': never fitted, or cal.ok = 0)
            lg.cal = struct('ok', false);
            if ~isempty(F.s.cal.res)
                lg.cal = F.s.cal.res;
            end
            lg.cal.used = 'nominal';
            if F.s.cal_used
                lg.cal.used = 'cal';
            end
        end
        lg.dn = [];
        lg.v3_Tw = NaN;
        lg.Racc = [];
        lg.gust = struct('sig', NaN(2, 1), 'tau', NaN(2, 1));
        lg.akf = [];
        lg.akf_set = [];
        lg.emv = p3n_flyer_emv([], []);
        lg.em0 = F.em0;
        lg.n_law = [0 0];
        lg.dm = struct('bcoef', F.s.bcoef, 'mcoef', F.s.mcoef, 'rho', F.em.rho);
    otherwise
        error('p3n_flyer_log:kind', 'flyer kind "%s" is not built yet (TODO T-A, T-e0p1)', F.kind);
end
end
