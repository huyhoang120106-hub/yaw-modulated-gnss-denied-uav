#!/bin/bash
# ENV run chain 0b: stage ENV0b (analysis/staged/env/ENV0b_criteria.md): 100 training flights ->
# train the base / sh08 networks -> 20 check flights -> check_env0b. Resumable.
# Usage: nohup setsid bash experiments/p2/env_chain0b.sh <log dir> > <log dir>/env_chain0b.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/env/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }
stage() {   # stage <jobs fn> <file glob> <n>
  for attempt in 1 2 3; do
    [ "$(count "$2")" -ge "$3" ] && break
    if [ "$(nrun "$1")" -eq 0 ]; then
      echo "$(date -u +%H:%M) launch $1 attempt $attempt ($(count "$2")/$3)"
      for p in $(seq 1 $NW); do
        nohup $OCT --no-gui -q --eval "$PRE $1($p, $NW)" >> "$LOG/${1}_$p.log" 2>&1 &
      done
      sleep 30   # let the workers show in ps before the wait (no double launch)
    fi
    while [ "$(nrun "$1")" -gt 0 ]; do sleep 30; done
  done
  [ "$(count "$2")" -ge "$3" ] || { echo "$1 incomplete: $(count "$2")/$3"; exit 1; }
}
stage env_nn_jobs 'nntrain_*' 100
for law in base sh08; do
  [ -f results/env/nn_$law.mat ] || $OCT --no-gui -q --eval "$PRE env_nn_train('$law')" >> "$LOG/env_nn_train.log" 2>&1
  echo "$(date -u +%H:%M) $(grep "^nn $law" "$LOG/env_nn_train.log" | tail -1)"
done
stage env0b_jobs 'env0b_*' 20
$OCT --no-gui -q --eval "$PRE check_env0b" > "$LOG/check_env0b.log" 2>&1
echo "$(date -u +%H:%M) check_env0b: $(grep -c PASS "$LOG/check_env0b.log") PASS, $(grep -c FAIL "$LOG/check_env0b.log") FAIL"
echo "$(date -u +%H:%M) chain0b done"
