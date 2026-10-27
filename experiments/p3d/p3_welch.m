function [f, S] = p3_welch(y, fs, nseg)
%P3_WELCH One-sided PSD per Hz by Welch's method (Hann window, 50% overlap).
%   [f, S] = P3_WELCH(y, fs, nseg), y (n x runs): segments of nseg samples, the
%   periodograms 2 |FFT(w x)|^2/(fs sum(w.^2)) averaged over segments and runs;
%   f = (1:nseg/2 - 1) fs/nseg (DC and Nyquist left out).
nseg = 2*floor(nseg/2);
w = 0.5*(1 - cos(2*pi*(0:nseg - 1).'/nseg));
step = nseg/2;
starts = 1:step:size(y, 1) - nseg + 1;
k = (2:nseg/2).';
acc = zeros(numel(k), 1);
m = 0;
for s = starts
    X = fft(y(s:s + nseg - 1, :).*w);
    acc = acc + sum(abs(X(k, :)).^2, 2);
    m = m + size(y, 2);
end
S = 2*acc/m/(fs*sum(w.^2));
f = (k - 1)*fs/nseg;
end
