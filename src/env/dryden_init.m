function W = dryden_init(wp, dt)
%DRYDEN_INIT Discrete-time Dryden turbulence model (MIL-F-8785C, low altitude).
%   W = DRYDEN_INIT(wp, dt) builds shaping filters for the longitudinal (u),
%   lateral (v) and vertical (w) gust components, discretised exactly with
%   step dt. wp is P.wind (see DEFAULT_PARAMS). Gust components are defined
%   in wind axes (u along the mean wind) and rotated to the world frame by
%   DRYDEN_STEP. Each filter is scaled so that its stationary standard
%   deviation equals the MIL-F-8785C intensity; the filter state is drawn
%   from its stationary distribution so there is no start-up transient.
%
%   Transfer functions (tau = L/V, V = convection speed):
%     H_u(s) ~ 1/(1 + tau_u s)
%     H_v(s) ~ (1 + sqrt(3) tau_v s)/(1 + tau_v s)^2
%     H_w(s) ~ (1 + sqrt(3) tau_w s)/(1 + tau_w s)^2

ft = 0.3048;
h_ft = max(wp.altitude, 1)/ft;
sig_w = 0.1*wp.W20*wp.intensity_scale;
sig_uv = sig_w/(0.177 + 0.000823*h_ft)^0.4;
L_w = h_ft*ft;
L_uv = h_ft/(0.177 + 0.000823*h_ft)^1.2*ft;
V = max(wp.convection_speed, 0.5);

W.mean = wp.mean_speed*[cos(wp.mean_dir); sin(wp.mean_dir); 0];
W.R_wind = [cos(wp.mean_dir), -sin(wp.mean_dir), 0;
            sin(wp.mean_dir),  cos(wp.mean_dir), 0;
                           0,                 0, 1];
W.enabled = wp.turbulence;
W.sigma = [sig_uv; sig_uv; sig_w];
W.L = [L_uv; L_uv; L_w];
W.axis = cell(3, 1);
W.axis{1} = shaping_filter(first_order(L_uv/V), sig_uv, dt);
W.axis{2} = shaping_filter(second_order(L_uv/V), sig_uv, dt);
W.axis{3} = shaping_filter(second_order(L_w/V), sig_w, dt);
for i = 1:3
    W.axis{i}.x = W.axis{i}.Lss*randn(size(W.axis{i}.Ad, 1), 1);
end
end

function sys = first_order(tau)
sys.A = -1/tau;
sys.B = 1;
sys.C = 1;
end

function sys = second_order(tau)
sys.A = [0, 1; -1/tau^2, -2/tau];
sys.B = [0; 1];
sys.C = [1, sqrt(3)*tau]/tau^2;
end

function f = shaping_filter(sys, sigma, dt)
% Exact ZOH discretisation of x' = A x + B eta (unit-PSD white noise) via Van Loan.
n = size(sys.A, 1);
M = [-sys.A, sys.B*sys.B'; zeros(n), sys.A']*dt;
E = expm(M);
Ad = E(n+1:end, n+1:end)';
Qd = Ad*E(1:n, n+1:end);
Qd = 0.5*(Qd + Qd');
% Stationary covariance: Pss = Ad*Pss*Ad' + Qd.
Pss = reshape((eye(n^2) - kron(Ad, Ad))\Qd(:), n, n);
Pss = 0.5*(Pss + Pss');
C = sys.C*sigma/sqrt(sys.C*Pss*sys.C');
f.Ad = Ad;
f.Lq = chol(Qd + 1e-15*eye(n), 'lower');
f.Lss = chol(Pss + 1e-15*eye(n), 'lower');
f.C = C;
end
