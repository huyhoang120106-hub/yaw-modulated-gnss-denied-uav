function res = obs_symbolic(p, c, hp)
%OBS_SYMBOLIC Lie-derivative observability matrix of one Phase 1 case at hover.
%   res = OBS_SYMBOLIC(p, c, hp) builds O = [H0; H1; H2],
%   H_k = d(L_f^k y)/dx (Chen & Bai, Sec. III.C), symbolically for the
%   measurement set c.sensors, with the inputs (gyro reading, thrust) held
%   constant, and evaluates it at the hover equilibrium hp (OBS_HOVER_POINT)
%   with body rate [0; 0; c.yaw_rate] about the thrust axis. The rank is the
%   number of singular values above p.analysis.rank_tol times the largest.
%
%   The last block uses d/dx(G1*f) = d/dx(G1*f0) + G1(x0)*df/dx(x0), G1 = dL1/dx,
%   f0 = f(x0), which avoids forming L2 symbolically.
%
%   res.O      evaluated observability matrix (double)
%   res.sv     singular values, descending
%   res.rank   numerical rank; full rank is 19
%   res.null   orthonormal null-space basis (columns), states as in OBS_STATE_NAMES

a = p.analysis;
if a.lie_order ~= 2
    error('obs_symbolic:order', 'Only lie_order = 2 is implemented.');
end
names = obs_state_names();
n = numel(names);
xs = sym(zeros(n, 1));
for i = 1:n
    xs(i) = sym(names{i}, 'real');
end
Ts = sym('T_in', 'real');
om = [sym('omx_in', 'real'); sym('omy_in', 'real'); sym('omz_in', 'real')];
vars = [xs; Ts; om];
num = [hp.x0; hp.T; hp.x0(14:16) + [0; 0; c.yaw_rate]];

mdl = obs_model_params(p, true);
u.T = Ts;
u.omega_m = om;
f = obs_f(xs, u, mdl);
h = obs_h(xs, u, mdl, c.sensors);

f0 = obs_eval(f, vars, num);
Jf0 = obs_eval(jacobian(f, xs), vars, num);
G0 = jacobian(h, xs);
H0 = obs_eval(G0, vars, num);
G1 = jacobian(G0*f, xs);
H1 = obs_eval(G1, vars, num);
H2 = obs_eval(jacobian(G1*vpa(f0, 40), xs), vars, num) + H1*Jf0;

res.O = [H0; H1; H2];
[~, S, V] = svd(res.O);
res.sv = diag(S);
res.rank = sum(res.sv > a.rank_tol*res.sv(1));
res.null = V(:, res.rank+1:end);
res.case = c;
res.names = names;
end

function v = obs_eval(S, vars, num)
% Numeric value of a symbolic array at vars = num (40-digit arithmetic, then double).
v = double(subs(S, vars, vpa(num, 40)));
end
