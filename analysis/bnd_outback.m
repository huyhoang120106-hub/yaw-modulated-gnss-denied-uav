function ob = bnd_outback(res, b)
%BND_OUTBACK E: how much of the position error from the t_loss errors cancels on an out-and-back.
%   ob = BND_OUTBACK(res, b), res from BND_RUN (cases E-outback-<h> and
%   E-straight-<h>, h = nose, fixed). With the closed-loop error map M of the
%   consistent filter (BND_PCRB, decision variant) from t_loss to the end of the
%   out-and-back (BND_OUTBACK_TIME), the horizontal position error caused by
%   the error group g at t_loss has the covariance M_pg P_gg M_pg' (P the
%   covariance at t_loss after the reset). For each group, the RMS of that error
%   on the out-and-back and on the straight flight of the same length, and the
%   share that cancels, 1 - RMS_outback/RMS_straight (negative: it grows).
%   Groups: tilt (tilt_N, tilt_E), accelerometer bias, yaw, velocity, mean wind,
%   wind rate, drag scale, gyro bias, magnetometer error, and all (the full P,
%   cross terms included).
I = bnd_index();
names = cellfun(@(e) e.name, res.cases, 'UniformOutput', false);
grp = {'tilt', I.e.th(1:2); 'ba', I.e.ba; 'yaw', I.e.th(3); 'v', I.e.v; 'wm', I.e.wm; ...
    'wd', I.e.wd; 'kd', I.e.kd; 'bg', I.e.bg; 'bm', I.e.bm; 'all', 1:I.ne};
ob = struct('heading', {}, 'group', {}, 'rms_outback', {}, 'rms_straight', {}, 'cancel', {}, 'T', {});
for hd = {'nose', 'fixed'}
    io = find(strcmp(names, ['E-outback-' hd{1}]), 1);
    is = find(strcmp(names, ['E-straight-' hd{1}]), 1);
    if isempty(io) || isempty(is)
        continue;
    end
    eo = res.cases{io};
    es = res.cases{is};
    r.heading = hd{1};
    r.group = grp(:, 1).';
    r.rms_outback = zeros(1, size(grp, 1));
    r.rms_straight = zeros(1, size(grp, 1));
    for g = 1:size(grp, 1)
        r.rms_outback(g) = contrib(eo, grp{g, 2}, I);
        r.rms_straight(g) = contrib(es, grp{g, 2}, I);
    end
    r.cancel = 1 - r.rms_outback./r.rms_straight;
    r.T = bnd_outback_time(b);
    ob(end+1) = r; %#ok<AGROW>
end
end

function x = contrib(e, g, I)
Mp = e.M_end(I.e.p(1:2), g);
x = sqrt(trace(Mp*e.P_loss(g, g)*Mp.'));
end
