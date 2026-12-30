function a = akf_memory(a, m)
%AKF_MEMORY Stage RN revision 7 (analysis/staged/env/RN_criteria.md): the IAE / VB-AKF competitors' memory scaled by m
%   (the user 2026-12-04: the competitors tuned as ours was). IAE: the window N epochs and T seconds times m. VB: the
%   effective memory 1/(1 - rho) epochs times m, i.e. 1 - rho divided by m (the seconds reading follows, as it is
%   rho^(dt/dt_src)). m = 1 returns the published settings unchanged.
assert(isscalar(m) && m > 0, 'akf_memory:m', 'the memory scale must be a positive scalar');
a.iae_N = max(1, round(a.iae_N*m));
a.iae_T = a.iae_T*m;
a.vb_rho = 1 - (1 - a.vb_rho)/m;
end
