function ests = wps_ests(names, qc)
%WPS_ESTS Estimators of a WP-S run (WPS_SIMULATE), E0 first.
%   ests = WPS_ESTS(names, qc), names from 'E0' (c estimated, no tilt noise: the
%   in-loop E0), 'E0on' (E0 with the 3-axis magnetometer), 'A1' (c held, tilt noise
%   PSD qc r^2: WPC2_PARAMS c.qc of the level), 'A1on' (A1 with the 3-axis
%   magnetometer). names{1} must be 'E0'.
if ~strcmp(names{1}, 'E0')
    error('wps_ests:first', 'The first estimator flies the vehicle and must be E0.');
end
ests = struct('name', {}, 'qc', {}, 'mag3', {}, 'hold_c', {});
for i = 1:numel(names)
    switch names{i}
        case 'E0'
            e = struct('name', 'E0', 'qc', 0, 'mag3', false, 'hold_c', false);
        case 'E0on'
            e = struct('name', 'E0on', 'qc', 0, 'mag3', true, 'hold_c', false);
        case 'A1'
            e = struct('name', 'A1', 'qc', qc, 'mag3', false, 'hold_c', true);
        case 'A1on'
            e = struct('name', 'A1on', 'qc', qc, 'mag3', true, 'hold_c', true);
        otherwise
            error('wps_ests:name', 'Unknown estimator ''%s''.', names{i});
    end
    ests(end + 1) = e; %#ok<AGROW>
end
end
