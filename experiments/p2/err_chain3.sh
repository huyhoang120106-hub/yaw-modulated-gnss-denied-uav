#!/bin/bash
# ERR run chain, part 3: stage E1b (analysis/staged/err/E1b_criteria.md) then check_e1b.
# Usage: nohup setsid bash experiments/p2/err_chain3.sh <log dir> > <log dir>/err_chain3.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/err/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }
for attempt in 1 2 3; do
  [ "$(count 'e1_e1b*')" -ge 480 ] && break
  if [ "$(nrun e1b_jobs)" -eq 0 ]; then
    echo "$(date -u +%H:%M) launch e1b_jobs attempt $attempt ($(count 'e1_e1b*')/480)"
    for p in $(seq 1 $NW); do
      nohup $OCT --no-gui -q --eval "$PRE e1b_jobs($p, $NW)" >> "$LOG/e1b_$p.log" 2>&1 &
    done
  fi
  while [ "$(nrun e1b_jobs)" -gt 0 ]; do sleep 60; done
done
[ "$(count 'e1_e1b*')" -ge 480 ] || { echo "E1b incomplete: $(count 'e1_e1b*')/480"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_e1b" > "$LOG/check_e1b.log" 2>&1
echo "$(date -u +%H:%M) check_e1b: $(grep 'threshold' "$LOG/check_e1b.log")"
echo "$(date -u +%H:%M) chain3 done"
