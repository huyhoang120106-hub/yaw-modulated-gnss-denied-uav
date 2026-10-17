function y = bnd_h(x, u, m, sensors)
%BND_H Noise-free measurements of the WP1 model, stacked in the order of sensors.
%   y = BND_H(x, u, m, sensors), sensors a cell array of
%     'acc'     specific force + bias: -(T/m) e3 + f_d/m + ba (3), as OBS_H
%     'mag'     R' B + bm (3), unit field m.B
%     'baro'    -p_D (1)
%     'gnss'    p + [beta; 0] (3)
%     'uplink'  horizontal wind wm + wg (N, E), ground-station uplink (2)
I = m.I;
x = x(:);
R = quat2rot_hamilton(x(I.x.q));
y = [];
for i = 1:numel(sensors)
    switch sensors{i}
        case 'acc'
            md = m;
            md.D2 = diag(1 + x(I.x.kd))*m.D2;
            md.D1 = diag(1 + x(I.x.kd))*m.D1;
            fd = obs_drag(R, x(I.x.v) - x(I.x.wm) - x(I.x.wg), md);
            yi = -(u.T/m.m)*[0; 0; 1] + fd/m.m + x(I.x.ba);
        case 'mag'
            yi = R.'*m.B + x(I.x.bm);
        case 'baro'
            yi = -x(I.x.p(3));
        case 'gnss'
            yi = x(I.x.p) + [x(I.x.beta); 0];
        case 'uplink'
            w = x(I.x.wm) + x(I.x.wg);
            yi = w(1:2);
        otherwise
            error('bnd_h:sensor', 'Unknown sensor ''%s''.', sensors{i});
    end
    y = [y; yi]; %#ok<AGROW>
end
end
