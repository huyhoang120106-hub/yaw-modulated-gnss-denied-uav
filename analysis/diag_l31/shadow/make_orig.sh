#!/bin/sh
# L31 diagnosis: makes the verbatim copy of the repo's p3n_flyer_step under the name p3n_flyer_step_orig (git-ignored output, not committed),
# which the recording shadow p3n_flyer_step.m in this folder calls. Run once from the repo root.
sed 's/^function F = p3n_flyer_step(F, sens, orc)/function F = p3n_flyer_step_orig(F, sens, orc)/' estimator/p3n_flyer_step.m > analysis/diag_l31/shadow/p3n_flyer_step_orig.m
# L31b: the verbatim copy of the repo's p3n_log under the name p3n_log_orig, which the recording shadow p3n_log.m in this folder calls
sed 's/^function L = p3n_log(L, S, C, what)/function L = p3n_log_orig(L, S, C, what)/' experiments/p3d/p3n_log.m > analysis/diag_l31/shadow/p3n_log_orig.m
# L31b part (d): the verbatim copy of the repo's e3x_meas under the name e3x_meas_orig, which the shadow e3x_meas.m in this folder calls
sed 's/^function \[h, H\] = e3x_meas(x, em)/function [h, H] = e3x_meas_orig(x, em)/' estimator/e3x_meas.m > analysis/diag_l31/shadow/e3x_meas_orig.m
