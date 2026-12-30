function out = v2_test_helper(what, varargin)
%V2_TEST_HELPER Helpers of TEST_E3X_V2 (E2 v2 base): script tests have no local functions, so they are here.
%   F = V2_TEST_HELPER('oldstep', F, sens): the e3x / akf3 branch of P3N_FLYER_STEP exactly as it was at fa10574 (before the velocity
%   fusion was added), written out with the frozen step functions; the reference the old flyers must still equal bit for bit.
%   sens = V2_TEST_HELPER('sens', k, dt, g, ge, zg, zv): a synthetic sensor sample (TEST ONLY values).
switch what
    case 'oldstep'
        [F, sens] = varargin{:};
        if ~isempty(F.post)
            [F.post, F.em] = e3g_pre(F.post, sens.acc, F.em);
        end
        if strcmp(F.kind, 'akf3')
            [F.x, F.P, F.A, F.info] = akf3_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em, F.A);
        else
            [F.x, F.P, F.info] = e3x_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em);
        end
        [~, ~, F.om] = e3x_dyn(F.x, sens.gyro, sens.acc, F.em);
        if ~isempty(F.post)
            ge = F.em.gnss_every;
            if mod(sens.k, ge) == 0
                if isempty(sens.zg)
                    if isinf(F.kl)
                        F.kl = sens.k;
                    end
                else
                    F.kl = Inf;
                end
            end
            zv = NaN(3, 1);
            if ~isempty(sens.zv)
                zv = sens.zv(:);
            end
            [F.post, F.em] = e3g_post(F.post, F.x, sens.acc, zv, sens.k, F.kl, ge, F.em.dt, F.em);
            if F.post.cal_new
                F.post.cal_new = false;
                [F.x, F.P, F.em] = e3g_cal_apply(F.x, F.P, F.em, F.post.cal);
            end
        end
        F.k = F.k + 1;
        out = F;
    case 'sens'
        [k, dt, g, ge, zg, zv] = varargin{:};
        out = struct('t', k*dt, 'k', k, 'gyro', [0.01; -0.02; 0.005], 'acc', [0.2; -0.1; -g], 'head', 0.01, 'zb', [], 'zg', [], 'zv', []);
        if mod(k, ge) == 0
            out.zg = zg;
            out.zv = zv;
        end
        if mod(k, 2*ge) == 0
            out.zb = 0;
        end
    otherwise
        error('v2_test_helper:what', 'unknown helper %s', what);
end
end
