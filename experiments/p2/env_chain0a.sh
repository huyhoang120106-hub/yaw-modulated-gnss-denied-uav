#!/bin/bash
# ENV run chain 0a: stage ENV0a checks (analysis/staged/env/ENV0a_criteria.md): 36 flights (revision 1) -> check_env0a.
# Resumable; files results/env/env0a_*.mat.
# Usage: nohup setsid bash experiments/p2/env_chain0a.sh <log dir> > <log dir>/env_chain0a.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/env/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }
for attempt in 1 2 3; do
  [ "$(count 'env0a_*')" -ge 36 ] && break
  if [ "$(nrun env0a_jobs)" -eq 0 ]; then
    echo "$(date -u +%H:%M) launch env0a_jobs attempt $attempt ($(count 'env0a_*')/36)"
    for p in $(seq 1 $NW); do
      nohup $OCT --no-gui -q --eval "$PRE env0a_jobs($p, $NW)" >> "$LOG/env0a_$p.log" 2>&1 &
    done
    sleep 30   # let the workers show in ps before the wait (no double launch)
  fi
  while [ "$(nrun env0a_jobs)" -gt 0 ]; do sleep 60; done
done
[ "$(count 'env0a_*')" -ge 36 ] || { echo "ENV0a incomplete: $(count 'env0a_*')/36"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_env0a" > "$LOG/check_env0a.log" 2>&1
echo "$(date -u +%H:%M) check_env0a: $(grep -c PASS "$LOG/check_env0a.log") PASS, $(grep -c FAIL "$LOG/check_env0a.log") FAIL"
echo "$(date -u +%H:%M) chain0a done"
