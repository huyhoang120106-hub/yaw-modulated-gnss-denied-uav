function A = akf_init(s, Ram, Rg, nx)
%AKF_INIT State of the noise-adaptive block of AKF_EKF_STEP (stage G3e).
%   s: struct(mode, N_am, N_g, N_q, rho_am, rho_g, n_iter, alpha0) from the bank member (ENV_MEMBER);
%   Ram (3x3) and Rg (2x2) the default measurement noises (E0's), nx the number of states.
%     'iaer'  moving windows of N_am / N_g epochs of squared residuals per group (R before the window
%             is full: the default)
%     'iaeq'  moving window of N_q steps of squared state corrections (Q before it is full: the default)
%     'vb'    inverse-gamma (alpha, beta) per measurement row, prior shape alpha0 and scale
%             alpha0 x the default variance (so that the first estimate beta / alpha is the default)
A = struct('mode', s.mode, 'n_iter', 0, 'am', [], 'g', [], 'q', []);
switch s.mode
    case 'iaer'
        A.am = win_new(s.N_am, 3);
        A.am.R = diag(Ram);
        A.g = win_new(s.N_g, 2);
        A.g.R = diag(Rg);
    case 'iaeq'
        A.q = win_new(s.N_q, nx);
    case 'vb'
        A.n_iter = s.n_iter;
        A.am = struct('rho', s.rho_am, 'al', s.alpha0*ones(3, 1), 'be', s.alpha0*diag(Ram));
        A.g = struct('rho', s.rho_g, 'al', s.alpha0*ones(2, 1), 'be', s.alpha0*diag(Rg));
    otherwise
        error('akf_init:mode', 'unknown mode %s', s.mode);
end
end

function B = win_new(N, d)
B = struct('N', N, 'n', 0, 'i', 0, 's', zeros(d, 1), 'buf', zeros(d, N));
end
