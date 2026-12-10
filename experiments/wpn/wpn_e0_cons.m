function o = wpn_e0_cons(o, f)
%WPN_E0_CONS E0-cons (stage C2, analysis/staged/err/C2_criteria.md): E0-std (WPN_E0_STD options o)
%   with its drag model D2 multiplied by a fixed factor f > 1 (conservative drag), the drag-scale
%   consider states unchanged. Control for the E0-kd mechanism: if E0-cons matches E0-kd, the gain
%   is a biased-high drag gain, not drag estimation.
o.drag_bias = f;
end
