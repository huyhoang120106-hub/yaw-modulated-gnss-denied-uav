#!/usr/bin/env bash
# Helper for the GitHub Actions simulation runs (.github/workflows/sim.yml; skills gh-sim, gh-sim-report).
# Run from the repo root in a session that has `gh` (REST only) and push rights on the working branch.
#   ci/gh_sim.sh latest                 id of the newest sim run on the current branch
#   ci/gh_sim.sh status RUN             run state and job counts (one line)
#   ci/gh_sim.sh watch RUN [MAX]        follow RUN to its end; when a fly job failed or timed out, start a resume
#                                       run (resume_run = that run, same nparts) and follow it, at most MAX times
#                                       (default 3); one event line per state change; last line DONE / GAVE UP
#   ci/gh_sim.sh resume RUN             set resume_run = RUN in ci/sim_request.json, commit, push (starts a run)
#   ci/gh_sim.sh fetch RUN DIR          download the run's tables artifact (CSVs, timing) into DIR
set -u
R=repos/huyhoang120106-hub/yaw-modulated-gnss-denied-uav
BR=$(git rev-parse --abbrev-ref HEAD)
REQ=ci/sim_request.json

api() {  # gh api with retries (network hiccups must not end a watch)
    local i out
    for i in 1 2 3 4 5; do
        out=$(gh api "$@" 2>/dev/null) && { printf '%s' "$out"; return 0; }
        sleep $((i * 10))
    done
    return 1
}

latest() {
    echo "$(api "$R/actions/workflows/sim.yml/runs?branch=$BR&per_page=1" --jq '.workflow_runs[0].id')"
}

status() {
    local s j
    s=$(api "$R/actions/runs/$1" --jq '.status + " " + (.conclusion // "-")') || { echo "unknown"; return; }
    j=$(api "$R/actions/runs/$1/jobs?per_page=100" --paginate --jq '.jobs[] | select(.name|startswith("fly")) | (.status + ":" + (.conclusion // "-"))' |
        sort | uniq -c | awk '{printf "%s%s=%s", (NR>1?" ":""), $2, $1}')
    echo "run $1: $s | fly jobs: ${j:-none yet}"
}

fly_failed() {  # number of fly jobs that did not succeed
    api "$R/actions/runs/$1/jobs?per_page=100" --paginate \
        --jq '[.jobs[] | select(.name|startswith("fly")) | select(.conclusion != "success")] | length' |
        awk '{s += $1} END {print s + 0}'
}

resume() {
    git pull -q --no-rebase origin "$BR" || true
    jq --arg r "$1" '.resume_run = $r' "$REQ" > "$REQ.tmp" && mv "$REQ.tmp" "$REQ"
    git add "$REQ"
    git commit -q -m "CI: resume simulation run $1 (failed or timed-out parts)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_0187UsDBFRD9D8j8gNe1CcnW"
    local i
    for i in 1 2 3 4; do git push -q origin "$BR" && return 0; sleep $((2 ** i)); done
    return 1
}

watch() {
    local run=$1 max=${2:-3} tries=0 prev="" cur nf new
    while true; do
        cur=$(status "$run")
        [ "$cur" != "$prev" ] && echo "$cur" && prev=$cur
        case "$cur" in
            *": completed "*)
                nf=$(fly_failed "$run")
                if [ "$nf" -eq 0 ]; then
                    echo "DONE run $run (all fly jobs succeeded)"
                    return 0
                fi
                if [ "$tries" -ge "$max" ]; then
                    echo "GAVE UP run $run: $nf fly job(s) not successful after $tries resume run(s)"
                    return 1
                fi
                tries=$((tries + 1))
                echo "RESUME $tries/$max: run $run had $nf failed fly job(s); starting a resume run"
                resume "$run" || { echo "GAVE UP: push of the resume request failed"; return 1; }
                new=""
                while [ -z "$new" ] || [ "$new" = "$run" ]; do sleep 20; new=$(latest); done
                run=$new
                prev=""
                echo "following resume run $run"
                ;;
        esac
        sleep 60
    done
}

fetch() {
    local id
    id=$(api "$R/actions/runs/$1/artifacts?per_page=100" --jq '.artifacts[] | select(.name|startswith("tables-")) | .id' | head -1)
    [ -n "$id" ] || { echo "no tables artifact in run $1"; return 1; }
    mkdir -p "$2"
    # binary: straight to the file (a command substitution in api() would drop the zip's null bytes)
    local i ok=1
    for i in 1 2 3 4 5; do
        gh api "$R/actions/artifacts/$id/zip" > "$2/tables.zip" 2>/dev/null && { ok=0; break; }
        sleep $((i * 10))
    done
    [ "$ok" -eq 0 ] && (cd "$2" && unzip -oq tables.zip && rm tables.zip) || { echo "download of artifact $id failed"; return 1; }
    echo "tables of run $1 in $2"
}

cmd=${1:-}
shift || true
case "$cmd" in
    latest) latest ;;
    status) status "$1" ;;
    watch) watch "$@" ;;
    resume) resume "$1" ;;
    fetch) fetch "$1" "$2" ;;
    *) sed -n '2,12p' "$0"; exit 2 ;;
esac
