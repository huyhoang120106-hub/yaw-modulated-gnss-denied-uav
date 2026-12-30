function L = p3_lin3(L, cmd, k, t1, xe, ref, sens, C)
%P3_LIN3 Stage B3c Lg-3D: the B1g linear filter (mixed drag, delta D1 / D2 estimated) on the 3D
%   linear model (A3_MODEL), 50 Hz blocks, in the loop from t_s.
%   L = P3_LIN3(L, 'init', k, t1, xe, ref, [], C): linearise at the reference velocity, E0-3D's
%     wind (mean + gust) and E0-3D's drag magnitude split by the B2a share; deviations from
%     E0-3D's state; prior A3_PARAMS P0 (Lg priors on delta D1, D2).
%   L = P3_LIN3(L, 'step', k, t1, xe, ref, sens, C): accumulate the 200 Hz sample sens (gyro,
%     acc, head, zb, zg); every C.n_l samples propagate and update.
%   C: base (A3_PARAMS of the nominal gust statistics), share, V_ref, rD1, rD2, n_l, em (E0-3D
%   model), mp.
switch cmd
    case 'init'
        P = C.base;
        P.v0 = ref.v;
        P.wbar = [xe(17:18); 0] + xe(19:21);
        P.wbar(3) = 0;
        Mg = diag(C.em.D2).*xe(29:31);
        P.D1 = diag(C.share.*Mg*C.V_ref);
        P.D2 = diag((1 - C.share).*Mg);
        P.sD1 = C.rD1*diag(P.D1);
        P.sD2 = C.rD2*diag(P.D2);
        L.Mpre = a3_model(P, false);
        L.Mpost = a3_model(P, true);
        L.P0 = P;
        L.R0 = L.Mpre.R0;
        L.fb0 = L.Mpre.fb0;
        L.v0 = P.v0;
        L.w0 = P.wbar;
        L.psi0 = P.psi;
        x = zeros(35, 1);
        x(1:3) = xe(1:3) - ref.p;
        x(4:6) = xe(4:6) - P.v0;
        Re = quat2rot_hamilton(xe(7:10));
        x(7:9) = vee_log(Re*L.R0.');
        x(10:12) = xe(11:13);
        x(16:18) = xe(14:16);
        x(32:34) = xe(22:24);
        x(35) = xe(25);
        X0 = P.P0;
        X0(26:28, 26:28) = diag(P.sD1.^2);
        X0(29:31, 29:31) = diag(P.sD2.^2);
        L.x = x;
        L.P = X0;
        L.on = true;
        L.acc = zeros(3, 1);
        L.gyro = zeros(3, 1);
        L.head = 0;
        L.zb = [];
        L.zg = [];
        L.cnt = 0;
        L.ref_p = ref.p;
    case 'step'
        L.acc = L.acc + sens.acc;
        L.gyro = L.gyro + sens.gyro;
        L.head = L.head + wrap(sens.head - L.psi0);
        if ~isempty(sens.zb)
            L.zb = sens.zb;
        end
        if ~isempty(sens.zg)
            L.zg = sens.zg;
        end
        L.cnt = L.cnt + 1;
        if L.cnt == C.n_l
            M = L.Mpre;
            if sens.post
                M = L.Mpost;
            end
            dtl = C.n_l*C.mp.dt;
            a = L.acc/L.cnt;
            u = L.gyro/L.cnt;
            x = M.Phi*L.x;
            x(7:9) = x(7:9) + L.R0*u*dtl;                       % gyro rate input (nominal 0)
            x(4:6) = x(4:6) + L.R0(:, 3)*(a(3) - L.fb0(3))*dtl;  % vertical specific force input
            Pc = M.Phi*L.P*M.Phi.' + M.Qd;
            H = [M.Ha; M.Hh];
            nu = [a(1:2) - L.fb0(1:2); L.head/L.cnt] - H*x;
            Rm = blkdiag(M.Ra, M.Rh);
            if ~isempty(L.zb)
                H = [H; M.Hb];
                nu = [nu; L.zb - (-ref.p(3)) - M.Hb*x];
                Rm = blkdiag(Rm, M.Rb);
            end
            if ~isempty(L.zg)
                H = [H; M.Hg];
                nu = [nu; L.zg - ref.p - M.Hg*x];
                Rm = blkdiag(Rm, M.Rg);
            end
            K = Pc*H.'/(H*Pc*H.' + Rm);
            x = x + K*nu;
            I = eye(35);
            Pc = (I - K*H)*Pc*(I - K*H).' + K*Rm*K.';
            L.x = x;
            L.P = (Pc + Pc.')/2;
            L.acc(:) = 0;
            L.gyro(:) = 0;
            L.head = 0;
            L.zb = [];
            L.zg = [];
            L.cnt = 0;
        end
        L.ref_p = ref.p;
end
end

function v = vee_log(R)
% rotation vector of R (small angles)
v = 0.5*[R(3, 2) - R(2, 3); R(1, 3) - R(3, 1); R(2, 1) - R(1, 2)];
end

function d = wrap(d)
d = mod(d + pi, 2*pi) - pi;
end
