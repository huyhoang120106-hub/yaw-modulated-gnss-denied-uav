function C = wp1bs_configs(s, u)
%WP1BS_CONFIGS IMU level x external aid of one WP1b-sourced unit.
%   C = WP1BS_CONFIGS(s, u). Main levels G0, G1, G2 (WP1BS_PARAMS):
%     none; uplink at every accuracy at r = 0; uplink at r in s.range(2:end) with
%     the IEC and the Davenport coherence; UWB ranging at every r in s.uwb_range.
%   G1 tau sensitivity (s.g1_tau_sens): none, uplink 0.2 m/s at r = 0, UWB at the
%   first range. P3 (cross-check): main levels with none, uplink 0.2 m/s at r = 0
%   and at 100 m (IEC), UWB at the first range.
%   C(i): imu (struct), imu_name, aid, uplink ([] or m/s), range [m], coh.
C = struct('imu', {}, 'imu_name', {}, 'aid', {}, 'uplink', {}, 'range', {}, 'coh', {});
cross = strcmp(u.plat, 'P3');
for g = s.imu
    C = [C, cfg(g, g.name, 'none', [], 0, '')]; %#ok<AGROW>
    if cross
        C = [C, cfg(g, g.name, 'uplink', s.w.uplink_sigma(1), 0, ''), ...
            cfg(g, g.name, 'uplink', s.w.uplink_sigma(1), 100, 'iec'), ...
            cfg(g, g.name, 'uwb', [], s.uwb_range(1), '')]; %#ok<AGROW>
        continue;
    end
    for su = s.w.uplink_sigma
        C = [C, cfg(g, g.name, 'uplink', su, 0, '')]; %#ok<AGROW>
        for r = s.range(2:end)
            for cm = s.coh_models
                C = [C, cfg(g, g.name, 'uplink', su, r, cm{1})]; %#ok<AGROW>
            end
        end
    end
    for r = s.uwb_range
        C = [C, cfg(g, g.name, 'uwb', [], r, '')]; %#ok<AGROW>
    end
end
if ~cross
    g1 = s.imu(strcmp({s.imu.name}, 'G1'));
    for tau = s.g1_tau_sens
        g = g1;
        g.bg_gm_tau = tau;
        g.bg_gm_q = 2*g.bg_gm_sig0^2/tau;
        nm = sprintf('G1-tau%g', tau);
        C = [C, cfg(g, nm, 'none', [], 0, ''), cfg(g, nm, 'uplink', s.w.uplink_sigma(1), 0, ''), ...
            cfg(g, nm, 'uwb', [], s.uwb_range(1), '')]; %#ok<AGROW>
    end
end
end

function c = cfg(g, nm, aid, su, r, coh)
c = struct('imu', g, 'imu_name', nm, 'aid', aid, 'uplink', su, 'range', r, 'coh', coh);
end
