function o = wpn_e0_kd(o)
%WPN_E0_KD E0-kd (stage E3, analysis/staged/err/E3_criteria.md): E0-std (WPN_E0_STD options o)
%   with its drag-scale consider states (o.e0_consider, k_d) released at GNSS-loss detection, so
%   the yaw sweep can make them observable. Before t_det the filter is E0-std exactly.
assert(isfield(o, 'e0_consider') && ~isempty(o.e0_consider), 'wpn_e0_kd:std', 'apply WPN_E0_STD first');
o.kd_release = true;
end
