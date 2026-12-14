% E3V3_CHECKS Script helper of TEST_E3G_V3: the named check chk (REF, FIX, SMP, LAWE, RMK, NOISE, LAW) on the planted data of the test's preamble.
%   Run by the sections of the test on the real files, and again by section BUG on files with a planted bug (the check named for the bug
%   must then error). Reads the preamble's variables; sets fpost-related variables itself.
fpost = @e3g_post;
gt = gv3;                                       % the v3 settings with the tight fixed point (isolates the fixed point's accuracy)
gt.v3_tol = 1e-10;
gt.v3_iter = 40;
switch chk
    case 'REF'
        % a flyer without the flag, or with it false, is bit-identical to the v2 base (the fixture is E3G_POST at bc4bb72), samples, law update, remake
        for ig = 1:2
            gd = gv2;
            if ig == 2
                gd.e2_v3 = false;               % the field present but off, with the other v3 settings present: a branch that ignored the flag would run v3 and differ
                gd.v3_iter = gv3.v3_iter;
                gd.v3_tol = gv3.v3_tol;
                gd.v3_wratio = gv3.v3_wratio;
            end
            for variant = 0:1
                for do_remake = [false true]
                    emd = em_old;
                    emu = em;
                    fpost = @e3g_post;
                    e3v3_drive;
                    El = E;
                    eml = emo;
                    fpost = @e3g_post_ref_v2;
                    e3v3_drive;
                    assert(isequaln(El, E) && isequaln(eml, emo), 'REF: the flag-off E3G_POST differs from the v2 reference (ig %d variant %d remake %d)', ig, variant, do_remake);
                    assert(numel(E.e2_t) == nsmp && ~isempty(E.e2_law), 'REF: the reference run made no law');
                end
            end
        end
    case 'FIX'
        e1 = 0;
        e2 = 0;
        for i = 1:nsmp
            [va, vbz, wh, info] = e3_vbz_fixed(Fm(:, i) - ba_hat, Ug(:, i), Rs(:, :, i), em.dm, em.m, ones(3, 1), gt);
            vt = Rs(:, :, i).'*(Ug(:, i) - [Wt(:, i); 0]);
            assert(info.conv, 'FIX: the tight fixed point did not converge (sample %d, %d rounds)', i, info.nit);
            e1 = max(e1, max(abs(wh - Wt(:, i))));
            e2 = max(e2, abs(vbz - vt(3)));
        end
        fprintf('test_e3g_v3 FIX: tight fixed point, max |wh - planted| %.2e, max |vbz - planted| %.2e\n', e1, e2);
        assert(e1 <= 1e-6 && e2 <= 1e-6, 'FIX: the fixed point does not recover the planted wind (%.2e, %.2e)', e1, e2);
        ed = 0;
        nit = zeros(1, nsmp);
        for i = 1:nsmp
            [~, ~, wh, info] = e3_vbz_fixed(Fm(:, i) - ba_hat, Ug(:, i), Rs(:, :, i), em.dm, em.m, ones(3, 1), gv3);
            ed = max(ed, max(abs(wh - Wt(:, i))));
            nit(i) = info.nit;
        end
        fprintf('test_e3g_v3 FIX: the flyer''s setting (%d rounds, tol %.0e): max |wh - planted| %.2e, rounds used mean %.2f max %d\n', gv3.v3_iter, gv3.v3_tol, ed, mean(nit), max(nit));
        assert(max(nit) <= gv3.v3_iter && ed <= 0.1, 'FIX: the flyer''s fixed point is off (%.2e)', ed);      % CHECK: 0.1 m/s = 2.3 x the 4.3e-2 seen on these 60 samples, a quarter of the 0.2-0.7 m/s v2 error
    case 'SMP'
        % the v3 sample never reads the filter's wind states: two runs that differ only in them give the same samples; the v2 path does read them
        variant = 0; do_remake = false; gd = gt; emd = em; emu = em;
        e3v3_drive;
        EA = E;
        variant = 1;
        e3v3_drive;
        EB = E;
        assert(numel(EA.e2_t) == nsmp, 'SMP: %d samples, want %d', numel(EA.e2_t), nsmp);
        assert(isequal(EA.e2_W, EB.e2_W) && isequal(EA.e2_Z, EB.e2_Z), 'SMP: the v3 sample depends on the filter''s wind states (max %.2e)', max(abs(EA.e2_W(:) - EB.e2_W(:))));
        es = max(max(abs(EA.e2_W - Wt)));
        fprintf('test_e3g_v3 SMP: v3 samples equal for two planted filter wind states, max |sample - planted wind| %.2e\n', es);
        assert(es <= 1e-6, 'SMP: the v3 samples are not the planted wind (%.2e)', es);
        tt = squeeze(Rs(1, 3, :)).^2 + squeeze(Rs(2, 3, :)).^2;
        assert(max(abs(EA.e2_tt(:) - tt(:))) <= 1e-12, 'SMP: the stored tilt factor is not R(1,3)^2 + R(2,3)^2');
        gp = gt;
        gp.e2_v3 = false;                       % the same planted data on the v2 path (this check must see the leak, or the plant is no test)
        gd = gp; variant = 0;
        e3v3_drive;
        E2a = E;
        variant = 1;
        e3v3_drive;
        E2b = E;
        dv2 = max(abs(E2a.e2_W(:) - E2b.e2_W(:)));
        fprintf('test_e3g_v3 SMP: the v2 path differs by %.2e m/s between the two planted states (the planted state reaches it)\n', dv2);
        assert(dv2 > 1e-3, 'SMP: the planted wind states do not reach the v2 sample, the plant proves nothing');
    case 'LAWE'
        % the law update of v3 is E2_WIND_LAW_V3 on the stored samples with the known noise of the stored tilt and sigma_h = the build value before the first
        % law, then the current law's sigma (e2_apply false, as e0cm3, so em keeps the build value and the two cannot be mistaken)
        variant = 0; do_remake = false; gl = gt; emd = em; emu = em;
        gl.T_min = 429;                         % TEST ONLY: no update during the samples (t <= 160 s), the first one at k_now
        gl.e2_apply = false;
        gd = gl;
        e3v3_drive;
        assert(~isempty(E.e2_law) && E.n_id == 1, 'LAWE: want exactly one law update, got %d', E.n_id);
        rw = e2_v3_noise(E.e2_tt, max(em.sig_h, gl.sig_floor), gl.v3_wratio);
        l3 = e2_wind_law_v3(E.e2_t, E.e2_W, gl, rw);
        l2 = e2_wind_law(E.e2_t, E.e2_W, gl);
        fprintf('test_e3g_v3 LAWE: first law (build sigma_h %.2f) sig %.4f T %.2f q %.4f sn %.4f; v2 law on the same samples sig %.4f T %.2f q %.4f sn %.4f\n', ...
            em.sig_h, E.e2_law.sig, E.e2_law.T, E.e2_law.q, E.e2_law.sn, l2.sig, l2.T, l2.q, l2.sn);
        assert(isequal(E.e2_law, l3) && isequal(E.v3_rw, rw), 'LAWE: the first law is not E2_WIND_LAW_V3 with the known noise of the stored tilt and the build sigma');
        assert(~isequal(l3, l2), 'LAWE: the known noise changed nothing, the planted tilt proves nothing');
        law1 = E.e2_law;
        k2 = k_now + round((gl.T_upd + 1)/dt);
        assert(mod(k2 - ge/2 + 1, ge) ~= 0);
        [E, ~] = e3g_post(E, xi, zeros(3, 1), NaN(3, 1), k2, Inf, ge, dt, emo);
        assert(E.n_id == 2, 'LAWE: the second update did not run');
        rw2 = e2_v3_noise(E.e2_tt, max(law1.sig, gl.sig_floor), gl.v3_wratio);
        assert(isequal(E.v3_rw, rw2) && isequal(E.e2_law, e2_wind_law_v3(E.e2_t, E.e2_W, gl, rw2)), 'LAWE: the second law does not use the first law''s sigma for the known noise');
        assert(abs(max(rw2) - max(rw)) > 1e-6, 'LAWE: the two sigmas are not told apart');
    case 'SHAPE'
        % shaped known noise (director 2026-12-14): Dk(tau) = mean (r_i + r_j)/4 (1 - exp(-tau/T_w)); T_w = L_w / max(V, Vmin), V = the mean airspeed
        % magnitude |[va; vbz]| of the samples KEPT in the fit window (sensors only)
        tl2 = 0:299;
        r0 = 0.05*ones(1, 300);
        W2 = zeros(2, 300);
        gs = gv3;
        gs.v3_Tw = 5;
        [~, inf1] = e2_wind_law_v3(tl2, W2 + 0.1*sin(tl2/7).*[1; 1], gs, r0);
        want = r0(1)/2*(1 - exp(-inf1.tau/5));
        assert(max(abs(inf1.Dk - want)) <= 1e-12, 'SHAPE: Dk is not r/2 (1 - exp(-tau/T_w))');
        gw = gv3;
        [~, inf2] = e2_wind_law_v3(tl2, W2 + 0.1*sin(tl2/7).*[1; 1], gw, r0);
        assert(max(abs(inf2.Dk - r0(1)/2)) <= 1e-12, 'SHAPE: the white Dk is not r/2');
        variant = 0; do_remake = false; emd = em; emu = em;
        gl = gt;
        gl.T_min = 429;
        gl.e2_apply = false;
        gl.v3_shape = true;
        gl.v3_Lw = p3.wind.altitude;
        gl.v3_Vmin = 2;
        gl.e2_win = 430 - 130;                  % TEST ONLY: the fit window keeps only the samples at 130 s or later
        gd = gl;
        e3v3_drive;
        kept = E.e2_t >= 130 - 1e-9;
        assert(numel(E.e2_t) < nsmp && numel(E.e2_t) > 10, 'SHAPE: the window did not cut the samples');
        isel = find((100 + (1:nsmp)) >= 130 - 0.5);
        isel = isel(end - numel(E.e2_t) + 1:end);
        Vw = zeros(1, numel(isel));
        for q = 1:numel(isel)
            vt = Rs(:, :, isel(q)).'*(Ug(:, isel(q)) - [Wt(:, isel(q)); 0]);
            Vw(q) = norm(vt);
        end
        Vall = zeros(1, nsmp);
        for q = 1:nsmp
            vt = Rs(:, :, q).'*(Ug(:, q) - [Wt(:, q); 0]);
            Vall(q) = norm(vt);
        end
        fprintf('test_e3g_v3 SHAPE: V of the window %.3f m/s (%d samples), V of all %.3f, T_w %.3f s\n', mean(Vw), numel(Vw), mean(Vall), E.v3_Tw);
        assert(abs(mean(Vw) - mean(Vall)) > 0.01, 'SHAPE: the window mean equals the all-sample mean, no test of the window');
        assert(abs(E.v3_Tw - gl.v3_Lw/max(mean(Vw), 2)) <= 1e-6, 'SHAPE: T_w is not L_w / the window mean of the planted airspeed (%.4f)', E.v3_Tw);
        gk = gl;
        gk.v3_Tw = E.v3_Tw;
        assert(isequal(E.e2_law, e2_wind_law_v3(E.e2_t, E.e2_W, gk, E.v3_rw)), 'SHAPE: the law is not the shaped fit');
        % the floor
        gf = gl;
        gf.v3_Vmin = 1e3;
        gd = gf;
        e3v3_drive;
        assert(abs(E.v3_Tw - gl.v3_Lw/1e3) <= 1e-12, 'SHAPE: the airspeed floor does not act');
    case 'RMK'
        % the re-made samples of v3 come from the sensor-only fixed point with the CALIBRATED model and the bias estimate
        variant = 1; do_remake = true; gd = gt; emd = em_old; emu = em;
        e3v3_drive;
        er = max(max(abs(E.e2_W - Wt)));
        vz = zeros(1, nsmp);
        for i = 1:nsmp
            vt = Rs(:, :, i).'*(Ug(:, i) - [Wt(:, i); 0]);
            vz(i) = vt(3);
        end
        ez = max(abs(E.e2_Z - vz));
        vn = zeros(1, nsmp);
        for i = 1:nsmp
            vt = Rs(:, :, i).'*(Ug(:, i) - [Wt(:, i); 0]);
            vn(i) = norm(vt);
        end
        assert(max(abs(E.e2_V - vn)) <= 1e-6, 'RMK: the re-made airspeed magnitudes are not the planted ones (%.2e)', max(abs(E.e2_V - vn)));
        fprintf('test_e3g_v3 RMK: after the re-make max |sample - planted wind| %.2e, max |vbz - planted| %.2e, e2_remake %d\n', er, ez, E.e2_remake);
        assert(~E.e2_remake && er <= 1e-6 && ez <= 1e-6, 'RMK: the v3 re-make is not the fixed point with the calibrated model (%.2e, %.2e)', er, ez);
    case 'NOISE'
        % the known variance: tilt factor times (ratio sigma_h)^2; the ratio is the MIL-F-8785C low-altitude sigma_w / sigma_u at the flight altitude
        tt = [0 0.01 0.1 0.25];
        rw = e2_v3_noise(tt, 0.8, 0.5);
        assert(max(abs(rw - tt*0.16)) <= 1e-15, 'NOISE: r_w is not tilt * (ratio sigma_h)^2');
        h_ft = p3.wind.altitude/p.wind.mil.ft;
        rat = (p.wind.mil.a + p.wind.mil.b*h_ft)^p.wind.mil.e_s;
        assert(abs(gv3.v3_wratio - rat) <= 1e-12 && abs(rat - 0.556) <= 1e-3, 'NOISE: the ratio is not the MIL-F-8785C value at the flight altitude (%.4f)', rat);
    case 'LAW'
        % E2_WIND_LAW_V3 with zero known noise is E2_WIND_LAW; with the known coloured noise of the leaked vertical wind it is closer to the clean law
        glaw = gv3;
        for is = 1:nl
            assert(isequal(e2_wind_law_v3(tl, Wl{is}, glaw, zeros(1, numel(tl))), e2_wind_law(tl, Wl{is}, glaw)), 'LAW: rw = 0 differs from E2_WIND_LAW');
        end
        eo = zeros(1, nl);
        en = zeros(1, nl);
        ew = zeros(1, nl);
        for is = 1:nl
            l0 = e2_wind_law(tl, Wc{is}, glaw);
            er = @(l) abs(l.sig - l0.sig)/l0.sig + abs(log(l.T/l0.T)) + abs(l.q - l0.q)/l0.sig;
            eo(is) = er(e2_wind_law(tl, Wl{is}, glaw));
            gk = glaw;
            gk.v3_Tw = Tw_l;
            en(is) = er(e2_wind_law_v3(tl, Wl{is}, gk, rl{is}));
            ew(is) = er(e2_wind_law_v3(tl, Wl{is}, glaw, rl{is}));
        end
        fprintf('test_e3g_v3 LAW: mean error of (sig, T, q) against the clean-wind fit over %d series: old fit %.3f, known coloured noise %.3f (better in %d), known WHITE floor %.3f (better in %d)\n', ...
            nl, mean(eo), mean(en), sum(en < eo), mean(ew), sum(ew < eo));
        assert(mean(en) < mean(eo) && sum(en < eo) >= 0.7*nl, 'LAW: the known-noise fit is not closer than the old fit');
    otherwise
        error('e3v3_checks:chk', 'unknown check %s', chk);
end
