function x = p3n_export_params()
%P3N_EXPORT_PARAMS Settings of the S5 3D export (ticket T-L; S5_design.md Section 6): the values of AP_EXPORT, so the two
%   exports cannot drift. Every value carries one class tag (checks/p3_param_classes.m). No truth.
x.Wv = [20 50];                     % [m] CHECK: corridor widths exported by default, as ap_export.m
x.CF = 0.1:0.1:4;                   % [-] CHECK: scales of the own 95 % bound exported; floor 0.5 -> 0.1 on 2026-12-14 (40 values; E2's needed scale is below 0.5 on many dev segments, S78_criteria_draft.md Section 12.5); ap_export.m (2D) keeps 0.5:0.1:4
x.chi2_95 = 5.991;                  % [-] SOURCE: chi-square, 2 degrees of freedom, 95 % quantile (ap_export.m CHI2_95)
x.tau_nees = 60;                    % [s] CHECK: the NEES column is read this long after the final entry (ap_export.m: stage KS)
x.n_head = 30;                      % [-] SOURCE: number of leading ap_export columns before the L columns (seed ... law_sn)
x.names3 = {'alt_err', 'nees3_60', 'frac_sat', 'frac_clamp', 'law_v_sig', 'law_v_T', 'law_v_q', 'akf_b', 'akf_g3', 'cal_ok'};   % [-] NUMERIC: the 3D columns appended after ap_export's
x.wh_win = 10;                      % [s] NUMERIC: the window before the final entry over which the flyer's own horizontal wind estimate is averaged for wh_n, wh_e (director 2026-12-14, DG2 ticket)
x.names_wh = {'wh_n', 'wh_e'};      % [-] NUMERIC: the two columns appended after cal_ok when the export is asked for them (tag dg2 only)
end
