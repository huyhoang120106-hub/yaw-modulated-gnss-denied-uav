#!/bin/bash
# ENV run chain 1: stage ENV1 (analysis/staged/env/ENV1_criteria.md), Octave, 4 workers, seed block by
# seed block (10 seeds x 47 cells each), interim env1_summary after every block. Starts only if
# check_env0a and check_env0b passed (their logs in <log dir>). Resumable.
# Usage: nohup setsid bash experiments/p2/env_chain1.sh <log dir> > <log dir>/env_chain1.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
for c in check_env0a check_env0b; do
  if [ ! -f "$LOG/$c.log" ] || grep -q FAIL "$LOG/$c.log" || ! grep -q PASS "$LOG/$c.log"; then
    echo "$(date -u +%H:%M) gate: $c did not pass, ENV1 not started"; exit 1
  fi
done
count() { ls results/env/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*env1_jobs"; }
for blk in 1 2 3 4 5; do
  n=$((blk*470))
  for attempt in 1 2 3; do
    [ "$(count 'env1_*_9*.mat')" -ge $n ] && break
    if [ "$(nrun)" -eq 0 ]; then
      echo "$(date -u +%H:%M) block $blk launch attempt $attempt ($(count 'env1_*_9*.mat')/$n)"
      for p in $(seq 1 $NW); do
        nohup $OCT --no-gui -q --eval "$PRE env1_jobs($p, $NW, $blk)" >> "$LOG/env1_$p.log" 2>&1 &
      done
      sleep 30   # let the workers show in ps before the wait (no double launch)
    fi
    while [ "$(nrun)" -gt 0 ]; do sleep 60; done
  done
  [ "$(count 'env1_*_9*.mat')" -ge $n ] || { echo "block $blk incomplete: $(count 'env1_*_9*.mat')/$n"; exit 1; }
  $OCT --no-gui -q --eval "$PRE env1_summary('env1')" > "$LOG/env1_summary_b$blk.log" 2>&1
  cp results/env/env1_tables.md "results/env/env1_tables_N$((blk*10)).md"
  echo "$(date -u +%H:%M) block $blk done: $(grep '^env1:' "$LOG/env1_summary_b$blk.log")"
done
echo "$(date -u +%H:%M) chain1 done"
