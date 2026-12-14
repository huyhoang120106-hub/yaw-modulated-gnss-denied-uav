% TEST_GUST_SERIES2 Turbulence series: variance sigma^2 (both models), Welch PSD of u against the
% analytic Dryden / von Karman spectra within 25 % in log-spaced bands, ramp and 1 - cos gust shape.
% L = 116 m: WFIP2 sonic, 20 m (analysis/staged/err/theory_spectral.md).
root = add_project_paths();
rs = rand_stream(5);
spec = struct('mean', [3; 1], 'model', 'dryden', 'sigma', 0.5, 'L', 116, 'V', 5, 'n_tau', 100);
fs = 20;
for mdl = {'dryden', 'vonkarman'}
    spec.model = mdl{1};
    acc = zeros(2, 1);
    Pw = 0;
    for r = 1:10
        W = gust_series2(spec, fs, 4000, rs);
        x = W.w{1} - mean(W.w{1}, 2);
        acc = acc + var(x, 0, 2)/10;
        e1 = spec.mean/norm(spec.mean);
        u = e1.'*x;
        nseg = 4096;
        h = 0.5 - 0.5*cos(2*pi*(0:nseg - 1)/nseg);
        k = 0;
        Pu = zeros(1, nseg/2 + 1);
        for s0 = 1:nseg/2:numel(u) - nseg + 1
            X = fft(u(s0:s0 + nseg - 1).*h);
            Pu = Pu + abs(X(1:nseg/2 + 1)).^2/(fs*sum(h.^2));
            k = k + 1;
        end
        Pw = Pw + 2*Pu/k/10;
    end
    assert(all(abs(acc/0.25 - 1) < 0.15), sprintf('%s variance %s', mdl{1}, mat2str(acc.', 3)));
    f = (0:nseg/2)*fs/nseg;
    tau = spec.L/spec.V;
    if strcmp(mdl{1}, 'dryden')
        S = 0.25*4*tau./(1 + (2*pi*f*tau).^2);
    else
        S = 0.25*4*tau./(1 + (1.339*2*pi*f*tau).^2).^(5/6);
    end
    ed = logspace(log10(0.01), log10(0.5), 8);   % lowest edge above 2 FFT bins (df = fs/nseg)
    for b = 1:numel(ed) - 1
        ib = f >= ed(b) & f < ed(b + 1);
        rr = mean(Pw(ib))/mean(S(ib));
        assert(abs(rr - 1) < 0.25, sprintf('%s band %d ratio %.2f', mdl{1}, b, rr));
    end
end
spec = struct('mean', [2; 0], 'model', 'none', 'sigma', 0, 'L', 116, 'V', 5, 'n_tau', 100, 'ramp', [0 10 20], 'ramp_dw', [1; 1], ...
    'dgust', [2 50 40], 'dgust_dir', [0; 1]);
W = gust_series2(spec, 10, 80, rs);
w = W.w{1};
assert(norm(w(:, 1) - [2; 0]) < 1e-12 && norm(w(:, 31*10 + 1) - [3; 1]) < 1e-12);
i = round((40 + 25/5)*10) + 1;          % mid-gust: x = 25 m of 50 m
assert(abs(w(2, i) - (1 + 2)) < 1e-9);
disp('test_gust_series2: pass');
