function v = rns_values()
%RNS_VALUES Stage RN sweep (analysis/staged/env/RN_criteria.md): the drag-measurement model error values flown besides
%   RN's main value (PX4's sqrt(2.5) m/s^2): the old base 0.05, then 0.25, 0.5, 1.0 and 2.5 m/s^2.
v = [0.05 0.25 0.5 1.0 2.5];        % [m/s^2] RANGE: the sweep (0.05 = the old unsourced base value, for the curve)
end
