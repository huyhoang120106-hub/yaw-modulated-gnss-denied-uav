#!/bin/bash
# Bring the S8 test wind into data/s8 of a job (after ci/s8_guard.sh passed in the plan job), check every file against the committed manifest, then write the release mark the MATLAB
# loader asks for (config/p3n_sets.m). Usage: ci/s8_fetch.sh [repo dir]. Prints file counts only.
set -eu
cd "${1:-$(dirname "$0")/..}"
git fetch -q --depth 1 origin data-s8
git checkout -q FETCH_HEAD -- data/s8
sha256sum -c --quiet ci/s8_manifest.sha256
n=$(find data/s8 -type f | wc -l)
m=$(wc -l < ci/s8_manifest.sha256)
[ "$n" -eq "$m" ] || { echo "data/s8 has $n files, the manifest $m"; exit 1; }
echo "released by ci/s8_guard.sh" > data/s8/RELEASED
echo "S8 wind: $n files match the manifest"
