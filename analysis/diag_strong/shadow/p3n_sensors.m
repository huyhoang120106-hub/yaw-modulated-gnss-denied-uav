function [sens, Ss] = p3n_sensors(Ss, x, f, k, D, C)
%P3N_SENSORS RECORDING SHADOW of the diagnosis run rec5 (analysis/staged/env/REC5_criteria.md): calls the verbatim copy of the repo's P3N_SENSORS
%   (p3n_sensors_orig, written by DIAG_REC5 into a temporary folder) and records its 200 Hz output and the truth state at 20 Hz. The record is written,
%   never read, by the flight (CLAUDE.md rule 5). P3N_SENSORS('reset') clears it, rec = P3N_SENSORS('get') returns it. On the path only inside DIAG_REC5.
persistent M X n nx
if ischar(Ss)
    if strcmp(Ss, 'reset')
        M = zeros(18, 0);
        X = zeros(14, 0);
        n = 0;
        nx = 0;
    end
    sens = struct('M', M(:, 1:n), 'X', X(:, 1:nx));
    return;
end
[sens, Ss] = p3n_sensors_orig(Ss, x, f, k, D, C);
if k == 0
    return;
end
n = n + 1;
if n > size(M, 2)
    M = [M, NaN(18, 20000)];                    % NUMERIC: storage grows in blocks of 100 s
end
M(:, n) = [sens.k; sens.gyro(:); sens.acc(:); sens.head; full3(sens.zb, 1); full3(sens.zg, 3); full3(sens.zv, 3); full3(sens.zm, 3)];
if mod(k, 10) == 0
    nx = nx + 1;
    if nx > size(X, 2)
        X = [X, NaN(14, 2000)];
    end
    X(:, nx) = [k; x(1:13)];
end
end

function v = full3(z, m)
% the sample as a column of m numbers, NaN when there is none
v = NaN(m, 1);
if ~isempty(z)
    v = z(:);
end
end
