function cal = fem_fit(U, PSI, A, ra, g)
% Prototype: filter-error-method drag calibration. States [w_N; w_E; b_x; b_y]: wind random walk (intensity q,
% estimated), bias constant; measurement A = -c .* h(R'(u - w)) + b (+ white noise of variance ra per axis).
% ML over (c_x, c_y, log q) per form by FMINSEARCH (Kalman-filter innovations likelihood); form by likelihood.
forms = 'LQ';
if isfield(g, 'fem_forms'); forms = g.fem_forms; end
best = -Inf;
cal = struct('ok', false, 'form', '', 'c', [NaN; NaN], 'sig_rel', [NaN; NaN], 'q', NaN, 'll', [NaN NaN], 'b', [NaN; NaN], 'w', [NaN; NaN]);
c0 = e1g_dragfit(U, PSI, A, g);     % starting point: the constant-wind fit
if ~c0.ok; return; end
for f = forms
    if c0.form == 'L'; cl = c0.c; else; cl = c0.c*5; end
    if f == 'L'
        th0 = [log(cl); log(0.05)];
    elseif f == 'Q'
        th0 = [log(cl/5); log(0.05)];
    else
        th0 = [log(0.8*cl); log(0.2*cl/5); log(0.05)];
    end
    o = optimset('Display', 'off', 'TolX', 1e-4, 'TolFun', 1e-6, 'MaxFunEvals', 600);
    nll = @(th) -kfll(th, U, PSI, A, ra, f, g);
    th = fminsearch(nll, th0, o);
    ll = -nll(th);
    cal.ll(f == 'LQM') = ll - (f == 'M')*2;   % AIC: two more parameters for M
    if ll - (f == 'M')*2 > best
        best = ll - (f == 'M')*2;
        cal.form = f;
        np = numel(th);
        if f == 'M'; cal.c = [exp(th(1:2)), exp(th(3:4))]; else; cal.c = exp(th(1:2)); end
        cal.q = exp(th(end));
        % sigma from the observed information (numerical Hessian of -ll in log c, q profiled at its optimum)
        h = 1e-3;
        Hs = zeros(np);
        for i = 1:np
            for j = 1:np
                ei = zeros(np, 1); ei(i) = h; ej = zeros(np, 1); ej(j) = h;
                Hs(i, j) = (nll(th + ei + ej) - nll(th + ei - ej) - nll(th - ei + ej) + nll(th - ei - ej))/(4*h^2);
            end
        end
        Cv = inv(Hs);
        if f == 'M'
            Vr = 5;                 % prototype: drag scale sigma at 5 m/s from the (c1, c2) covariance in logs
            for a = 1:2
                d = [cal.c(a, 1)*Vr, cal.c(a, 2)*Vr^2]; d = d/sum(d); ii = [a, a + 2];
                sr(a, 1) = sqrt(max(d*Cv(ii, ii)*d.', 0));
            end
            cal.sig_rel = max(sr, g.sig_floor_rel);
        else
            cal.sig_rel = max(sqrt(max(diag(Cv(1:2, 1:2)), 0)), g.sig_floor_rel);
        end
    end
end
cal.ok = all(isfinite(cal.c(:)));
end

function ll = kfll(th, U, PSI, A, ra, f, g)
if f == 'M'
    c = exp(th(1:2)); c2 = exp(th(3:4));
else
    c = exp(th(1:2)); c2 = [0; 0];
end
q = exp(th(end));
dt = 0.2;
x = [0; 0; 0; 0];
P = diag([g.wmax^2, g.wmax^2, 0.5^2, 0.5^2]);
Q = diag([q, q, 0, 0])*dt;
Rm = ra*eye(2);
ll = 0;
n = size(U, 2);
% initial wind: start from the grid / constant fit is not used; broad prior
for j = 1:n
    if j > 1
        P = P + Q;
    end
    cp = cos(PSI(j)); sp = sin(PSI(j));
    Rt = [cp, sp; -sp, cp];
    v = Rt*(U(:, j) - x(1:2));
    nv = max(norm(v), 1e-3);
    if f == 'Q'
        hv = nv*v;
        Jv = nv*eye(2) + v*v.'/nv;
        zp = -c.*hv + x(3:4);
        Jt = diag(c)*Jv;
    else
        zp = -c.*v - c2.*(nv*v) + x(3:4);
        Jt = diag(c) + diag(c2)*(nv*eye(2) + v*v.'/nv);
    end
    H = [Jt*Rt, eye(2)];    % d zp / d w = -c J d v / d w, d v / d w = -Rt
    r = A(:, j) - zp;
    S = H*P*H.' + Rm;
    K = P*H.'/S;
    x = x + K*r;
    P = (eye(4) - K*H)*P;
    ll = ll - 0.5*(log(det(2*pi*S)) + r.'*(S\r));
end
end
