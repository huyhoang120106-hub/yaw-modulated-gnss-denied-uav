function s = obs_exact(v)
%OBS_EXACT Exact symbolic rational of a double array (e.g. 0.36 -> 9/25, 32/35 -> 32/35).
[n, d] = rat(v, 1e-12);
s = sym(n)./sym(d);
end
