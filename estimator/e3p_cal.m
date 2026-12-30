function C = e3p_cal(C, op, varargin)
%E3P_CAL The in-flight drag calibration window of an e3p flyer (director 2026-12-13): the data collector and the fit, as the e3x flyers
%   do in E3G_POST (the calibration part: block means over one GNSS interval centred on the fix, window [open, close), the batch fit
%   E3_DRAGFIT with the filter's own wind per fix, run once at the first call at or after the close). Sensor samples and the filter's
%   own state only.
%     C = E3P_CAL([], 'init', g, em)     g = E1G_PARAMS settings (n_min_cal, chunk, forms, ...), em = E3P_MODEL
%     C = E3P_CAL(C, 'open', t)          window opens at t [s]: buffers cleared, the fit may run again
%     C = E3P_CAL(C, 'close', t)         window ends at t
%     C = E3P_CAL(C, 'step', k, t, a, zv, R, w)   one 200 Hz sample: k step, t time, a body x, y accelerometer, zv GNSS velocity (3 x 1,
%                                        NaN between fixes), R the filter's R_hat, w the filter's wind estimate (2 x 1)
%   C.res = the fit (E3_DRAGFIT cal struct) once done (C.done), C.new true once at the fit (the caller maps it, E3P_CAL_MAP).
switch op
    case 'init'
        C = struct('g', varargin{1}, 'ge', varargin{2}.ge, 'dt', varargin{2}.dt_raw, 'win', [Inf, Inf], 'U', zeros(3, 0), ...
            'R', zeros(3, 3, 0), 'A', zeros(2, 0), 'W', zeros(2, 0), 'T', zeros(1, 0), 'as', zeros(2, 1), 'nb', 0, 'kf', NaN, ...
            'Rf', eye(3), 'un', zeros(3, 1), 'wf', zeros(2, 1), 'done', false, 'new', false, 'res', []);
    case 'open'
        C.win = [varargin{1}, Inf];
        C.U = zeros(3, 0);
        C.R = zeros(3, 3, 0);
        C.A = zeros(2, 0);
        C.W = zeros(2, 0);
        C.T = zeros(1, 0);
        C.done = false;
    case 'close'
        C.win(2) = varargin{1};
    case 'step'
        [k, t, a, zv, R, w] = deal(varargin{:});
        cw = C.win;
        if t >= cw(2) && ~C.done
            Wf = [];
            if isfield(C.g, 'cal_wind') && strcmp(C.g.cal_wind, 'filter')
                Wf = C.W;
            end
            C.res = e3_dragfit(C.U, C.R, C.A, C.g, Wf);
            C.done = true;
            C.new = true;
        end
        C.as = C.as + a(:);
        C.nb = C.nb + 1;
        if all(isfinite(zv))
            C.kf = k;
            C.Rf = R;
            C.un = zv(:);
            C.wf = w(:);
        end
        ge = C.ge;
        if mod(k - ge/2 + 1, ge) == 0
            if C.nb == ge && isfinite(C.kf)
                tf = C.kf*C.dt;
                if tf >= cw(1) && tf < cw(2)
                    C.U(:, end + 1) = C.un;
                    C.R(:, :, end + 1) = C.Rf;
                    C.A(:, end + 1) = C.as/C.nb;
                    C.W(:, end + 1) = C.wf;
                    C.T(end + 1) = tf;
                end
            end
            C.as = zeros(2, 1);
            C.nb = 0;
            C.kf = NaN;
        end
    otherwise
        error('e3p_cal:op', 'unknown operation "%s"', op);
end
end
