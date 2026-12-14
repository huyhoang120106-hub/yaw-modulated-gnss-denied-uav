function [b, p, g] = obsp_params()
%OBSP_PARAMS Settings of stage OBS-P (analysis/staged/env/OBSP_criteria.md): posterior CRB of the
%   horizontal position over the ENV branch (straight North, 5 m/s, heading held, 300 s after the
%   loss) for the truth model, against the ENV-G flights of E0, kdall and khgm.
%   [b, p, g] = OBSP_PARAMS(): b, p as OBSK_PARAMS (ENV platform and pre-loss path), with the
%   branch length; g = the cells and the grid.
[b, p, gk] = obsk_params();
b.T_end = 300;                      % [s] SOURCE: ENV branch length (ENVG_CELLS H = 300 s)
g.L = gk.L;
g.t_loss = gk.t_loss;               % [s] SOURCE: ENV t_loss ~ U(120, 600): ends and middle (as OBS-K)
g.w_dir = gk.w_dir;                 % [rad] SOURCE: ENV wind direction uniform per seed; 8 directions (as OBS-K)
g.dwdt = gk.dwdt;                   % [m/s^2] RANGE: 1e-4 constant mean (ENV synthetic truth, primary), 0.01 drifting (as OBS-K)
g.dwdt_primary = gk.dwdt_primary;   % [m/s^2] CHECK: primary
g.T_exc = gk.T_exc;                 % [s] not used (S0 only: no excitation)
% cells: name, mean wind speed [m/s], sigma_u [m/s] (ENV_RUN syn, synthetic winds)
g.cells = struct('name', {'calm', 'steady5', 'dry05', 'dry10'}, 'w', {0, 5, 2, 2}, 'sigma', {0, 0, 0.5, 1.0});
g.t_out = 0:1:300;                  % [s] NUMERIC: readings after the loss, 1 Hz (as the ENV log)
g.eps50 = 50;                       % [m] CHECK: T50 deviation (as ENV-G)
% ENV-G per-cell medians (ENVG_summary_output.txt, committed in 4e69234), E0 / kdall / khgm
g.emp.names = {'E0', 'kdall', 'khgm'};
g.emp.calm = struct('T50', [300 300 265], 'e300', [29 20 61]);       % CHECK: ENV-G output
g.emp.steady5 = struct('T50', [208 300 201], 'e300', [77 21 73]);    % CHECK: ENV-G output
g.emp.dry05 = struct('T50', [61 127 76], 'e300', [368 140 216]);     % CHECK: ENV-G output
g.emp.dry10 = struct('T50', [46 49 62], 'e300', [790 126 317]);      % CHECK: ENV-G output
g.emp.vk05 = struct('T50', [43 93 66], 'e300', [627 343 253]);       % CHECK: ENV-G output (against the dry05 bound, reported only)
end
