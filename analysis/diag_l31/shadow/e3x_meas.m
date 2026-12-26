function [h, H] = e3x_meas(x, em)
% L31b DIAGNOSIS SHADOW (analysis/staged/env/L31b_diag.md part (d)): the verbatim E3X_MEAS (as e3x_meas_orig, made by make_orig.sh), except that when the replay sets
% em.diag_noth = true the tilt columns of the two horizontal accelerometer rows are zeroed (the drag-force measurement then no longer corrects the attitude; the heading row
% is untouched). Without that field (every flight, every other variant) it is bit-identical to the repo's function. Used only by diag_l31b_replay.m; never on a flight path.
[h, H] = e3x_meas_orig(x, em);
if isfield(em, 'diag_noth') && em.diag_noth
    H(1:2, em.ix.th) = 0;
end
end
