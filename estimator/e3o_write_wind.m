function [F, rep] = e3o_write_wind(F, w, p_wind)
%E3O_WRITE_WIND Write a wind into the filter (stage C0, ticket C0-1): the mean-wind slots (north, east, vertical) = w (3 x 1 NED), the gust
%   slots 0, their covariance rows and columns cleared (no correlation with the other states) and set to p_wind * I (6 x 6, the floor of
%   a known wind). ORACLE: w is a truth value handed over by E3O_STEP. rep.e_pre, rep.e_post: the filter's total wind error to w before /
%   after the write (norm, m/s), rep.w the total wind after.
ix = F.em.ix;
sh = numel(ix.nq) - numel(ix.th);
x = F.x;
P = F.P;
iw = [ix.wbar, ix.wz, ix.wg];
w = w(:);
tot = @(x) [x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh);
rep.e_pre = norm(tot(x) - w);
x(ix.wbar + sh) = w(1:2);
x(ix.nwz) = w(3);
x(ix.wg + sh) = 0;
P(iw, :) = 0;
P(:, iw) = 0;
P(iw, iw) = p_wind*eye(numel(iw));
rep.e_post = norm(tot(x) - w);
rep.w = tot(x);
F.x = x;
F.P = (P + P.')/2;
end
