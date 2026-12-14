#!/bin/bash
# ERR run chain, part 5: stage C1 (analysis/staged/err/C1_criteria.md). Waits for chain 4 (E3) to
# finish, then C1 dev (160 flights) -> check_c1('dev') -> if the dev gate passes, C1 confirm (160
# flights, frozen arm) -> check_c1('confirm'). Resumable; files results/p2/c1<set>_*.mat.
# Usage: nohup setsid bash experiments/p2/err_chain5.sh <log dir> > <log dir>/err_chain5.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"
count() { ls results/p2/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }
run_set() {   # run_set <set> <expected>
  for attempt in 1 2 3; do
    [ "$(count "c1$1_*")" -ge "$2" ] && return 0
    if [ "$(nrun "c1_jobs(.*'$1')")" -eq 0 ]; then
      echo "$(date -u +%H:%M) launch c1_jobs $1 attempt $attempt ($(count "c1$1_*")/$2)"
      for p in $(seq 1 $NW); do
        nohup $OCT --no-gui -q --eval "$PRE c1_jobs($p, $NW, '$1')" >> "$LOG/c1$1_$p.log" 2>&1 &
      done
    fi
    while [ "$(nrun "c1_jobs(.*'$1')")" -gt 0 ]; do sleep 60; done
  done
  [ "$(count "c1$1_*")" -ge "$2" ]
}
echo "$(date -u +%H:%M) chain5 waiting for chain 4"
until grep -q "chain4 done\|incomplete" "$LOG/err_chain4.log" 2>/dev/null; do sleep 120; done
run_set dev 160 || { echo "C1 dev incomplete: $(count 'c1dev_*')/160"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_c1('dev')" > "$LOG/check_c1_dev.log" 2>&1
echo "$(date -u +%H:%M) check_c1 dev: $(grep 'Dev gate' "$LOG/check_c1_dev.log")"
if ! grep -q "Dev gate.*PASS" "$LOG/check_c1_dev.log"; then echo "dev gate FAIL: stop (no confirm)"; exit 0; fi
run_set confirm 160 || { echo "C1 confirm incomplete: $(count 'c1confirm_*')/160"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_c1('confirm')" > "$LOG/check_c1_confirm.log" 2>&1
echo "$(date -u +%H:%M) check_c1 confirm: $(grep 'C1 confirm' "$LOG/check_c1_confirm.log")"
echo "$(date -u +%H:%M) chain5 done"
