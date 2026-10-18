function s = bnd_var(e, dwdt, tau_wd)
%BND_VAR Summary (BND_SUMMARY) of the variant of a BND_EVAL result with this wind rate and tau_wd.
j = find(abs([e.var.dwdt] - dwdt) < 1e-12 & abs([e.var.tau_wd] - tau_wd) < 1e-9, 1);
if isempty(j)
    error('bnd_var:missing', 'No variant dw/dt = %g, tau_wd = %g in %s.', dwdt, tau_wd, e.name);
end
s = e.var(j).s;
end
