#!/bin/sh
# Escape-time runs on 4 workers (analysis/criterion_escape.md): worker $1 of 4, in order
# G1 (pass rule) first, then G0, T. Run from the repository root; resumes.
i=$1
octave --no-gui -q --eval "addpath([pwd '/checks']); add_project_paths; addpath([pwd '/experiments/wpn']); \
for g = {'G1', 'G0', 'T'}, esc_run('cal', g{1}, 'main', $i, 4); for c = {'main', 'Dm', 'Dp'}, esc_run('test', g{1}, c{1}, $i, 4); end; end"
