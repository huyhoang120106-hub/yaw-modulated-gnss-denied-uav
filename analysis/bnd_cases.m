function C = bnd_cases(b)
%BND_CASES The WP1 cases A, B, C, E (D needs the best trajectory of B: BND_CASES_D).
%   C = BND_CASES(b), b = BND_PARAMS(p). Each case:
%     name, group ('A', 'B', 'C', 'E'), mech (M1..M5, B, W1..W3, E), desc
%     traj      trajectory (BND_TRAJ: traj, heading, T_sweep, angle) and its key
%     opt       name/value changes from the baseline options (BND_OPT)
%     external  true if it uses information from outside the vehicle (W2, W3)
%     assume    assumptions beyond the baseline (text)
%     closed_loop  store the closed-loop error map (E)
d2r = pi/180;
C = struct('name', {}, 'group', {}, 'mech', {}, 'desc', {}, 'traj', {}, 'key', {}, ...
    'opt', {}, 'external', {}, 'assume', {}, 'closed_loop', {});
hov = tr('hover', 'fixed');
C(end+1) = cs('A0', 'A', 'base', 'baseline: hover, heading 0', hov, {}, false, '', false);
% A. manoeuvres and sensors
sg = tr('stopgo', 'nose');
C(end+1) = cs('M1', 'A', 'M1', 'stop-and-go North, 4 m/s, 2 m/s^2 for 2 s every 10 s', sg, {}, false, '', false);
for T = b.traj.sweep_T
    t = tr('sweep', 'fixed');
    t.T_sweep = T;
    C(end+1) = cs(sprintf('M2-%d', T), 'A', 'M2', sprintf('hover + yaw sweeps +/-180 deg at 30 deg/s for %d s', T), ...
        t, {}, false, '', false); %#ok<AGROW>
end
for a = b.traj.ex_angle
    t = tr('excursion', 'fixed');
    t.angle = a;
    C(end+1) = cs(sprintf('M3-%d', round(a/d2r)), 'A', 'M3', ...
        sprintf('hover + pitch/roll excursions +/-%d deg (+2 s, -4 s, +2 s; N then E)', round(a/d2r)), t, {}, false, '', false); %#ok<AGROW>
end
C(end+1) = cs('M4-M1', 'A', 'M4', 'M1 with barometer', sg, {'baro', true}, false, '', false);
for a = b.traj.ex_angle
    t = tr('excursion', 'fixed');
    t.angle = a;
    C(end+1) = cs(sprintf('M4-M3-%d', round(a/d2r)), 'A', 'M4', sprintf('M3 +/-%d deg with barometer', round(a/d2r)), ...
        t, {'baro', true}, false, '', false); %#ok<AGROW>
end
for cal = [false true]
    for acc = b.mag_acc_sweep
        if cal
            nm = sprintf('M5-%gdeg-cal', acc/d2r);
            ds = sprintf('hover, magnetometer heading accuracy %g deg, calibrated in the GNSS phase', acc/d2r);
            as = 'b_m constant from the GNSS phase to the outage';
        else
            nm = sprintf('M5-%gdeg', acc/d2r);
            ds = sprintf('hover, magnetometer heading accuracy %g deg, not calibrated', acc/d2r);
            as = '';
        end
        C(end+1) = cs(nm, 'A', 'M5', ds, hov, {'mag_acc', acc, 'mag_cal', cal}, false, as, false); %#ok<AGROW>
    end
end
% B. trajectory richness
for nmc = {'straight', 'circle', 'fig8', 'aggressive'}
    for hd = {'nose', 'fixed'}
        t = tr(nmc{1}, hd{1});
        C(end+1) = cs(sprintf('B-%s-%s', nmc{1}, hd{1}), 'B', 'B', b_desc(b, nmc{1}, hd{1}), t, {}, false, '', false); %#ok<AGROW>
    end
end
% C. wind prediction
C(end+1) = cs('W1', 'C', 'W1', 'hover, wind rate kept from the GNSS phase', hov, {'keep_wd', true}, false, ...
    'wind rate Gauss-Markov with the same tau_wd before and after t_loss', false);
for su = b.uplink_sigma
    C(end+1) = cs(sprintf('W2-%g', su), 'C', 'W2', sprintf('hover, ground-station wind uplink %g m/s at 1 Hz', su), ...
        hov, {'uplink', su}, true, sprintf('uplink measures the mean wind plus the gust below %g Hz', b.uplink_fc), false); %#ok<AGROW>
end
C(end+1) = cs('W3', 'C', 'W3', sprintf('hover, forecast wind-rate prior %g m/s^2', b.forecast_sigma), hov, ...
    {'wd_prior', b.forecast_sigma}, true, 'forecast error independent of the vehicle estimate', false);
% E. out-and-back
for hd = {'nose', 'fixed'}
    C(end+1) = cs(sprintf('E-outback-%s', hd{1}), 'E', 'E', sprintf('out %g s, 180 deg turn (R %g m), back; heading %s', ...
        b.traj.ob_out, b.traj.ob_R, hd{1}), tr('outback', hd{1}), {}, false, '', true); %#ok<AGROW>
    C(end+1) = cs(sprintf('E-straight-%s', hd{1}), 'E', 'E', sprintf('straight reference of the same length; heading %s', hd{1}), ...
        tr('straight', hd{1}), {}, false, '', true); %#ok<AGROW>
end
end

function t = tr(traj, heading)
t.traj = traj;
t.heading = heading;
t.T_sweep = 0;
t.angle = 0;
end

function c = cs(name, group, mech, desc, t, opt, external, assume, closed_loop)
c.name = name;
c.group = group;
c.mech = mech;
c.desc = desc;
c.traj = t;
c.key = sprintf('%s-%s-%g-%g', t.traj, t.heading, t.T_sweep, round(1e6*t.angle));
c.opt = opt;
c.external = external;
c.assume = assume;
c.closed_loop = closed_loop;
end

function s = b_desc(b, traj, heading)
switch traj
    case 'straight'
        s = sprintf('straight North at %g m/s', b.traj.V);
    case 'circle'
        s = sprintf('circle R = %g m at %g m/s', b.traj.R, b.traj.V);
    case 'fig8'
        s = sprintf('figure-eight of two R = %g m circles at %g m/s', b.traj.R, b.traj.V);
    case 'aggressive'
        s = sprintf('speed %g +/- %g m/s, course rate up to %g rad/s', b.traj.V, b.traj.aggr_dV, b.traj.aggr_rate);
end
s = sprintf('%s, heading %s', s, heading);
end
