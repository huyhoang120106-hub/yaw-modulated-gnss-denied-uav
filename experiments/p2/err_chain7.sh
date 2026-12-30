#!/bin/bash
# ERR run chain, part 7: stage C3 (analysis/staged/err/C3_criteria.md): 80 flights -> check_c3.
# Resumable; files results/p2/c3dev_*.mat.
# Usage: nohup setsid bash experiments/p2/err_chain7.sh <log dir> > <log dir>/err_chain7.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/p2/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }
for attempt in 1 2 3; do
  [ "$(count 'c3dev_*')" -ge 80 ] && break
  if [ "$(nrun c3_jobs)" -eq 0 ]; then
    echo "$(date -u +%H:%M) launch c3_jobs attempt $attempt ($(count 'c3dev_*')/80)"
    for p in $(seq 1 $NW); do
      nohup $OCT --no-gui -q --eval "$PRE c3_jobs($p, $NW)" >> "$LOG/c3_$p.log" 2>&1 &
    done
  fi
  while [ "$(nrun c3_jobs)" -gt 0 ]; do sleep 60; done
done
[ "$(count 'c3dev_*')" -ge 80 ] || { echo "C3 incomplete: $(count 'c3dev_*')/80"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_c3" > "$LOG/check_c3.log" 2>&1
echo "$(date -u +%H:%M) check_c3: $(grep 'C3 verdict' "$LOG/check_c3.log")"
echo "$(date -u +%H:%M) chain7 done"
