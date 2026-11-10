# Running the ENV stages in MATLAB R2022b

No toolbox beyond base MATLAB is needed. The Parallel Computing Toolbox is used when present (parfor).

## 1. Code and data

1. Get the code:
   ```
   git clone https://github.com/huyhoang120106-hub/yaw-modulated-gnss-denied-uav
   git checkout claude/modest-euler-f9qmgh
   ```
2. Get the wind data. `results/` is not in git. Unpack `env_wind_data.tar` in the repository root. It holds:
   - `results/wpn_motus/motus_<day>_anem7.mat`: MoTUS 20 Hz caches of the 56 calibration/dev days of `data/motus_days.csv`;
   - `results/p2/wfip2_cal_moderate.csv` and `results/p2/wfip2_cal_strong.csv`.
3. Alternative to the tarball: `python3 experiments/p1/motus_fetch.py results/wpn_motus 7`.
   - It downloads from Zenodo, about 7 GB, and needs `py7zr`.
   - The WFIP2 CSVs still come from the tarball.

## 2. Run (from the repository root)

With the Parallel Computing Toolbox, one session:
```
matlab -batch "addpath('experiments/p2'); env_matlab_run('all')"
```
Order: ENV0a flights → `check_env0a` → ENV0b training flights → networks → check flights → `check_env0b` → ENV1 (2350 flights) → `env1_summary`.
A FAIL stops the run with an error. Nothing after a failed gate runs.

Without the toolbox, use one MATLAB session per core, N sessions. Run each step in all sessions (p = 1..N), wait until all have finished, then go to the next step:
```
matlab -batch "addpath('experiments/p2'); env_matlab_run('env0a', p, N)"    % all p, then in one session:
matlab -batch "addpath('checks'); add_project_paths; check_env0a"
matlab -batch "addpath('experiments/p2'); env_matlab_run('env0b', p, N)"    % all p (training flights), then one session:
matlab -batch "addpath('experiments/p2'); env_matlab_run('env0b')"          % networks, check flights, check_env0b
matlab -batch "addpath('experiments/p2'); env_matlab_run('env1', p, N)"     % all p
matlab -batch "addpath('experiments/p2'); env_matlab_run('summary')"
```

Notes:
- Every flight stage is resumable: existing files in `results/env/` are skipped.
- Outputs:
  - `results/env/env0a_*.mat`, `nntrain_*.mat`, `nn_base.mat`, `nn_sh08.mat`, `env0b_*.mat`, `env1_*.mat`;
  - `results/env/env1_tables.md`;
  - `results/env/env1_summary.mat`;
  - `results/env/fig/env1_e_of_d.png`.
- Send back the console logs of the checks, `env1_tables.md`, `env1_summary.mat` and the figure.
  Keep the `.mat` flight files: they are the record.

## 3. Later dev stages (inside MATLAB, from the repository root, after `git pull`)

```
addpath('experiments/p2');
c = parcluster('Processes'); c.NumWorkers = 8; saveProfile(c); parpool(c, 8);   % or parpool('Processes', 4)
env_matlab_run('env1c');        % ENV1c: 1200 (cell, seed) pairs, resumable
env_matlab_run('summary1c');    % prints the A and B verdicts
```
Send back the two verdict lines, `results/env/env1c_tables.md` and `results/env/env1c_summary.mat`.
Same pattern for ENV1b (`'env1b'`, `'summary1b'`).
