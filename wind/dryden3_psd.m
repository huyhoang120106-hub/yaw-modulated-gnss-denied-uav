function S = dryden3_psd(f, V, sigma, L, axis)
%DRYDEN3_PSD One-sided Dryden PSD per Hz (MIL-F-8785C) of one gust axis.
%   S = DRYDEN3_PSD(f, V, sigma, L, axis), f [Hz], axis 'u' or 'v'/'w':
%     u:    Phi(w) = sigma^2 (2 L/(pi V)) / (1 + (L w/V)^2)
%     v, w: Phi(w) = sigma^2 (L/(pi V)) (1 + 3 (L w/V)^2)/(1 + (L w/V)^2)^2
%   per rad/s with w = 2 pi f, one-sided (integral over w >= 0 = sigma^2); S = 2 pi Phi.
w = 2*pi*f;
x = (L*w/V).^2;
if strcmp(axis, 'u')
    Phi = sigma^2*(2*L/(pi*V))./(1 + x);
else
    Phi = sigma^2*(L/(pi*V))*(1 + 3*x)./(1 + x).^2;
end
S = 2*pi*Phi;
end
