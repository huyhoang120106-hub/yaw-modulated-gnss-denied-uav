# Neural-Fly data checks (stage NF; analysis/staged/env/NF_check.md)

Data: https://github.com/aerorobotics/neural-fly (commit 0ed5024), cloned outside this repo (not committed: the licence
requires the authors' written permission for any use beyond personal / educational use). The scripts that produced
NF_check.md's numbers are quoted in that file; inputs are the `data/training/custom_random3_baseline_*.csv` files.

Scripts (run with the venv of `experiments/ml/requirements.txt` plus `torch==2.15.0` (CPU) and `matplotlib==3.11.2`,
which the authors' `mlmodel.py` imports):
- `nf_learned_vs_physics.py <clone>`: check 5, simplified learned model (sklearn MLP), leave one condition out.
- `MPLBACKEND=Agg python -I nf_daiml_vs_physics.py <clone> 5`: check 6, the authors' DAIML (their code imported from
  the clone, their hyperparameters, epoch 200) on their held-out figure-8 test flights, 5 training seeds.
