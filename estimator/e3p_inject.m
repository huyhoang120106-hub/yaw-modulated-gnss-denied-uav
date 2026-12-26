function x = e3p_inject(x, dx, ix)
%E3P_INJECT Apply an error-state correction dx (23 x 1) to the nominal state x (24 x 1): the attitude is left-multiplied,
%   q <- dq(dx(th)) q (as the PX4 error definition, E0P_spec.md Section 2), the rest is added.
q = e3p_qmul(e3p_qexp(dx(ix.th)), x(ix.nq));
x(ix.nq) = q/norm(q);
x(ix.nv) = x(ix.nv) + dx(ix.v);
x(ix.np) = x(ix.np) + dx(ix.p);
x(ix.nbg) = x(ix.nbg) + dx(ix.bg);
x(ix.nba) = x(ix.nba) + dx(ix.ba);
x(ix.nmi) = x(ix.nmi) + dx(ix.mi);
x(ix.nmb) = x(ix.nmb) + dx(ix.mb);
x(ix.nw) = x(ix.nw) + dx(ix.w);
end
