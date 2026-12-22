# C0d: 3D oracle bound on the v5 base, dev run - mechanics FAIL (M5), no ratio read

Run 51024195443 (GitHub Actions, commit f704934, all 39 jobs success), 834 of 834 flights, criteria `C0_criteria.md` Section 7 (committed fb23b6a before the run).
Dev segments only; nothing here goes into the paper.

## Output of `c0_eval.py --tests-green` (verbatim)
```
M0 PASS: 834 rows for 834 expected flights
M1 PASS: complete, readable, finite log, no setup override: 834 of 834; non-entries {'e2cm5': 0, 'iaer1005': 0, 'vb5': 0, 'e0p_def': 0, 'e2oi5': 0, 'e2of5': 0}
M2 PASS: one read within one GNSS period of the entry, state and wind errors at it <= 1e-06: 278 of 278 entered oracle flights
M3 PASS: O-init read no future wind on 139 of 139; O-full wrote it on every outage step on 139 of 139
M4 PASS: real flights without the oracle block 556 of 556; oracle flights labelled 278 of 278
M5 FAIL: both oracles equal e2cm5 until the entry (entry, times, first-loss error, law; strapdown base) -> ['e2oi5:92651', 'e2oi5:92652', 'e2oi5:92653', 'e2oi5:92654', 'e2oi5:92655', 'e2oi5:92657']
M6 PASS: entered share {'e2oi5': 1.0, 'e2of5': 1.0} (>= 0.95); wall <= 3600 s, tilt below the horizontal; median wall per oracle flight 159 s
M7 PASS: export rows 834 for 834 entered flights, L* finite
M8 PASS: workflow tests green on the run commit (--tests-green)
C0 dev mechanics: FAIL
no ratio is printed unless the mechanics pass
```

## Where M5 fails (read-only look at the pre-entry columns; no distance, no ratio was opened)
M5 asks that both oracles equal `e2cm5` EXACTLY until the entry. Largest difference over the 139 segments:

| column of M5 | e2oi5: segments that differ / max relative | e2of5: segments that differ / max relative |
|---|---|---|
| `law_sig` | 73 / 3.0e-14 | 64 / 3.7e-14 |
| `law_q` | 56 / 7.8e-13 | 54 / 4.8e-13 |
| `e_first` | 73 / 6.1e-12 | 67 / 5.0e-12 |
| `entered`, `t_loss`, `t_regain`, `t_entry`, `law_T`, `strap_flag` | 0 | 0 |

At least one of them differs on 73 (e2oi5) and 67 (e2of5) of 139 segments. The counters `n_law_id`, `n_law_app`, `n_loops`, `cal_n` (not in M5) are equal on every segment.

## Hypotheses (not tested, nothing changed)
1. **Round-off between runner machines (likely).** With split `pair`, the flyers of one segment fly on different GitHub machines; different processors can round the last bits differently.
   For it: the sizes (1e-14 to 1e-11), and times, counters and `law_T` equal on every segment. `GH_criteria.md` already accepted a relative 1e-9 between machines for this reason; M5 was written without it.
2. **The oracle block touches the filter before the read (unlikely).** Such a leak would not leave the difference at the last digits, and M2 / M3 show one read, after the entry. Not excluded by a test here.

## Status
STOP. The decision is the user's: put the relative 1e-9 of `GH_criteria.md` into M5 (a change after seeing M5 fail, not after seeing any ratio) and evaluate the same tables again, with no new flight.
