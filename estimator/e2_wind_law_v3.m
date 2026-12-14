function [law, info] = e2_wind_law_v3(t, W, g, rw)
%E2_WIND_LAW_V3 E2 v3 (L28 fix): E2_WIND_LAW with a KNOWN, sample-dependent noise variance. E2_WIND_LAW's white s_n^2 absorbs whatever
%   scatter the observed wind has; the vertical wind that leaks into the sample through the tilt (E2_V3_NOISE) is known in form and grows
%   with the tilt, so it is subtracted instead: D(tau) = sig^2 (1 - exp(-tau/T)) + q^2 tau/2 + s_n^2 + Dk(tau), Dk(tau) = the mean over the
%   pairs of a lag of (rw_i + rw_j)/4 (white noise of per-sample variance rw summed over the two axes; the half structure function
%   of E2_WIND_LAW averages the two axes' squared differences and halves it). The fit is the same NNLS relative to D on the grid g.sf_T,
%   with the target 1 - Dk/D. With rw = 0 the result equals E2_WIND_LAW's exactly.
%   Optional g.v3_Tw > 0 [s] (default absent = white, the director's form): the known noise is Gauss-Markov of that time constant, Dk(tau)
%   is multiplied by (1 - exp(-tau/g.v3_Tw)). A white Dk over-subtracts at the short lags when the leaked vertical wind is correlated over
%   a second or more (test_e3g_v3 LAW shows it); no flyer sets it.
%   [law, info] = E2_WIND_LAW_V3(t, W, g, rw): t, W, g as E2_WIND_LAW, rw (1 x n) the known noise variance of each sample [m^2/s^2]
%   (summed over the two axes). law = struct(sig, T, q, sn) (sn: the remaining white scatter, without the known part), empty with
%   info.ok false when fewer than 3 lags qualify. info.Dk the known term per lag. No truth is read.
law = [];
info = struct('ok', false, 'tau', [], 'D', [], 'res', NaN, 'Dk', []);
if numel(t) < 3
    return;
end
k = round(t(:).' - t(1));
[k, iu] = unique(k, 'first');      % the first sample of a second, on MATLAB and Octave alike
W = W(:, iu);
rw = rw(:).';
rw = rw(iu);
n = k(end) + 1;
G = NaN(2, n);
G(:, k + 1) = W;
Rg = NaN(1, n);
Rg(k + 1) = rw;
tau = [];
D = [];
Dk = [];
if isfield(g, 'v3_Tw') && g.v3_Tw > 0
    fk = @(L) 1 - exp(-L/g.v3_Tw);      % the known noise's own structure function shape
else
    fk = @(L) 1;                        % white
end
for L = g.e2_lags(:).'
    if L >= n
        break;
    end
    d = G(:, 1 + L:end) - G(:, 1:end - L);
    ok = all(isfinite(d), 1);
    if sum(ok) >= g.e2_npair
        tau(end + 1) = L; %#ok<AGROW>
        D(end + 1) = mean(sum(d(:, ok).^2, 1))/4; %#ok<AGROW>   % half SF, averaged over the two axes
        rr = Rg(1 + L:end) + Rg(1:end - L);
        Dk(end + 1) = mean(rr(ok))/4*fk(L); %#ok<AGROW>
    end
end
if numel(tau) < 3
    return;
end
D = max(D, 1e-9);
best = Inf;
for T = g.sf_T(:).'
    A = [1 - exp(-tau(:)/T), tau(:)/2, ones(numel(tau), 1)]./D(:);
    x = lsqnonneg(A, 1 - Dk(:)./D(:));
    r = norm(A*x - (1 - Dk(:)./D(:)));
    if r < best
        best = r;
        law = struct('sig', sqrt(x(1)), 'T', T, 'q', sqrt(x(2)), 'sn', sqrt(x(3)));
    end
end
info = struct('ok', true, 'tau', tau, 'D', D, 'res', best, 'Dk', Dk);
end
