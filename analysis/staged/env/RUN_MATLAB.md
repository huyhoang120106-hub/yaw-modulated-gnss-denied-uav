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

## 4. Stage G1 (gust intensity with the GNSS velocity; `G1_criteria.md`)

616 flights (77 cells × 8 seeds), E0 flying, GNSS phase only. Resumable: existing `results/env/g1_*.mat` files are skipped.

**Before the run**, after `git pull`:
1. Tests (must all pass):
   ```
   matlab -batch "addpath('checks'); add_project_paths; results = runtests({'tests/test_g1_stat.m', 'tests/test_wpn.m'})"
   ```
2. Data check (the same wind files as before). In MATLAB from the repository root:
   ```
   numel(dir('results/wpn_motus/motus_*_anem7.mat'))        % at least 56
   ```
   and the WFIP2 files must match (any md5 tool, e.g. `certutil -hashfile <file> MD5` on Windows):
   - `results/p2/wfip2_cal_moderate.csv`: 958dd9583dd4834c8632188d8e4cf51d
   - `results/p2/wfip2_cal_strong.csv`: a28d12741ce50e74ed6b1d7f7fa9451c

   If either differs or is missing, stop and send the hashes back.

**Flights.** With the Parallel Computing Toolbox (as ENV1c / ENV1d), inside MATLAB:
```
addpath('experiments/p2');
parpool('Processes', 8);           % or the number of cores
env_matlab_run('g1');
```
Without it, one terminal per core (N terminals, p = 1..N):
```
matlab -batch "addpath('experiments/p2'); env_matlab_run('g1', p, N)"
```

**Summary**, when all flights are done, one session:
```
matlab -batch "addpath('experiments/p2'); env_matlab_run('summaryg1')" > G1_summary_output.txt
```
Send back `G1_summary_output.txt`. Keep the `results/env/g1_*.mat` files: they are the record.

## 5. Stage E1a (gust reading of the new estimator E1g; `E1a_criteria.md`)

728 flights (91 cells × 8 seeds), E0 flying with E1g passive. About as long as G1. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m', 'tests/test_g1_stat.m'})
addpath('experiments/p2'); parpool('Processes', 8); env_matlab_run('e1a')
```
When it has finished (`numel(dir('results/env/e1a_*.mat'))` is 728):
```
diary('E1a_summary_output.txt'); env_matlab_run('summarye1a'); diary off
```
Send back `E1a_summary_output.txt`.

## 6. Stage G3 (closed loop: does E1g fly farther without GNSS?; `G3_criteria.md`)

**WITHDRAWN (2026-11-14): stop the run** (Ctrl+C in MATLAB, then `delete(gcp('nocreate'))`). The `results/env/g3_*.mat` files can be deleted; they will not be used.

1200 flights (6 cells × 4 flying estimators × 50 seeds). The khgm flights carry 6 filters and are the slowest. Expect about 3–5× the G1 run time. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m'})
addpath('experiments/p2'); parpool('Processes', 8); env_matlab_run('g3')
```
When it has finished (`numel(dir('results/env/g3_*.mat'))` is 1200):
```
diary('G3_summary_output.txt'); env_matlab_run('summaryg3'); diary off
```
Send back `G3_summary_output.txt`.

## 7. Stage G1c (E1g's gust measurement at real vibration, E1g flying; `G1c_criteria.md`)

672 flights (84 cells × 8 seeds). E1g flies, with E0 passive. About as long as G1. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m', 'tests/test_g1_stat.m'})
addpath('experiments/p2'); parpool('Processes', 8); env_matlab_run('g1c')
```
When it has finished (`numel(dir('results/env/g1c_*.mat'))` is 672):
```
diary('G1c_summary_output.txt'); env_matlab_run('summaryg1c'); diary off
```
Send back what it prints.

## 8. Stage DR (realistic drag, E1g calibrates its drag; `DR_criteria.md`)

504 flights (63 cells × 8 seeds). E1g flies. A flight is a little longer than in G1c (the calibration fit). Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g_dragfit.m', 'tests/test_e1g.m', 'tests/test_g1_stat.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('dr')
```
When it has finished (`numel(dir('results/env/dr_*.mat'))` is 504):
```
diary('DR_summary_output.txt'); env_matlab_run('summarydr'); diary off
```
Send back what it prints.

## 9. Stage G3b (fair comparison in closed loop; `G3b_criteria.md`)

**WITHDRAWN (2026-11-14): do not run.** If it was started, stop it (Ctrl+C, then `delete(gcp('nocreate'))`). Its files will not be used. See section 10.

1200 flights (6 cells × 4 flying estimators × 50 seeds). This is the longest run so far: the khgm+ flights carry 6 filters. Plan for an overnight run. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m', 'tests/test_e1g_dragfit.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('g3b')
```
When it has finished (`numel(dir('results/env/g3b_*.mat'))` is 1200):
```
diary('G3b_summary_output.txt'); env_matlab_run('summaryg3b'); diary off
```
Send back what it prints.

## 10. Stage G3c (E1g against the competitors exactly as they are; `G3c_criteria.md`)

**WITHDRAWN (2026-11-14): do not run.** See section 11 (G3d) once it is final.


1500 flights (6 cells × 5 flyers × 50 seeds). The khgm flights carry 6 filters. Plan for an overnight run. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m', 'tests/test_e1g_dragfit.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('g3c')
```
When it has finished (`numel(dir('results/env/g3c_*.mat'))` is 1500):
```
diary('G3c_summary_output.txt'); env_matlab_run('summaryg3c'); diary off
```
Send back what it prints.

## 11. Stage G3d (each competitor as its source; `G3d_criteria.md`)

1500 flights (6 cells × 5 flyers × 50 seeds). Plan for an overnight run. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m', 'tests/test_e1g_dragfit.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('g3d')
```
When it has finished (`numel(dir('results/env/g3d_*.mat'))` is 1500):
```
diary('G3d_summary_output.txt'); env_matlab_run('summaryg3d'); diary off
```
Send back what it prints.

## 12. Stage O1 (diagnosis on the G3d files, no flight; `O1_criteria.md`)

A few minutes; it only reads `results/env/g3d_*.mat`. Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('O1_output.txt'); o1_diag; diary off
```
Send back what it prints.

## 13. Stage O2 (E1h against E1g; `O2_criteria.md`)

900 flights (6 cells x 3 flyers x 50 new seeds 92201-92250), about 60 % of G3d's run time. Resumable. Keep `results/env/g3d_*.mat`.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1g.m', 'tests/test_e1h.m', 'tests/test_akf.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('o2')
```
When it has finished (`numel(dir('results/env/o2_*.mat'))` is 900):
```
diary('O2_summary_output.txt'); env_matlab_run('summaryo2'); diary off
```
Send back what it prints.

## 14. Stage OH (headroom: the drag oracle; `OH_criteria.md`)

600 flights (6 cells x 2 flyers x 50 seeds 92251-92300), about 3.5 h. Resumable. Keep `results/env/g3d_*.mat`.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1h.m', 'tests/test_e1j.m', 'tests/test_e1k.m', 'tests/test_akf.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('oh')
```
When it has finished (`numel(dir('results/env/oh_*.mat'))` is 600):
```
diary('OH_summary_output.txt'); env_matlab_run('summaryoh'); diary off
```
Send back what it prints.

## 15. Stage V3 (real coloured vibration; E1k block-rate fusion; `V3_criteria.md`)

1200 flights (6 cells x 4 flyers x 50 seeds 92301-92350), about 7 h. Run it after OH has finished. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_e1j.m', 'tests/test_e1k.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('v3')
```
When it has finished (`numel(dir('results/env/v3_*.mat'))` is 1200):
```
diary('V3_summary_output.txt'); env_matlab_run('summaryv3'); diary off
```
Send back what it prints.

## 16. Stage OHR (headroom under the real vibration; `OHR_criteria.md`)

900 flights (6 cells x 3 flyers x 50 seeds 92351-92400), about 5 h. Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('ohr')
```
When it has finished (`numel(dir('results/env/ohr_*.mat'))` is 900):
```
diary('OHR_summary_output.txt'); env_matlab_run('summaryohr'); diary off
```
Send back what it prints.

## 17. Stage G3f (E1h against the competitors, real vibration; `G3f_criteria.md`)

3000 flights (6 cells x 10 flyers x 50 seeds 92401-92450), about 17 h. Plan for an overnight run. Resumable (it can be stopped with Ctrl+C and restarted with the same command).

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; results = runtests({'tests/test_akf.m', 'tests/test_e1h.m'})
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('g3f')
```
When it has finished (`numel(dir('results/env/g3f_*.mat'))` is 3000):
```
diary('G3f_summary_output.txt'); env_matlab_run('summaryg3f'); diary off
```
Send back what it prints.

## 18. Stage SC (scouting before G3f; `SC_criteria.md`)

400 flights (4 cells x 5 flyers x 20 seeds 92451-92470), about 2-3 h. Resumable. Do NOT start G3f (section 17) yet.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('sc')
```
When it has finished (`numel(dir('results/env/sc_*.mat'))` is 400):
```
diary('SC_summary_output.txt'); env_matlab_run('summarysc'); diary off
```
Send back what it prints.

## 19. Stage CS (cluster map + safety map from existing flights; `CS_criteria.md`)

No flight. It reads the E1h flights of V3, OHR, G3f and SC. A few minutes.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('CS_output.txt'); cs_eval; diary off
```
Send back what it prints.

## 20. Stage CS2 (cluster-map class + E1h's own covariance per flight; `CS2_criteria.md`)

No flight. It reads the same E1h flights as CS (V3, OHR, G3f, SC). A few minutes.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('CS2_output.txt'); cs2_eval; diary off
```
Send back what it prints.

## 21. Stage RT (the return rule and go-or-return, 2D; `RT_criteria.md`)

**ON HOLD (2026-11-17): do not run.** CE (section 22) comes first.

**What it flies:** 1020 E1h flights (6 cells × 170 seeds, 92301–92470), each with its out-and-back return trials.
- About **6–7 h**; plan for an overnight run.
- Resumable: it can be stopped with Ctrl+C and restarted with the same command.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('rt')
```

When it has finished, `numel(dir('results/env/rt_*.mat'))` is 1020. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('RT_output.txt'); env_matlab_run('summaryrt'); diary off
```
Send back what it prints.

## 22. Stage CE (the ceiling on G3f's own flights; `CE_criteria.md`)

**What it flies:** 600 flights, the two OHR oracles × G3f's 6 cells × seeds 92401–92450.
- About **3–4 h**.
- Resumable.
- It needs G3f's files (`results/env/g3f_*.mat`), already on your machine.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('ce')
```

When it has finished, `numel(dir('results/env/ce_*.mat'))` is 600. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('CE_output.txt'); env_matlab_run('summaryce'); diary off
```
Send back what it prints.

## 23. CE check: the noise each filter used at the loss, on G3f's files (no flight, a few minutes)

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('CE_R_output.txt'); sc_summary([], 'g3f', [], @g3f_cells); diary off
```
Send back what it prints.

## 24. Stage AB (ablation of E1h on G3f's own flights; `AB_criteria.md`)

**What it flies:** 600 flights, 2 ablations × G3f's 6 cells × seeds 92401–92450.
- About **3–3.5 h**.
- Resumable.
- It needs G3f's files.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('ab')
```

When it has finished (`(Get-ChildItem E:\Q1\results\env\ab_*.mat).Count` in PowerShell is 600), run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('AB_output.txt'); env_matlab_run('summaryab'); diary off
```
Send back what it prints.

## 25. AB diagnosis: where the gust measurement helps or hurts (no flight, a few minutes)

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('AB_diag_output.txt'); ab_diag; diary off
```
Send back what it prints.

## 26. Stage RH, development (E1hr on G3f's seeds; `RH_criteria.md`)

**What it flies:** 300 flights, E1hr × G3f's 6 cells × seeds 92401–92450.
- About **2–3 h**.
- Resumable.
- It reads G3f's files for the comparison.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('rh')
```

When it has finished, `(Get-ChildItem E:\Q1\results\env\rh_*.mat).Count` in PowerShell is 300. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('RH_dev_output.txt'); env_matlab_run('summaryrh'); diary off
```
Send back what it prints. **Do not start the decision run (`rhg`) yet.**

## 27. Stage RD, development (E1hd on G3f's seeds; `RD_criteria.md`)

**What it flies:** 300 flights, E1hd × G3f's 6 cells × seeds 92401–92450.
- About **2–3 h**.
- Resumable.
- It needs the RH development files (`rh_*.mat`) and G3f's files.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('rd')
```

**If `rd_*.mat` files from the first E1hd design exist** (flown before a96e6c6; `summaryrd` then stops with "flown with the first design"), delete them first. This keeps the new ones and the infeasible ones:
```
f = dir('results/env/rd_*.mat'); n = 0;
for i = 1:numel(f), Z = load(fullfile(f(i).folder, f(i).name)); if isfield(Z.r, 'mis') && ~(isfield(Z.r.mis.S0(1).env, 'reh') && isfield(Z.r.mis.S0(1).env.reh, 'dcurve')), delete(fullfile(f(i).folder, f(i).name)); n = n + 1; end, end; n
```
When it has finished, `(Get-ChildItem E:\Q1\results\env\rd_*.mat).Count` is 300. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('RD_dev_output.txt'); env_matlab_run('summaryrd'); diary off
```
Send back what it prints. **Do not start the decision run (`rhg`) yet.**

## 28. Stage RE, development (E1he on G3f's seeds; `RE_criteria.md`)

**What it flies:** 300 flights, E1he × G3f's 6 cells × seeds 92401–92450.
- About **2 × the RD run** (each flight carries up to 24 rehearsal clones): **about 5 h**.
- Resumable.
- It needs the RD and RH development files and G3f's files.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('re')
```

When it has finished, `(Get-ChildItem E:\Q1\results\env\re_*.mat).Count` is 300. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('RE_dev_output.txt'); env_matlab_run('summaryre'); diary off
```
Send back what it prints. **Do not start the decision run (`rhg`) yet.**

## 29. Stage RD, DECISION on new seeds (block G 92501–92550; `RD_criteria.md`)

**What it flies:** 2100 flights, 7 flyers (E1hd, E1hr, E1h, IAE-R, IAE-R(s), VB, VB(s)) × 6 cells × 50 new seeds.
- About **12–15 h**.
- Resumable.
- **Fixed decision:** E1hd must win against the best competitor in all six cells at both W.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('rhg')
```

When it has finished, `(Get-ChildItem E:\Q1\results\env\rhg_*.mat).Count` is 2100. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('RD_decision_output.txt'); env_matlab_run('summaryrhg'); diary off
```
Send back what it prints.

## 30. Stage CE2 (E1hd's ceiling on G3f's seeds; `CE2_criteria.md`)

**What it flies:** 600 flights, 2 oracles × G3f's 6 cells × seeds 92401–92450.
- About **4–5 h**.
- Resumable.
- It needs the RD development files (`rd_*.mat`) and G3f's files.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('ce2')
```

When it has finished, `(Get-ChildItem E:\Q1\results\env\ce2_*.mat).Count` is 600. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('CE2_output.txt'); env_matlab_run('summaryce2'); diary off
```
Send back what it prints. The decision run (`rhg`) still waits.

## 31. Stage CE3 (is E1hd's moderate-wind gap the gust model?; `CE3_criteria.md`)

**What it flies:** 150 flights, the oracle `e1hdo_dg` × G3f's 3 moderate-wind cells × seeds 92401–92450.
- About **1.5 h**.
- Resumable.
- It needs the RD (`rd_*`) and CE2 (`ce2_*`) files.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('ce3')
```

When it has finished, `(Get-ChildItem E:\Q1\results\env\ce3_*.mat).Count` is 150. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('CE3_output.txt'); env_matlab_run('summaryce3'); diary off
```
Send back what it prints.

## 32. Stage MR (lose GNSS, return at once, re-learn until enough, re-enter; `MR_criteria.md`, revised version)

**What it flies:** 1800 flights. Six flyers (E1hd, IAE-R, IAE-R(s), VB, VB(s), E0) × 6 cells × 50 new seeds (92551–92600).
- About **15–18 h**; plan an overnight run.
- Resumable.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('mr')
```

When it has finished, `(Get-ChildItem E:\Q1\results\env\mr_*.mat).Count` is 1800. Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('MR_output.txt'); env_matlab_run('summarymr'); diary off
```
Send back what it prints.

## 33. Stage M8 (return, then a figure-eight in the GNSS zone instead of the straight leg; `M8_criteria.md`)

**Superseded before any run (2026-11-24): do not run it. The advisor's review changes the design; see section 34.**

**What it flies:** 1800 flights. The same six flyers, 6 cells and seeds (92551–92600) as MR. Each flight flies both re-learning legs (straight and figure-eight) from the same return.
- About **24–28 h** (×1.6 MR per flight); plan a long run.
- Resumable. MR's files stay: the summary checks that the straight leg reproduces them.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('m8')
```

Progress: `(Get-ChildItem E:\Q1\results\env\m8_*.mat).Count` (1800 at the end). Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('M8_output.txt'); env_matlab_run('summarym8'); diary off
```
Send back what it prints.

## 34. Stage NM, step 1 (the advisor's principle: normal mission before the loss, final pass only; `NM_criteria.md`)

**Ready (2026-11-24): the drag-fit fault is fixed (`NM_pilot.txt`, run 3).**

**Before restarting after the first start (index error): delete its files** (`delete('results/env/nm_*.mat')`): they used shorter noise draws.

**What it flies:** 900 flights. E1h, E1hd, E1hdc × 6 cells × 50 new seeds (92601–92650).
- About **8–10 h**; resumable.
- M8 (section 33) is not run. Its files, if any were started, can be deleted.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('nm')
```

Progress: `(Get-ChildItem E:\Q1\results\env\nm_*.mat).Count` (900 at the end of step 1). Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('NM_output.txt'); env_matlab_run('summarynm'); diary off
```
Send back what it prints. Step 2 (`env_matlab_run('nm2')`, the competitors and E0, 1500 flights) only after step 1 is read and agreed.

## 35. Stage OC (do the filters know their own error once GNSS is gone? `OC_criteria.md`)

**No flights.** It only reads the 2400 NM files already in `results/env` (steps 1 and 2). It takes a few minutes.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('OC_output.txt'); env_matlab_run('summaryoc'); diary off
```
Send back what it prints (it ends with `OC PASS` or `OC FAIL`).

## 36. Stage RC (room check: E1h's process noise; `RC_criteria.md`)

**What it flies:** 1500 flights. E1h with 5 process-noise settings × 6 cells × the NM seeds (92601–92650).
- About **12–15 h**; resumable.
- The files sit beside NM's (`nm_*_cle1hq*`).

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('rc')
```

Progress: `(Get-ChildItem E:\Q1\results\env\nm_*_cle1hq*.mat).Count` (1500 at the end). Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('RC_output.txt'); env_matlab_run('summaryrc'); diary off
```
Send back what it prints (it ends with `RC ROOM` or `RC NO ROOM`).

## 37. PLAN_v5 S3 (E2 in the real estimator on measured wind segments; `S3_criteria.md`)

**Only after RC (section 36) has finished and its summary was sent.** Do not `git pull` while RC runs.

**What it flies:** 1350 flights. 9 flyers (RC's best constant added) × 150 measured dev wind segments (`data/s3_segments.csv`, `data/s3_wind.mat`, about 22 MB, in the repository).
- About **20–23 h** (RC ran at about 66 flights per hour); resumable.
- Files: `results/env/s3_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat`.

Inside MATLAB, from the repository root (`E:\Q1`):
```
!git pull
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('s3')
```

Progress: `(Get-ChildItem E:\Q1\results\env\s3_*.mat).Count` (1350 at the end). Then run:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
diary('S3_output.txt'); env_matlab_run('summarys3'); diary off
```
Send back what it prints (it ends with `S3 PASS` or `S3 FAIL`).

## 38. S3's added comparison flyer e2d (E2 + E1hd's drift correction; logged only)

**Only after S3 (section 37) has finished.** The Octave pilot (seed 92651) ran the mission: entered, 4 rehearsals, drift correction applied, E2's law fitted.

**What it flies:** 150 flights, about 2–3 h. Then `git pull` and:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('s3d')
```

`env_matlab_run('summarys3')` then also prints "(E2 + drift corr.) / E2". It can be run after S3 alone, before s3d; the extra line simply appears once the s3d files exist.

## 39. Stage S3b: E2 v2, its wind law from the observed wind (`S3b_criteria.md`)

**Needs S3's files** (section 37) in `results/env/`: S3b flies only E2 v2 and reads the other flyers from S3.

**What it flies:** 150 flights (E2 v2 on S3's 150 segments), about 2.5 h. `git pull` first (no other MATLAB run going), then:
```
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('s3b')
```
Then send me the output of:
```
env_matlab_run('summarys3b')
```
It ends with `S3b PASS` or `S3b FAIL` (S3's rules G1, G2, applied to E2 v2).

## 40. Stage OB: the oracle-based performance bound (`OB_criteria.md`)

**Needs S3's files** (section 37) **and S3b's** (section 39) in `results/env/`: OB flies only the two oracles and reads E2 v2 and the competitors from them.

**What it flies:** 300 flights (O-init and O-full on S3's 150 segments), about 4.5–6 h. In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('ob')
```
It can be stopped and started again with the same command: finished flights are skipped. Then send me the output of:
```
env_matlab_run('summaryob')
```
It ends with `OB decision (OB_criteria.md): ...`.

## 41. Stage AP: export for the safe-distance predictor (`AP_criteria.md`; no flight)

**Needs S3's and S3b's files** in `results/env/`. Takes a few minutes; it can run in a second MATLAB window while OB flies (it only reads files). In MATLAB:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
env_matlab_run('apexport')
```
It prints `AP export: N rows ...` (about 1050). Send me the file `results/env/ap_features.csv` (about 1 MB); the learning runs on my side in Python (`experiments/ml/ap_predict.py`).

## 42. Stage TD: E2 v2's bad tail, fixable or not (`TD_criteria.md`; no flight)

**Needs S3's, S3b's and OB's files** in `results/env/`. Takes a minute or two. In MATLAB:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
env_matlab_run('tddiag')
```
Send me everything it prints (two tables, each ending with `TD label ...`).

## 43. Stage LH: export for the long-horizon comparison (`LH_criteria.md`; no flight)

**Needs S3's and S3b's files.** A few minutes. In MATLAB:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
env_matlab_run('lhexport')
```
Send me the file `results/env/lh_features.csv` (about 2 MB).

## 44. Stage V3: E2 v3, E2 v2 + loss smoothing (`V3_criteria.md`)

**Needs S3's and S3b's files.** 150 flights, about 2.5 h. In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('v3')
```
It can be stopped and restarted with the same command. Then send me the output of:
```
env_matlab_run('summaryv3')
```
It ends with `V3 PASS` or `V3 FAIL`.

## 45. Stage YC phase 1: E2 with the drag fixed by the YC calibration figure-eight (`YC_criteria.md`)

**Needs S3's and S3b's files.** 150 flights, about 4–5 h (the calibration takes longer). In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8); env_matlab_run('yc')
```
It can be stopped and restarted with the same command. Then:
```
env_matlab_run('summaryyc')
```
Send me what it prints and the two files `results/env/dc_drag_e2c.csv` and `results/env/lh_features.csv`.

## 46. Stage YD: why E2 YC gains little in strong wind (`YD_criteria.md`; diagnosis)

**Needs S3's, S3b's, OB's, OS's and YC's files.** 300 flights, about 7–8 h. In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8);
pctRunOnAll warning('off', 'MATLAB:nearlySingularMatrix');   % hides the solver's harmless warnings (YC)
env_matlab_run('yd')
```
Then `env_matlab_run('summaryyd')` and send me `results/env/lh_features.csv`.


## 47. Stage KS: the claimed drag uncertainty swept (`KS_criteria.md`)

**Needs YD's and YC's files** (e2cf, e2c) and the competitors'. 450 flights, about 11 h. In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
delete(gcp('nocreate')); parpool('Processes', 8);
pctRunOnAll warning('off', 'MATLAB:nearlySingularMatrix');   % hides the solver's harmless warnings (YC)
env_matlab_run('ks')
```
It can be stopped and restarted with the same command. Then `env_matlab_run('summaryks')` and send me
`results/env/lh_features.csv` (it now has a `nees60` column, for every flyer).

## 48. Stage RN: every flyer on the fixed base, then the parameter sweep (`RN_criteria.md`)

Two parts, the same command shape. The unit tests run first and stop the run if anything fails, except `test_e1g_dragfit_sm` (a known open issue of the calibration, `AUDIT_2026-12-02.md`; it must be the only name `bad` shows). In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
r = runtests('tests'); bad = {r(~[r.Passed]).Name}
assert(all(startsWith(bad, 'test_e1g_dragfit_sm')), 'unit tests failed: send me the output');
delete(gcp('nocreate')); parpool('Processes', 8);
pctRunOnAll warning('off', 'MATLAB:nearlySingularMatrix');
env_matlab_run('rn')          % main: 4200 flights (revision 3: + e2cm, e2c60, e2cm20; revision 4: + e0cm; revision 5: + the competitors and e2o on our path, rnw_*; revision 7: + 4 competitors with memory x 0.5 / x 2, rnt05_* / rnt2_*); revision 8: 4 loops for every flyer, new prefixes r4*, the rn_* files are not used; revision 10 / 11: + every competitor and e0cm at PX4's wind q 0.05, r4q_* / r4qw_*; e2k1, e2k8, e2bc, e2cm20 no longer flown: all 5250, about 80 h
env_matlab_run('summaryrn')
env_matlab_run('rns')         % sweep: 1800 flights (ours = e2cm since revision 3), about 27 h
env_matlab_run('summaryrns')
```
Each `env_matlab_run` line can be stopped and restarted with the same command (finished flights are skipped). Send me
`results/env/lh_features_rn.csv`, `lh_features_rnw.csv`, `lh_features_rnt05.csv`, `lh_features_rnt2.csv`, `lh_features_rnq.csv` and `lh_features_rnqw.csv` after the main part, and `lh_features_rn005.csv … lh_features_rn250.csv` after the sweep.

## 49. Stage CF: the calibration's own data, then the re-fits (`CF_criteria.md`) — run BEFORE §48

E2 YC (e2c) and the set-1 % reference (e2k1) on the 150 dev segments; 300 flights, about 4.5 h. These are RN's own
flights (prefix `rn_`), so §48 later skips them. In MATLAB, no other run going:
```
system('git pull');
addpath('checks'); add_project_paths; addpath('experiments/p2');
r = runtests('tests'); bad = {r(~[r.Passed]).Name}
assert(all(startsWith(bad, 'test_e1g_dragfit_sm')) && ~any(contains(bad, '_cf')), 'unit tests failed: send me the output');
delete(gcp('nocreate')); parpool('Processes', 8);
pctRunOnAll warning('off', 'MATLAB:nearlySingularMatrix');
env_matlab_run('cf')          % 300 flights
env_matlab_run('summarycf')   % results/env/cf_dump.mat
env_matlab_run('cfrefit')     % results/env/cf_refit.csv (re-fits, no flight; about 1 h)
```
Send me `results/env/cf_refit.csv` (and `cf_dump.mat` if it is under 25 MB).
