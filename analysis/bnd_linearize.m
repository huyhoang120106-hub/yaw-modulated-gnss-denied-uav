function lin = bnd_linearize(nom, m, b, pre)
%BND_LINEARIZE Error-state Jacobians along a BND_NOMINAL trajectory.
%   lin = BND_LINEARIZE(nom, m, b): at every grid point, A (32 x 32 x N) and
%   the measurement rows of all sensors, H (12 x 32 x N), from BND_LIN.
%   Rows of H: lin.rows.acc (3), mag (3), baro (1), gnss (3), uplink (2).
%   A(wd, wd) = -1/m.tau_wd; BND_PCRB replaces it for other tau_wd.
%   lin = BND_LINEARIZE(nom, m, b, pre) copies the Jacobians of an earlier
%   result pre (same grid) at the leading points where the nominal state and
%   inputs are identical (all cases share the GNSS-phase manoeuvre).
sensors = {'acc', 'mag', 'baro', 'gnss', 'uplink'};
n = [3 3 1 3 2];
k0 = 0;
for i = 1:numel(sensors)
    lin.rows.(sensors{i}) = k0 + (1:n(i));
    k0 = k0 + n(i);
end
N = numel(nom.t);
I = m.I;
lin.A = zeros(I.ne, I.ne, N);
lin.H = zeros(k0, I.ne, N);
k_copy = 0;
if nargin >= 4 && ~isempty(pre)
    same = all(pre.x == nom.x, 1) & pre.T == nom.T & all(pre.omega == nom.omega, 1);
    k_copy = find(~same, 1, 'first') - 1;
    if isempty(k_copy)
        k_copy = N;
    end
    lin.A(:, :, 1:k_copy) = pre.A(:, :, 1:k_copy);
    lin.H(:, :, 1:k_copy) = pre.H(:, :, 1:k_copy);
end
for k = k_copy + 1:N
    u.T = nom.T(k);
    u.omega_m = nom.omega(:, k);
    [lin.A(:, :, k), lin.H(:, :, k)] = bnd_lin(nom.x(:, k), u, m, sensors, b.jac_eps);
end
lin.t = nom.t;
lin.tau_wd = m.tau_wd;
lin.k_copy = k_copy;
lin.x = nom.x;
lin.T = nom.T;
lin.omega = nom.omega;
end
