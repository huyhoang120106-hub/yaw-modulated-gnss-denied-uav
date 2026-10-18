function E = bnd_expm(M)
%BND_EXPM Matrix exponential by scaling and squaring of a Taylor series (no balancing).
%   E = BND_EXPM(M). M is scaled by 2^-s so that norm(M, 1)/2^s <= 0.25, the
%   Taylor series is summed to degree 18 (truncation below 1e-28 relative),
%   and the result is squared s times. Used for the WP1 transition matrices
%   instead of EXPM: GNU Octave's EXPM balances the matrix first, which loses
%   several digits on these error-state matrices (entries from 1e-21 to 10);
%   at one stop-and-go step it returned exp(-0.023) = 1 on the drag damping of
%   v_N (Higham, SIAM Rev. 51 (2009) 747-764, on balancing in expm). The same
%   code on both platforms keeps MATLAB and Octave results identical.
n = size(M, 1);
nrm = norm(M, 1);
s = 0;
if nrm > 0.25
    s = ceil(log2(nrm/0.25));
end
Ms = M/2^s;
E = eye(n);
term = eye(n);
for k = 1:18
    term = term*Ms/k;
    E = E + term;
end
for k = 1:s
    E = E*E;
end
end
