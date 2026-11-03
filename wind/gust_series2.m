function W = gust_series2(spec, fs, T, rs)
%GUST_SERIES2 Horizontal wind time series (N-E, toward) for the ERR stages E1+ (fed to the 2D
%   simulator as a measured series, opt.wind_data), sampled at fs [Hz] over T [s].
%   spec fields:
%     mean      2x1 steady mean wind [m/s]
%     model     'none' | 'dryden' | 'vonkarman' (turbulence, MIL-F-8785C / MIL-HDBK-1797
%               longitudinal u and lateral v spectra, synthesised exactly in the frequency
%               domain: random-phase FFT, so the von Karman -5/3 tail is not approximated)
%     n_tau     NUMERIC: minimum generated length in units of tau = L/V (low-frequency content)
%     sigma, L  turbulence intensity [m/s] and length scale [m]; V convection speed [m/s]
%               (Taylor: the vehicle's mean airspeed)
%     ramp      [dw t0 T]: the mean changes linearly by dw (2x1 in ramp_dw) from t0 over T s
%     ramp_dw   2x1
%     dgust     [A d t0]: a full discrete 1 - cos gust (rise and fall) of peak A [m/s] and total
%               length d [m] (MIL-F-8785C shape with d = 2 d_m), along dgust_dir (2x1 unit),
%               starting at t0, crossed at V
%     dgust_dir 2x1
%   rs: RAND_STREAM for the turbulence noise. Each turbulence axis is normalised to expected
%   variance sigma^2 exactly over the discrete spectrum. W: struct w (2 x N), fs, valid.
dt = 1/fs;
N = round(T*fs) + 2;
t = (0:N - 1)*dt;
w = repmat(spec.mean(:), 1, N);
g = zeros(2, N);
if ~strcmp(spec.model, 'none') && spec.sigma > 0
    tau = spec.L/spec.V;
    M = 2^nextpow2(max(2*N, ceil(spec.n_tau*tau*fs)));   % padded length: the circular wrap is cut off
    df = fs/M;
    f = (0:M/2)*df;
    for a = 1:2
        S = spectrum(spec.model, a, tau, f);
        wt = [0.5, ones(1, M/2 - 1), 0.5];                % trapezoid: DC and Nyquist half bins
        S = S*spec.sigma^2/(df*sum(wt.*S));               % expected variance sigma^2 exactly
        Z = stream_randn(rs, 2, M/2 + 1);
        X = zeros(1, M);
        X(1) = M*sqrt(S(1)*df/2)*Z(1, 1);
        k = 2:M/2;
        X(k) = M*sqrt(S(k)*df)/2.*(Z(1, k) + 1i*Z(2, k));
        X(M/2 + 1) = M*sqrt(S(M/2 + 1)*df/2)*Z(1, M/2 + 1);
        X(M:-1:M/2 + 2) = conj(X(k));
        x = real(ifft(X));
        g(a, :) = x(1:N);
    end
    m = spec.mean(:);
    if norm(m) > 0
        e1 = m/norm(m);
    else
        e1 = [1; 0];
    end
    Rw = [e1, [-e1(2); e1(1)]];
    g = Rw*g;
end
w = w + g;
if isfield(spec, 'ramp') && ~isempty(spec.ramp)
    s = min(max((t - spec.ramp(2))/spec.ramp(3), 0), 1);
    w = w + spec.ramp_dw(:)*s;
end
if isfield(spec, 'dgust') && ~isempty(spec.dgust)
    x = (t - spec.dgust(3))*spec.V;
    on = x >= 0 & x <= spec.dgust(2);
    w(:, on) = w(:, on) + spec.dgust_dir(:)*(spec.dgust(1)/2*(1 - cos(2*pi*x(on)/spec.dgust(2))));
end
W = struct('w', {{w}}, 'fs', fs, 'valid', {{true(1, N)}}, 'files', {{'synthetic'}});
end

function S = spectrum(model, axis, tau, f)
% one-sided PSD [(m/s)^2/Hz] per unit variance, tau = L / V (MIL-F-8785C / MIL-HDBK-1797 forms)
x = 2*pi*f*tau;
switch model
    case 'dryden'
        if axis == 1
            S = 4*tau./(1 + x.^2);
        else
            S = 2*tau*(1 + 3*x.^2)./(1 + x.^2).^2;
        end
    case 'vonkarman'
        y = 1.339*x;                                      % SOURCE: MIL-HDBK-1797, a = 1.339
        if axis == 1
            S = 4*tau./(1 + y.^2).^(5/6);
        else
            S = 2*tau*(1 + 8/3*y.^2)./(1 + y.^2).^(11/6);
        end
    otherwise
        error('gust_series2:model', 'unknown model %s', model);
end
end
