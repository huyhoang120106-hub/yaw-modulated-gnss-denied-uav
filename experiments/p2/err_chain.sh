#!/bin/bash
# ERR run chain (analysis/PLAN_ERR.md): R0 -> check_r0 -> E1 dev -> check_e1('dev') -> E1 confirm
# -> check_e1('confirm'). Every rule is committed before its runs (R0_criteria.md, E1_criteria.md);
# this script only sequences the pre-registered steps, relaunching crashed workers (resumable jobs).
# Usage: nohup setsid bash experiments/p2/err_chain.sh <log dir> > <log dir>/err_chain.log 2>&1 &
set -u
cd "$(dirname "$0")/../.."
LOG=${1:-/tmp}
OCT=/usr/bin/octave-cli
NW=4
PRE="addpath('$(pwd)/checks'); addpath('$(pwd)/experiments/p2');"

count() { ls results/err/$1 2>/dev/null | wc -l; }
nrun() { ps -eo args | grep -c "^$OCT.*$1"; }

run_set() {   # run_set <job call prefix> <file glob> <expected> <log tag>
  local job=$1 glob=$2 want=$3 tag=$4
  for attempt in 1 2 3; do
    if [ "$(count "$glob")" -ge "$want" ]; then return 0; fi
    if [ "$(nrun "$job")" -eq 0 ]; then
      echo "$(date -u +%H:%M) launch $job attempt $attempt ($(count "$glob")/$want)"
      for p in $(seq 1 $NW); do
        nohup $OCT --no-gui -q --eval "$PRE ${job}($p, $NW${5:-})" >> "$LOG/${tag}_$p.log" 2>&1 &
      done
    fi
    while [ "$(nrun "$job")" -gt 0 ]; do sleep 60; done
  done
  [ "$(count "$glob")" -ge "$want" ]
}

echo "$(date -u +%H:%M) chain start"
run_set r0_jobs 'r0_*' 320 r0 || { echo "R0 incomplete: $(count 'r0_*')/320"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_r0" > "$LOG/check_r0.log" 2>&1
echo "$(date -u +%H:%M) check_r0: $(tail -1 "$LOG/check_r0.log")"
run_set e1_jobs 'e1_dev_*' 300 e1dev ", 'dev'" || { echo "E1 dev incomplete"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_e1('dev')" > "$LOG/check_e1_dev.log" 2>&1
echo "$(date -u +%H:%M) check_e1 dev: $(grep 'E1-b:' "$LOG/check_e1_dev.log")"
if grep -q "NO SCOPE" "$LOG/check_e1_dev.log"; then echo "no scope: stop (E1-c not run)"; exit 0; fi
run_set e1_jobs 'e1_confirm_*' 300 e1conf ", 'confirm'" || { echo "E1 confirm incomplete"; exit 1; }
$OCT --no-gui -q --eval "$PRE check_e1('confirm')" > "$LOG/check_e1_confirm.log" 2>&1
echo "$(date -u +%H:%M) check_e1 confirm: $(grep 'E1-c:' "$LOG/check_e1_confirm.log")"
echo "$(date -u +%H:%M) chain done"
