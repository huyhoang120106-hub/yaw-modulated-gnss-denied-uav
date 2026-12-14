#!/bin/bash
# ERR run chain, part 6: stage C2 (analysis/staged/err/C2_criteria.md): C2 dev (320 flights) ->
# check_c2('dev') -> if the dev gate passes, C2 confirm (320 flights, frozen arm) ->
# check_c2('confirm'). Resumable; files results/p2/c2<set>_*.mat.
# Usage: nohup setsid bash experiments/p2/err_chain6.sh <log dir> > <log dir>/err_chain6.log 2>&1 &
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
    [ "$(count "c2$1_*")" -ge "$2" ] && return 0
    if [ "$(nrun "c2_jobs(.*'$1')")" -eq 0 ]; then
      echo "$(date -u +%H:%M) launch c2_jobs $1 attempt $attempt ($(count "c2$1_*")/$2)"
      for p in $(seq 1 $NW); do
        nohup $OCT --no-gui -q --eval "$PRE c2_jobs($p, $NW, '$1')" >> "$LOG/c2$1_$p.log" 2>&1 &
      done
    fi
    while [ "$(nrun "c2_jobs(.*'$1')")" -gt 0 ]; do sleep 60; done
  done
  [ "$(count "c2$1_*")" -ge "$2" ]
}
run_set dev 320 || { echo "C2 dev incomplete: $(count 'c2dev_*')/320"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_c2('dev')" > "$LOG/check_c2_dev.log" 2>&1
echo "$(date -u +%H:%M) check_c2 dev: $(grep 'Dev gate' "$LOG/check_c2_dev.log")"
if ! grep -q "Dev gate.*PASS" "$LOG/check_c2_dev.log"; then echo "dev gate FAIL: stop (no confirm)"; exit 0; fi
run_set confirm 320 || { echo "C2 confirm incomplete: $(count 'c2confirm_*')/320"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_c2('confirm')" > "$LOG/check_c2_confirm.log" 2>&1
echo "$(date -u +%H:%M) check_c2 confirm: $(grep 'C2 confirm' "$LOG/check_c2_confirm.log")"
echo "$(date -u +%H:%M) chain6 done"
