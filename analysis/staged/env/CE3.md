# CE3 result: is E1hd's moderate-wind gap the gust model? (diagnosis)

- Criteria: `CE3_criteria.md`.
- Output: `CE3_output.txt`.

## Findings

**1. The gust model is not the problem.**
- The true gust model (fitted to the truth wind) adds 0–3 % over the drag oracle in every moderate-wind cell and W (dg / d 1.00–1.03, CI upper bounds 1.05–1.15).
- E1hd's own gust measurement is as good as the truth's for this purpose.

**2. With both models right (true drag and true gust model), E1hd would gain only 0–10 %** (dg / E1hd 1.00–1.10, no CI above 1.15). That is all a perfect model identification could still give.

**3. The rest of the gap is the state at the loss.**
- Ceiling / true gust model is 1.06–1.22.
- Its CI lower bound is above 1 in moderate wind at low vibration (both W) and at high vibration (W 50), but nowhere above 1.15. The fixed labels are therefore NEITHER.
- This part is what the oracle **knows** at the loss: the truth's mean wind, accelerometer bias and tilt. On a straight leg the filter cannot separate these from each other (OHR), so no passive estimator can have them.

## Conclusion

**E1hd is at its practical ceiling in moderate wind**, within about 0–10 % of what perfect models would give. What separates it from the oracle ceiling is information that cannot be had at the loss without an excitation manoeuvre, and the user dropped the yaw manoeuvre (SYNTHESIS R0–C3 tested it negative).

Together with CE2 (light wind: at or near the ceiling), **E1hd has no fixable gap left that this diagnosis can find.**

## Next

The decision run on new seeds (block G, `RD_criteria.md`, RUN_MATLAB section 29).

**Expected, not a rule:** wins in light wind at every vibration and in moderate wind at high vibration. In moderate wind at low and mid vibration, ahead by 3–11 %. There the reachable margin over the competitors is small: with perfect models it would still be only 1.15–1.22 at low vibration.
