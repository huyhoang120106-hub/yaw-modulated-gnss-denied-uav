function [var_white, sig_r] = wp1b_uplink_range(w, r, coh)
%WP1B_UPLINK_RANGE Extra uplink noise from the station-vehicle distance r (ASSUMPTION model).
%   [var_white, sig_r] = WP1B_UPLINK_RANGE(w, r), w = WP1B_PARAMS(p), r [m].
%   The gust content the uplink resolves (below b.uplink_fc) has the Davenport
%   coherence g(r, f) = exp(-a r f/U) between station and vehicle, so the
%   station-vehicle difference has the variance
%       sig_r^2 = 2 int_0^fc G(f) (1 - g(r, f)) df,
%   G(f) = 4 sigma^2 tau/(1 + (2 pi f tau)^2) the one-sided OU gust PSD (horizontal
%   sigma, tau of BND_PARAMS). The difference is slow (correlation time
%   w.range_tau), so it enters the 1 Hz uplink as white-equivalent noise with the
%   same zero-frequency PSD: var_white = sig_r^2 * 2 tau_r/dt_uplink [m^2/s^2].
%   r = 0 gives 0 (the WP1 W2 model).
%   coh (optional) selects the coherence: coh.model 'davenport' (default, w.coh_a)
%   or 'iec': IEC 61400-1 exponential coherence
%       g(r, f) = exp(-a sqrt((r f/U)^2 + (b r/Lc)^2)), coh.a, coh.b, coh.Lc,
%   whose offset term decorrelates even the slowest part (WP1b-sourced).
b = w.b;
if r <= 0
    var_white = 0;
    sig_r = 0;
    return;
end
s = b.gust_sigma(1);
tau = b.gust_tau(1);
f = linspace(0, b.uplink_fc, w.range_nf);
G = 4*s^2*tau./(1 + (2*pi*f*tau).^2);
if nargin < 3 || isempty(coh) || strcmp(coh.model, 'davenport')
    g = exp(-w.coh_a*r*f/w.coh_U);
else
    g = exp(-coh.a*sqrt((r*f/w.coh_U).^2 + (coh.b*r/coh.Lc)^2));
end
sig_r = sqrt(2*trapz(f, G.*(1 - g)));
var_white = sig_r^2*2*w.range_tau/w.uplink_dt;
end
