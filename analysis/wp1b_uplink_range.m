function [var_white, sig_r] = wp1b_uplink_range(w, r)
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
coh = exp(-w.coh_a*r*f/w.coh_U);
sig_r = sqrt(2*trapz(f, G.*(1 - coh)));
var_white = sig_r^2*2*w.range_tau/w.uplink_dt;
end
