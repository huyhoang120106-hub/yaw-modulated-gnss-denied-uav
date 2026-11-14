function [s, ab, sig2] = e1g_gust(tj, U, F, V, g)
%E1G_GUST Gust intensity of stage G1 (G1_STAT) from already formed fix samples (estimator E1g, block 2).
%   tj (1 x n) fix times; U (2 x n) GNSS velocity in the body frame (estimator heading); F (2 x n) drag
%   specific force, block means of the accelerometer minus the bias estimate; V (2 x 1) mean air
%   velocity of the estimator; g: an (D2_yy / D2_xx), V_min, n_min. Same arithmetic as G1_STAT after
%   its blocks: M, J from V and mean F; v_a' = -J^-1 M^-1 F'; g' = U' - v_a'; per axis 2 C_1 - C_2.
%   ab = true: abstained (|V_x| < V_min). s = NaN with ab false: fewer than n_min fixes.
%   g.est (optional): 'lag12' (default, 2 C_1 - C_2, as G1) or 'lag1' (stage G1c: C_1 alone).
%   g.D1, g.D2 (optional, stage DR): calibrated drag form; its Jacobian replaces the quadratic M, J.
s = NaN;
ab = false;
sig2 = [NaN; NaN];
if abs(V(1)) < g.V_min
    ab = true;
    return;
end
if numel(tj) < g.n_min
    return;
end
nV = norm(V);
J = nV*eye(2) + V*V.'/nV;
if isfield(g, 'D1') && ~isempty(g.D1)
    % stage DR: calibrated drag form d(v) = D1 v + D2 |v| v; its Jacobian at V, scaled by the mean of F
    % along x (drag-scale free, as m_x)
    dV = g.D1*V + nV*(g.D2*V);
    K = (mean(F(1, :))/(-dV(1)))*(g.D1 + g.D2*J);
    va = -(K\dtr2(tj, F));
else
    mx = -mean(F(1, :))/(nV*V(1));
    M = diag([mx, mx*g.an]);
    va = -(J\(M\dtr2(tj, F)));
end
gp = dtr2(tj, U) - va;
n = numel(tj);
sig2 = zeros(2, 1);
lag1 = isfield(g, 'est') && strcmp(g.est, 'lag1');
for i = 1:2
    x = gp(i, :);
    if lag1
        sig2(i) = sum(x(1:n - 1).*x(2:n))/n;   % stage G1c: lag-1 autocovariance only (half the scatter;
                                                % low by 1 - rho(0.2 s), about 1-2 % at the gust scales flown)
    else
        sig2(i) = 2*sum(x(1:n - 1).*x(2:n))/n - sum(x(1:n - 2).*x(3:n))/n;
    end
end
s = sqrt(max(sum(sig2)/2, 0));
end

function y = dtr2(t, x)
% Remove the least-squares line from each row.
A = [ones(numel(t), 1), (t(:) - mean(t))];
y = (x.' - A*(A\x.')).';
end
