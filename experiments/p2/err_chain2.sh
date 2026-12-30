#!/bin/bash
# ERR run chain, part 2: waits for err_chain.sh to finish E1 ('chain done' in its log), then runs
# E2 (analysis/staged/err/E2_criteria.md, committed before E1 results were read) and check_e2.
# Usage: nohup setsid bash experiments/p2/err_chain2.sh <log dir> > <log dir>/err_chain2.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/err/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }

echo "$(date -u +%H:%M) chain2 waiting for E1"
until grep -q "chain done\|no scope\|incomplete" "$LOG/err_chain.log" 2>/dev/null; do sleep 120; done
if grep -q "incomplete" "$LOG/err_chain.log"; then echo "E1 incomplete: chain2 stops"; exit 1; fi
[ -f results/e1_scope_dev.mat ] || { echo "no results/e1_scope_dev.mat: chain2 stops"; exit 1; }
for attempt in 1 2 3; do
  [ "$(count 'e2_dev_*')" -ge 540 ] && break
  if [ "$(nrun e2_jobs)" -eq 0 ]; then
    echo "$(date -u +%H:%M) launch e2_jobs attempt $attempt ($(count 'e2_dev_*')/540)"
    for p in $(seq 1 $NW); do
      nohup $OCT --no-gui -q --eval "$PRE e2_jobs($p, $NW)" >> "$LOG/e2_$p.log" 2>&1 &
    done
  fi
  while [ "$(nrun e2_jobs)" -gt 0 ]; do sleep 60; done
done
[ "$(count 'e2_dev_*')" -ge 540 ] || { echo "E2 incomplete: $(count 'e2_dev_*')/540"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_e2('dev')" > "$LOG/check_e2.log" 2>&1
echo "$(date -u +%H:%M) check_e2: $(grep 'E2-1' "$LOG/check_e2.log")"
echo "$(date -u +%H:%M) chain2 done"
