function out = c0_test_helper(what, varargin)
%C0_TEST_HELPER Helpers of TEST_E3O_ORACLE (stage C0): script tests have no local functions, so they are here.
%   F = C0_TEST_HELPER('flyer', name, pw, p3, c, n3, sens0): a flyer as P3N_SETUP builds it (estimator-side inputs only, TEST ONLY draws)
%   orc = C0_TEST_HELPER('orc', pl): a synthetic truth read with known values (TEST ONLY)
%   e = C0_TEST_HELPER('err', F, orc): [position m; velocity m/s; attitude rad] error of the filter F against orc
switch what
    case 'flyer'
        [name, pw, p3, c, n3, sens0] = varargin{:};
        fc = p3n_flyers(name, pw, p3);
        fc.n3e = n3.e3x;
        fc.n3p = n3.e3p;
        fc.u_drag = [0.3; -0.5; 0.8];
        fc.u_gust = [0.2; -0.1];
        fc.wbar_nom = [6; 3; 0];
        fc.sigma_nom = 1.5;
        fc.t_straight = 100;
        out = p3n_flyer_make(name, pw, p3, c, fc, sens0);
    case 'orc'
        pl = varargin{1};
        q = [cos(0.2); sin(0.2)*[0.3; -0.5; 0.8]/norm([0.3; -0.5; 0.8])];
        out = struct('k', 0, 't', 0, 'entered', true, 'p', [120.5; -33.25; -30.1], 'v', [4.75; 0.31; -0.12], 'q', q, ...
            'ba', [0.11; -0.07; 0.2], 'bg', [1e-3; -2e-3; 5e-4], 'w', [2.1; -0.9; 0.15], 'wlp', [1.9; -1.1; 0.05], ...
            'dm', struct('d0', pl.d0(:), 'D1', pl.D1, 'D2', pl.D2, 'm', pl.m));
    case 'err'
        [F, orc] = varargin{:};
        ix = F.em.ix;
        x = F.x;
        q = x(ix.nq);
        out = [norm(x(ix.np) - orc.p(:)); norm(x(ix.nv) - orc.v(:)); 2*acos(min(abs(q.'*orc.q(:))/norm(orc.q), 1))];
    otherwise
        error('c0_test_helper:what', 'unknown request %s', what);
end
end
