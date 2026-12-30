function T = err_fisher_design(opt)
%ERR_FISHER_DESIGN Fisher-information cost of an alternating yaw sweep for the body-frame
%   accelerometer bias (analysis/staged/err/theory_fisher.md).
%   Earth-frame horizontal specific force under rotor-drag aiding (2D, small tilt):
%     z(t) = R(psi(t)) b + c + e(t),
%   b the body-frame bias (2x1). c is a constant nuisance (steady wind times the drag slope, plus
%   the mean of everything else) and is removed with the DC term. e is stationary noise with one-sided PSD
%     S_e(f) = ((k_par^2 Phi_u(f) + k_perp^2 Phi_v(f)) / 2) + S_n,
%   where k_par = 2 D2 V / m and k_perp = D2 V / m are the quadratic-drag slopes at airspeed V
%   (config/sk8_px4_params.m drag map), Phi from TURB_PSD (sigma_u^2 times it), and S_n the
%   accelerometer white-noise PSD. For a periodic triangular sweep psi(t) of amplitude a and rate
%   w (period P = 4 a / w), with G_k the k-th Fourier coefficient matrix of R(psi(t)) over a
%   period, the Whittle information rate is
%     i = J / T = 4 sum_{k >= 1} Re(G_k' G_k) / S_e(k / P),
%   and the cost is lambda_min(i) [1/((m/s^2)^2 s)]: a bias std of 1/sqrt(i T) after T seconds.
%   T = ERR_FISHER_DESIGN(opt): opt.amp_deg, opt.rate_deg (grids), opt.sigma (list), opt.V.
%   Returns and prints, per sigma_u and model, the best (a, w) under the grid and the cost of the
%   sweeps sA (+/-180 deg, 30 deg/s), sB (+/-90 deg, 45 deg/s) and of a continuous rotation at
%   the maximum rate, relative to the best.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
if nargin < 1
    opt = struct();
end
def = struct('amp_deg', 15:15:180, 'rate_deg', 10:5:45, 'sigma', [0 0.1 0.2 0.35 0.5 0.7], 'V', 5, ...
    'Ns', 2048, 'K', 200);   % NUMERIC grids / quadrature; V = R0 / E1 mission airspeed (5 m/s)
fn = fieldnames(def);
for i = 1:numel(fn)
    if ~isfield(opt, fn{i})
        opt.(fn{i}) = def.(fn{i});
    end
end
D2 = mean(diag(p.drag.D2(1:2, 1:2)));          % SOURCE: CB Sec. IV-B quadratic fit (x, y mean)
m = p.uav.m;                                     % SOURCE: CB Table II
L = mil_low_altitude(p.wind.altitude, p.wind.mil);
tau = L/opt.V;
k_par = 2*D2*opt.V/m;
k_perp = D2*opt.V/m;
S_n = p.imu.acc.noise_density^2;                 % one-sided white PSD, ICM Table 2
models = {'dryden', 'vonkarman'};
d2r = pi/180;
T = struct('model', {}, 'sigma', {}, 'best', {}, 'i_best', {}, 'i_sA', {}, 'i_sB', {}, 'i_rot', {}, 'grid', {});
for im = 1:2
    for s = opt.sigma
        I = zeros(numel(opt.amp_deg), numel(opt.rate_deg));
        for ia = 1:numel(opt.amp_deg)
            for iw = 1:numel(opt.rate_deg)
                I(ia, iw) = info_rate(opt.amp_deg(ia)*d2r, opt.rate_deg(iw)*d2r, s, models{im}, tau, k_par, ...
                    k_perp, S_n, opt.Ns, opt.K);
            end
        end
        [ib, j] = max(I(:));
        [ia, iw] = ind2sub(size(I), j);
        iA = info_rate(pi, 30*d2r, s, models{im}, tau, k_par, k_perp, S_n, opt.Ns, opt.K);
        iB = info_rate(pi/2, 45*d2r, s, models{im}, tau, k_par, k_perp, S_n, opt.Ns, opt.K);
        iR = info_rate(Inf, max(opt.rate_deg)*d2r, s, models{im}, tau, k_par, k_perp, S_n, opt.Ns, opt.K);
        T(end + 1) = struct('model', models{im}, 'sigma', s, 'best', [opt.amp_deg(ia), opt.rate_deg(iw)], ...
            'i_best', ib, 'i_sA', iA, 'i_sB', iB, 'i_rot', iR, 'grid', I); %#ok<AGROW>
        fprintf(['%-9s sigma_u %.2f: best +/-%3.0f deg at %2.0f deg/s, i %.3g | sA %.2f, sB %.2f of best | ', ...
            'sB/sA %.2f | continuous rotation %.2f of best\n'], models{im}, s, opt.amp_deg(ia), opt.rate_deg(iw), ib, ...
            iA/ib, iB/ib, iB/iA, iR/ib);
    end
end
end

function i = info_rate(a, w, s, model, tau, k_par, k_perp, S_n, Ns, K)
% lambda_min of the Whittle information rate of a triangular +/-a sweep at rate w (a = Inf:
% continuous rotation at w, period 2 pi / w)
if isinf(a)
    P = 2*pi/w;
    t = (0:Ns - 1)/Ns*P;
    psi = w*t;
else
    P = 4*a/w;
    t = (0:Ns - 1)/Ns*P;
    psi = -a + w*t;
    back = t > P/2;
    psi(back) = a - w*(t(back) - P/2);
end
C = fft(cos(psi))/Ns;
S = fft(sin(psi))/Ns;
J = zeros(2);
for k = 1:K
    G = [C(k + 1), -S(k + 1); S(k + 1), C(k + 1)];
    f = k/P;
    Se = s^2*(k_par^2*turb_psd(model, 1, tau, f) + k_perp^2*turb_psd(model, 2, tau, f))/2 + S_n;
    J = J + 4*real(G'*G)/Se;
end
i = min(eig((J + J.')/2));
end
