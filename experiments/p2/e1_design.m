function D = e1_design(seeds, dseed, box, n_in)
%E1_DESIGN Stage E1 (analysis/staged/err/E1_criteria.md) Latin-hypercube conditions, one per seed.
%   D = E1_DESIGN(seeds, dseed) draws numel(seeds) LHS points of the 13 columns below on the
%   design stream RAND_STREAM(dseed) and maps them to conditions (struct array, D(i).seed).
%   D = E1_DESIGN(seeds, dseed, box, n_in) (confirmation): LHS candidates are drawn in blocks
%   until n_in conditions fall inside the box (E1_IN_BOX) and numel(seeds) - n_in outside, in
%   draw order; the first are inside.
%   Columns (all RANGE, criteria table): 1 mean wind speed, 2 sigma_u, 3 turbulence model,
%   4 deterministic form, 5 dT after loss, 6 drag magnitude error, 7 truth linear-drag share,
%   8 take-off calibration, 9 turbulence length scale, 10-13 event magnitude, direction, start,
%   duration / length.
G = e1_ranges();
rs = rand_stream(dseed);
n = numel(seeds);
if nargin < 3
    D = map_rows(lhs(rs, n, 13), G);
else
    I = [];
    O = [];
    while numel(I) < n_in || numel(O) < n - n_in
        C = map_rows(lhs(rs, n, 13), G);
        for i = 1:numel(C)
            if e1_in_box(C(i), box)
                if numel(I) < n_in
                    I = [I, C(i)]; %#ok<AGROW>
                end
            elseif numel(O) < n - n_in
                O = [O, C(i)]; %#ok<AGROW>
            end
        end
    end
    D = [I, O];
end
for i = 1:n
    D(i).seed = seeds(i);
end
end

function U = lhs(rs, n, k)
% n x k Latin hypercube on [0, 1): one point per stratum and column, random within the stratum
U = zeros(n, k);
for j = 1:k
    [~, perm] = sort(stream_rand(rs, n, 1));
    U(:, j) = (perm - 1 + stream_rand(rs, n, 1))/n;
end
end

function D = map_rows(U, G)
for i = size(U, 1):-1:1
    u = U(i, :);
    c = struct();
    c.speed = G.speed(1) + diff(G.speed)*u(1);
    c.sigma = G.sigma(1) + diff(G.sigma)*u(2);
    c.model = G.models{1 + (u(3) >= 0.5)};
    c.form = G.forms{1 + floor(3*u(4))};
    c.dT = G.dT(1) + diff(G.dT)*u(5);
    c.drag_u = G.drag_u(1) + diff(G.drag_u)*u(6);
    c.share = G.share(1) + diff(G.share)*u(7);
    c.cal = u(8) >= 0.5;
    c.L_scale = exp(log(G.L_scale(1)) + diff(log(G.L_scale))*u(9));
    c.ramp = [];
    c.ramp_dw = [];
    c.dgust = [];
    ang = 2*pi*u(11);
    switch c.form
        case 'ramp'
            c.ramp = [G.ramp_t0(1) + diff(G.ramp_t0)*u(12), G.ramp_T(1) + diff(G.ramp_T)*u(13)];
            c.ramp_dw = [G.ramp_dw(1) + diff(G.ramp_dw)*u(10), ang];
        case 'gust'
            c.dgust = [G.gust_A(1) + diff(G.gust_A)*u(10), G.gust_d(1) + diff(G.gust_d)*u(13), ...
                G.gust_t0(1) + diff(G.gust_t0)*u(12), ang];
    end
    c.u = u;
    D(i) = c;
end
end
