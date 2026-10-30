#!/bin/sh
# Escape-time v2 runs on 4 workers (analysis/criterion_escape_v2.md): worker $1 of 4.
# Current IMU first (calibration, test x 3 drag cases, check C, sensitivity: drift LOWER, heading
# 0.115 and 3 deg), then I, T. From the repo root; resumes. Not launched (user, 2026-10-30).
i=$1
octave --no-gui -q --eval "addpath([pwd '/checks']); add_project_paths; addpath([pwd '/experiments/wpn']); \
esc2_run('cal', 'G1', 'main', $i, 4); for c = {'main', 'Dm', 'Dp'}, esc2_run('test', 'G1', c{1}, $i, 4); end; \
esc2_run('test', 'G1', 'main', $i, 4, 'nosweep'); \
for s = {'drift_lower', 'head_q', 'head_3'}, esc2_run('test', 'G1', 'main', $i, 4, s{1}); end; \
for g = {'I', 'T'}, esc2_run('cal', g{1}, 'main', $i, 4); for c = {'main', 'Dm', 'Dp'}, esc2_run('test', g{1}, c{1}, $i, 4); end; end"
