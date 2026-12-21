#!/bin/sh
# L31 diagnosis: makes the verbatim copy of the repo's p3n_flyer_step under the name p3n_flyer_step_orig (git-ignored output, not committed),
# which the recording shadow p3n_flyer_step.m in this folder calls. Run once from the repo root.
sed 's/^function F = p3n_flyer_step(F, sens, orc)/function F = p3n_flyer_step_orig(F, sens, orc)/' estimator/p3n_flyer_step.m > analysis/diag_l31/shadow/p3n_flyer_step_orig.m
