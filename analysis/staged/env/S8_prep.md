# S8 preparation (2026-12-23): **READY, NOT RELEASED, NOT FLOWN**

User: "Chuẩn bị S8". Criteria: `S78_criteria.md` Section 20 (commit 8af87f4, before any test-day fetch; items 10-11 in 5f12404, before the build). Code: c1635eb, workflow `tests` green (MATLAB R2022b and Python).

## 1. Sealed test wind: build PASS
Branch `data-s8` (commit 2486360, 7 files, 85 MB), sha256 of every file in `ci/s8_manifest.sha256`. Same chain, rules and constants as S7. Only integer counts were read.

| step | count |
|---|---|
| days planned / built | 108 / 106: WFIP2 55 of 56, ASIT 45 of 46, MoTUS 6 of 6 |
| segments cut / pass quality / pass WQC / pass rule H | 5718 / 5513 / 5216 / 4868 |
| drawn | light 200 (WFIP2 76, ASIT 76, MoTUS 48; 67 days), moderate 200 (100 / 100; 73 days), strong 200 (100 / 100; 48 days); 104 days in all |

- D-1 to D-4, D-6 PASS; D-5: B1, B2, B3 PASS (B2 before the push). No day in common with S7.
- The two missing days: one ASIT day has no file; on one WFIP2 day the logger's record counter restarts, which the converter cannot place. The converter was not changed for S8 (S7 lost one planned day too), so both sets are built alike.
- B4 (no evaluator has run on S8), B5 (public logs hold counts only), B6 (the segment table was not opened), B7 (built after the criteria): confirmed by the director. The raw downloads and the local copy were deleted after the pushed files matched the manifest. The fetch logs were searched
  for exception names, line numbers and file counts only.
- The blinding is procedural: the branch is public. The paper says so.

## 2. Release guard
`ci/s8_guard.sh` (plan job) + `ci/s8_fetch.sh` (every job) + the loader's own refusal without `data/s8/RELEASED`. 42 checks on a throw-away repository pass (`ci/test_s8_guard.sh`, in `tests`). On the real repository the pre-registered request is refused today: "the user has not released S8".

## 3. Rehearsals (calibration data only)
- Judge on the 6000 relabelled S7 rows: mechanics PASS, the S7 ratios come back (1.208 / 1.210 / 1.118, law twin 1.088). `s8_tables.py` and `s8_rivals.py judge` run on the same rows.
- Flight path: 3 short stretches with set `s8` on a copy of the repository (relabelled calibration wind, unit-test seeds): loader, run, both exports.

## 4. Closed on paper
- Simple stop rules: Section 16 adopted. Expected at S8: E2 beats them on every other filter; on E2's own filter the 60 s wind-std rule is a tie or slightly ahead.
- Goodall-type tuner: dropped, with the reason and what it leaves unproven (20.7).
- Linear true drag: run `cdrag` ready (973 dev flights, about 1 h), waits for its name.

## 5. What is left
The user names S8. Then `ci/s8_release.json`, the request (nparts 119, about 6 h) and the judges, in the order of Section 20 item 10. One run.
