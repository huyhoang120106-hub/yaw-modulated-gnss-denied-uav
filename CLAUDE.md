# yaw-modulated-gnss-denied-uav

MATLAB/Simulink simulation: yaw-modulated observability of IMU bias and wind for
quadrotor trajectory tracking under GNSS denial in turbulent wind.

## Layout and entry points

- `run_tests` runs the unit/integration tests in `tests/` (errors if any fail).
- `run_all` reproduces every result into `results/` (gitignored);
  `run_all('quick')` is a ~2 min smoke test.
- Parameters live in `src/config/default_params.m`; yaw policies in
  `src/sim/scenario_list.m`.
- Keep code runnable in GNU Octave too (no toolboxes, no string objects,
  `print` instead of `exportgraphics`, no `tiledlayout`): Octave is how the
  code is checked when MATLAB is not available.

## Running MATLAB

- Run scripts non-interactively from the repo root: `matlab -batch "script_name"`.
  `-batch` starts MATLAB without the desktop, runs the command, and exits with a
  non-zero status on error, so a failed run is visible in the shell.
- Simulink models: `matlab -batch "out = sim('model_name');"`.
- Save figures with `exportgraphics`/`saveas` instead of leaving them open;
  nothing is displayed in `-batch` mode.

## Workflow

- After a change, run the affected script with `matlab -batch` and fix any error
  before committing.
- Once it runs cleanly, commit with a descriptive message and push the current
  branch (`git push -u origin <branch>`).
