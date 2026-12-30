#!/bin/bash
# ERR run chain, part 4: stage E3 (analysis/staged/err/E3_criteria.md) then check_e3.
# Usage: nohup setsid bash experiments/p2/err_chain4.sh <log dir> > <log dir>/err_chain4.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/err/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }
for attempt in 1 2 3; do
  [ "$(count 'e1_e3*')" -ge 340 ] && break
  if [ "$(nrun e3_jobs)" -eq 0 ]; then
    echo "$(date -u +%H:%M) launch e3_jobs attempt $attempt ($(count 'e1_e3*')/340)"
    for p in $(seq 1 $NW); do
      nohup $OCT --no-gui -q --eval "$PRE e3_jobs($p, $NW)" >> "$LOG/e3_$p.log" 2>&1 &
    done
  fi
  while [ "$(nrun e3_jobs)" -gt 0 ]; do sleep 60; done
done
[ "$(count 'e1_e3*')" -ge 340 ] || { echo "E3 incomplete: $(count 'e1_e3*')/340"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_e3" > "$LOG/check_e3.log" 2>&1
echo "$(date -u +%H:%M) check_e3: $(grep 'E3-1' "$LOG/check_e3.log")"
echo "$(date -u +%H:%M) chain4 done"
