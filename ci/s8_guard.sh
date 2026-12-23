#!/bin/bash
# Release guard of the S8 test run (analysis/staged/env/S78_criteria.md Section 20 item 4). Usage: ci/s8_guard.sh <request.json> [repo dir]
# Exit 0 only if the user released S8, the criteria and the flown code are fixed ancestors of this commit, nothing that flies or judges changed since, and the request is
# exactly the pre-registered one. It opens no wind file. Called by the plan step of .github/workflows/sim.yml; tests: ci/test_s8_guard.sh
set -u
req=$(realpath "$1") || exit 1
cd "${2:-$(dirname "$0")/..}" || exit 1
CALIB=analysis/staged/env/S7_calib_v5d.json
CALIB_SHA=2aaf08f0668c7ebd88deac367ad706aaf4770ca4f6725999d6e81f24a349dbab
FLYERS='["e2cm5","e0cm5","e0cm5_pool","iaer1005","iaer1005_q10","vb5","vb5_q05","e0p_def_cm","e0p_def","e0p_def_hd"]'
FROZEN=('*.m' 'experiments/ml/*.py' "$CALIB" analysis/staged/env/S7_rivals.json ci/s8_guard.sh ci/s8_fetch.sh ci/s8_manifest.sha256 .github/workflows/sim.yml)
rel=ci/s8_release.json
no() { echo "S8 REFUSED: $1"; exit 1; }
[ -f "$rel" ] || no "$rel is absent (the user has not released S8)"
[ "$(jq -r '.released_by // ""' "$rel")" = user ] || no 'released_by must be "user"'
[ -n "$(jq -r '.user_words // ""' "$rel")" ] || no "user_words is empty"
for k in criteria_commit flight_commit; do
  c=$(jq -r ".$k // \"\"" "$rel")
  [[ "$c" =~ ^[0-9a-f]{40}$ ]] || no "$k is not a full commit id"
  git merge-base --is-ancestor "$c" HEAD 2>/dev/null || no "$k is not an ancestor of this commit"
done
fc=$(jq -r .flight_commit "$rel")
ch=$(git diff --name-only "$fc" HEAD -- "${FROZEN[@]}") || no "cannot compare with flight_commit"
[ -z "$ch" ] || no "changed since flight_commit: $(echo "$ch" | tr '\n' ' ')"
[ -s ci/s8_manifest.sha256 ] || no "ci/s8_manifest.sha256 is absent"
[ "$(sha256sum "$CALIB" | cut -d' ' -f1)" = "$CALIB_SHA" ] || no "the calibration file is not the frozen one"
jq -e --argjson f "$FLYERS" '.mode == "p3n" and .tag == "s8" and .set == "s8" and .seeds == "s8" and .split == "pair" and .flyers == $f and (.engine // "matlab") == "matlab"
  and (.cond // "") == "" and .post == "s5_check('"'s8'"')"' "$req" > /dev/null || no "the request is not the pre-registered one (tag, set, seeds, split, flyers, engine, cond, post)"
echo "S8 released: criteria $(jq -r '.criteria_commit[0:7]' "$rel"), code $(jq -r '.flight_commit[0:7]' "$rel")"
