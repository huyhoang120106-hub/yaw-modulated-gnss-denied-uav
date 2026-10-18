function y = obs_h(x, u, mdl, sensors)
%OBS_H Noise-free measurements of the PLAN.md model (double or sym).
%   y = OBS_H(x, u, mdl, sensors) stacks, in the order given by the cell
%   array sensors:
%     'gps'   position p (3)
%     'baro'  altitude -p_z (1)
%     'acc'   specific force + bias: -(T/m) e3 + f_d(v_r)/m + b_a (3)
%     'mag'   R' B (3)
%     'qnorm' q'q (1), the virtual measurement of Chen & Bai eq. (25)
q = x(7:10);
R = quat2rot_hamilton(q, mdl.normalize_q);
y = [];
for i = 1:numel(sensors)
    switch sensors{i}
        case 'gps'
            yi = x(1:3);
        case 'baro'
            yi = -x(3);
        case 'acc'
            fd = obs_drag(R, x(4:6) - x(17:19), mdl);
            yi = -(u.T/mdl.m)*[0; 0; 1] + fd/mdl.m + x(11:13);
        case 'mag'
            yi = R.'*mdl.B;
        case 'qnorm'
            yi = q.'*q;
        otherwise
            error('obs_h:sensor', 'Unknown sensor ''%s''.', sensors{i});
    end
    y = [y; yi]; %#ok<AGROW>
end
end
