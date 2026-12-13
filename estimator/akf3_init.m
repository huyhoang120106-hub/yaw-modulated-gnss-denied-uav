function A = akf3_init(s, Ram, Rb, Rg, nx)
%AKF3_INIT Stage S5, ticket T-A: state of the noise-adaptive block of AKF3_STEP (IAE-R and VB-AKF on e3x; the 3D port of AKF_INIT).
%   A = AKF3_INIT(s, Ram, Rb, Rg, nx): s as AKF3_SETTINGS (mode, N_am, N_b, N_g, rho_am, rho_b, rho_g, n_iter, alpha0); Ram
%   (3 x 3: accelerometer x, y and heading), Rb (1 x 1, barometer) and Rg (3 x 3, GNSS position) the default measurement noises
%   (E3X_MODEL's), nx the number of error states (39). Three groups, each its own block: A.am (3 rows), A.b (1 row, its own
%   group), A.g (3 rows).
%     'iaer'  per group a moving window of N epochs of squared residuals, A.x.R the adapted diagonal (the default until the
%             window is full)
%     'vb'    per group an inverse-gamma (alpha, beta) per row, prior shape alpha0 and scale alpha0 x the default variance (so
%             the first estimate beta / alpha is the default)
%   Every block counts its own epochs in .n. IAE-Q is not part of the S5 flyers.
A = struct('mode', s.mode, 'n_iter', 0, 'nx', nx, 'am', [], 'b', [], 'g', []);
switch s.mode
    case 'iaer'
        A.am = win_new(s.N_am, diag(Ram));
        A.b = win_new(s.N_b, diag(Rb));
        A.g = win_new(s.N_g, diag(Rg));
    case 'vb'
        A.n_iter = s.n_iter;
        A.am = vb_new(s.rho_am, s.alpha0, diag(Ram));
        A.b = vb_new(s.rho_b, s.alpha0, diag(Rb));
        A.g = vb_new(s.rho_g, s.alpha0, diag(Rg));
    otherwise
        error('akf3_init:mode', 'unknown mode %s', s.mode);
end
end

function B = win_new(N, R)
d = numel(R);
B = struct('N', N, 'n', 0, 'i', 0, 's', zeros(d, 1), 'buf', zeros(d, N), 'R', R(:));
end

function B = vb_new(rho, alpha0, R)
d = numel(R);
B = struct('rho', rho, 'n', 0, 'al', alpha0*ones(d, 1), 'be', alpha0*R(:));
end
