# yaw-modulated-gnss-denied-uav
MATLAB/Simulink simulation: yaw-modulated observability of IMU bias and wind for quadrotor trajectory tracking under GNSS denial in turbulent wind

## Run

```
matlab -batch "run_tests"        % tests
matlab -batch "run_all"          % all simulations, Monte Carlo, figures -> results/
matlab -batch "run_all('quick')" % short smoke test
```

GNU Octave works too: `octave --no-gui --eval "run_all('quick')"`.
