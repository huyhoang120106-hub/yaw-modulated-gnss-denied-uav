function D = wpn_dryden2(V, h, sigma_u, L)
%WPN_DRYDEN2 Horizontal Dryden gust (MIL-F-8785C): the u and v blocks of DRYDEN3_DISC.
%   D = WPN_DRYDEN2(V, h, sigma_u, L), V the convection speed (>= V_min applied by the
%   caller), h the step, sigma_u = sigma_v, L = L_u = L_v (low altitude). Gust state
%   x (3x1) in the spatial form of DRYDEN3_DISC (state 1 u, states 2-3 v):
%   x(k+1) = D.Phi x + D.L n, n standard normal (3x1); gust in the mean-wind frame
%   (along, across) = D.C x. D.C and D.P0 (stationary covariance of x) do not depend
%   on V; D.V the speed used.
wd = struct('sigma_u', sigma_u, 'sigma_v', sigma_u, 'sigma_w', sigma_u, 'L_u', L, 'L_v', L, 'L_w', L);
D3 = dryden3_disc(V, h, wd);
ix = 1:3;
D = struct('Phi', D3.Phi(ix, ix), 'L', D3.L(ix, ix), 'C', D3.C(1:2, ix), 'P0', D3.P0(ix, ix), 'V', V);
end
