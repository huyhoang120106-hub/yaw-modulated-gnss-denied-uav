function S = turb_psd(model, axis, tau, f)
%TURB_PSD One-sided turbulence PSD per unit variance [s] (integral over f >= 0 is 1).
%   S = TURB_PSD(model, axis, tau, f): model 'dryden' | 'vonkarman', axis 1 longitudinal (u),
%   2 lateral (v), tau = L / V [s], f [Hz]. MIL-F-8785C (Dryden) / MIL-HDBK-1797 (von Karman,
%   a = 1.339) forms; used by GUST_SERIES2 and the ERR excitation design (analysis/err_fisher_design.m).
x = 2*pi*f*tau;
switch model
    case 'dryden'
        if axis == 1
            S = 4*tau./(1 + x.^2);
        else
            S = 2*tau*(1 + 3*x.^2)./(1 + x.^2).^2;
        end
    case 'vonkarman'
        y = 1.339*x;                                      % SOURCE: MIL-HDBK-1797, a = 1.339
        if axis == 1
            S = 4*tau./(1 + y.^2).^(5/6);
        else
            S = 2*tau*(1 + 8/3*y.^2)./(1 + y.^2).^(11/6);
        end
    otherwise
        error('turb_psd:model', 'unknown model %s', model);
end
end
