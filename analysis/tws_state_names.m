function names = tws_state_names(wind_model)
%TWS_STATE_NAMES Labels of the TWS states: OBS_STATE_NAMES, plus the wind
%   rate wd (N, E, D) for wind_model 'ramp'.
names = obs_state_names();
if strcmp(wind_model, 'ramp')
    names = [names, {'wd_N', 'wd_E', 'wd_D'}];
end
end
