#!/bin/bash
# Tests of ci/s8_guard.sh and ci/s8_fetch.sh on a throw-away repository with a synthetic data-s8 branch (no real wind). Usage: bash ci/test_s8_guard.sh   Exit 0 = all pass.
set -u
root=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
fail=0; ck() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (exit $3, want $2): $(tail -1 "$T/log")"; fail=1; fi; }
g() { git -C "$T/w" "$@" > /dev/null 2>&1; }
guard() { bash "$T/w/ci/s8_guard.sh" "$T/w/${1:-req.json}" "$T/w" > "$T/log" 2>&1; echo $?; }
has() { grep -q "$1" "$T/log" && echo 0 || echo 1; }
git init -q --bare "$T/o.git"; git init -q "$T/w"; g remote add origin "$T/o.git"; mkdir -p "$T/w"/{ci,experiments/ml,analysis/staged/env,.github/workflows,docs}
cp "$root"/ci/s8_guard.sh "$root"/ci/s8_fetch.sh "$T/w/ci/"; cp "$root"/analysis/staged/env/S7_calib_v5d.json "$root"/analysis/staged/env/CRC_calib.json "$root"/analysis/staged/env/S7_rivals.json "$T/w/analysis/staged/env/"; cp "$root"/.github/workflows/sim.yml "$T/w/.github/workflows/"
echo 'x = 1;' > "$T/w/a.m"; echo 'x = 1' > "$T/w/experiments/ml/e.py"
cat > "$T/w/req.json" <<'J'
{"mode": "p3n", "tag": "s8", "set": "s8", "seeds": "s8", "split": "pair", "nparts": 121, "flyers": ["e2cm5","e0cm5","e0cm5_pool","iaer1005","iaer1005_q10","vb5","vb5_q05","e0p_def_cm","e0p_def","e0p_def_hd"], "post": "s5_check('s8')"}
J
cat > "$T/w/crc.json" <<'J'
{"mode": "p3n", "tag": "s8", "set": "s8", "seeds": "s8", "split": "pair", "nparts": 79, "flyers": ["crc5n","crc5x_pool"], "post": "s5_check('s8', fullfile('results','env'), '', '', struct('flyers', {{'crc5n','crc5x_pool'}}))"}
J
# synthetic test wind on an orphan branch, its manifest on the working branch
mkdir -p "$T/w/data/s8"; echo w > "$T/w/data/s8/s8_wind_light.mat"; echo s > "$T/w/data/s8/s8_segments.csv"
(cd "$T/w" && sha256sum data/s8/* > ci/s8_manifest.sha256); g checkout --orphan data-s8; g add data/s8; g commit -m d; g push origin data-s8; g rm -r -q --cached data/s8; rm -rf "$T/w/data"
g checkout --orphan work; g add -A; g commit -m criteria; C=$(git -C "$T/w" rev-parse HEAD); echo 'x = 2;' > "$T/w/a.m"; g commit -am flight; F=$(git -C "$T/w" rev-parse HEAD)
relf() { printf '{"released_by": "%s", "user_words": "%s", "criteria_commit": "%s", "flight_commit": "%s"}' "$1" "$2" "$3" "$4" > "$T/w/ci/s8_release.json"; }
ck "no release file" 1 "$(guard)"; ck "  says why" 0 "$(has 'is absent')"
relf user "bay S8" "$C" "$F"; g add -A; g commit -m release; ck "released, unchanged code, exact request" 0 "$(guard)"
relf director "bay S8" "$C" "$F"; ck "released by someone else" 1 "$(guard)"
relf user "" "$C" "$F"; ck "no user words" 1 "$(guard)"
relf user "bay S8" "$C" "${F:0:7}"; ck "short commit id" 1 "$(guard)"
relf user "bay S8" "$(printf '%040d' 1)" "$F"; ck "unknown criteria commit" 1 "$(guard)"
relf user "bay S8" "$C" "$F"
mut() { jq "$2" "$T/w/req.json" > "$T/w/r2.json"; ck "request: $1" 1 "$(guard r2.json)"; ck "  says why" 0 "$(has 'pre-registered')"; }
mut "one flyer less" '.flyers |= .[0:9]'; mut "seed list" '.seeds = [93201]'; mut "other tag" '.tag = "x"'; mut "set s7" '.set = "s7"'; mut "a condition" '.cond = "mass"'; mut "Octave" '.engine = "octave"'; mut "other post" '.post = "disp(1)"'
# the rival Crocoll: its own release file, its own request
ck "crc: the release of the ten flyers does not release it" 1 "$(guard crc.json)"; ck "  says why" 0 "$(has 's8_release_crc.json is absent')"
printf '{"released_by": "user", "user_words": "Bay Crocoll S8", "criteria_commit": "%s", "flight_commit": "%s"}' "$C" "$F" > "$T/w/ci/s8_release_crc.json"; ck "crc: released, exact request" 0 "$(guard crc.json)"
rm "$T/w/ci/s8_release.json"; ck "crc: its release does not release the ten flyers" 1 "$(guard)"; ck "  crc still released" 0 "$(guard crc.json)"; g checkout ci/s8_release.json
relf user "bay S8" "$C" "$F"
mutc() { jq "$2" "$T/w/crc.json" > "$T/w/r2.json"; ck "crc request: $1" 1 "$(guard r2.json)"; ck "  says why" 0 "$(has 'pre-registered')"; }
mutc "E2 added" '.flyers += ["e2cm5"]'; mutc "one build" '.flyers |= .[0:1]'; mutc "seed list" '.seeds = [93201]'; mutc "a condition" '.cond = "mass"'; mutc "the post of the ten flyers" '.post = "s5_check('"'s8'"')"'
rm -f "$T/w/r2.json"; echo doc > "$T/w/docs/a.md"; g add -A; g commit -m docs; ck "a later document is allowed" 0 "$(guard)"
for f in a.m experiments/ml/e.py analysis/staged/env/S7_rivals.json ci/s8_manifest.sha256 .github/workflows/sim.yml; do
  echo '%' >> "$T/w/$f"; g commit -am change; ck "changed after flight_commit: $f" 1 "$(guard)"; ck "  says why" 0 "$(has 'changed since')"; g reset --hard HEAD~1; done
echo ' ' >> "$T/w/analysis/staged/env/S7_calib_v5d.json"; g commit -am c; relf user "bay S8" "$C" "$(git -C "$T/w" rev-parse HEAD)"; ck "another calibration file, even before flight_commit" 1 "$(guard)"; ck "  says why" 0 "$(has 'not the frozen one')"; g reset --hard HEAD~1
echo ' ' >> "$T/w/analysis/staged/env/CRC_calib.json"; g commit -am c; ck "crc: another calibration file" 1 "$(guard crc.json)"; ck "  says why" 0 "$(has 'changed since')"; g reset --hard HEAD~1
fetch() { bash "$T/w/ci/s8_fetch.sh" "$T/w" > "$T/log" 2>&1; echo $?; }
ck "fetch: files match" 0 "$(fetch)"; ck "  release mark written" 0 "$([ -f "$T/w/data/s8/RELEASED" ]; echo $?)"; g reset --hard; rm -rf "$T/w/data"
sed -i '1s/^./0/;1s/^0\(.\)/f\1/' "$T/w/ci/s8_manifest.sha256"; ck "fetch: a file differs from the manifest" 1 "$(fetch)"; ck "  no release mark" 1 "$([ -f "$T/w/data/s8/RELEASED" ]; echo $?)"
g reset --hard; rm -rf "$T/w/data"; sed -i '$d' "$T/w/ci/s8_manifest.sha256"; ck "fetch: a file outside the manifest" 1 "$(fetch)"; ck "  no release mark" 1 "$([ -f "$T/w/data/s8/RELEASED" ]; echo $?)"
# the plan step of sim.yml calls the guard for tag s8 or set s8
ck "sim.yml calls the guard" 0 "$(grep -q 'bash ci/s8_guard.sh "$f" || exit 1' "$root/.github/workflows/sim.yml"; echo $?)"
ck "sim.yml fetches the wind in both jobs" 2 "$(grep -c 'bash ci/s8_fetch.sh' "$root/.github/workflows/sim.yml")"
[ $fail = 0 ] && echo "test_s8_guard: ALL PASS"; exit $fail
