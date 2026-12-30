function A = e2_arms()
%E2_ARMS Stage E2 (analysis/staged/err/E2_criteria.md) ablation arms, one flight each per condition.
%   Fields: name, sweep [amp rate] (empty = heading held), delay [s] after detection, duration [s]
%   (Inf = to the horizon), oracle (LOSS_RESET at t_loss: '' none, 'tilt_ba', 'wind').
P = 4*pi/(pi/4);    % [s] period of sC (+/-180 deg at 45 deg/s): 16 s
A = struct('name', {'F', 'sA', 'sB', 'sC', 'sCb', 'sCd', 'FOb', 'FOw', 'sCOb'}, ...
    'sweep', {[], [pi, pi/6], [pi/2, pi/4], [pi, pi/4], [pi, pi/4], [pi, pi/4], [], [], [pi, pi/4]}, ...
    'delay', {0, 0, 0, 0, 0, 2*P, 0, 0, 0}, ...           % NUMERIC: sCd starts 2 periods (32 s) late
    'duration', {Inf, Inf, Inf, Inf, 4*P, Inf, Inf, Inf, Inf}, ...   % NUMERIC: sCb = 4 periods (64 s), ends at psi0
    'oracle', {'', '', '', '', '', '', 'tilt_ba', 'wind', 'tilt_ba'});
% sA: PLAN.md design; sB: theory_spectral.md; sC: theory_fisher.md optimum on the grid
% (45 deg/s = PX4 MPC_YAWRAUTO_MAX default).
end
