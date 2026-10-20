function [p, w] = wpc2_scenario(p, w, c2, name)
%WPC2_SCENARIO Truth scenario of a WP-C2 case: 'base' (WP-R), 'H1' (sweeps also in
%   the GNSS phase), 'H3' (GNSS phase c2.h3_factor times longer), 'F' (WP-T2: heading
%   held at psi0 during the whole GNSS phase, no figure-eight heading manoeuvre), or a
%   '+'-joined combination such as 'H1+H3'. Returns the modified p, w.
parts = strsplit(name, '+');
for i = 1:numel(parts)
    switch parts{i}
        case 'base'
        case 'H1'
            w.pre_sweep_start = p.outage.t_loss - c2.pre_sweep_periods*c2.sweep_period;
        case 'F'
            p.proto2d.traj.yaw_amp = 0;
        case 'H3'
            t_old = p.outage.t_loss;
            p.outage.t_loss = c2.h3_factor*t_old;
            p.proto2d.t_end = p.outage.t_loss + p.outage.duration;
            if isfield(w, 'pre_sweep_start')
                w.pre_sweep_start = w.pre_sweep_start + p.outage.t_loss - t_old;
            end
        otherwise
            error('wpc2_scenario:name', 'Unknown scenario part ''%s''.', parts{i});
    end
end
end
