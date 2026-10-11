function x = eskf_inject(x, dx, ix)
%ESKF_INJECT Add an error-state vector to the nominal state (x <- x [+] dx).
x.p = x.p + dx(ix.p);
x.v = x.v + dx(ix.v);
x.R = orthonormalize(x.R*expm_so3(dx(ix.th)));
x.bg = x.bg + dx(ix.bg);
x.ba = x.ba + dx(ix.ba);
x.w = x.w + dx(ix.w);
end
