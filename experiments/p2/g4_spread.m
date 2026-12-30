function g4_spread(od)
%G4_SPREAD Diagnosis after G4b (analysis/staged/env/G4b.md, hypothesis P1): how much the true safe distance
%   L* varies between flights of the same cell. For any prediction that is the same for every flight of a cell,
%   a 5 % miss rate forces L^ <= the 5 % quantile of L*, so the median L^ / L* can be at most
%   q05(L*) / median(L*) (the best such ratio). Printed per cell and W for E1h's flights of V3 and OHR (real
%   vibration), with the rank correlation between E1h's own predicted radius at 60 s and its true L*.
%   Reading (fixed with the script, before it is run): if the best ratio is below 0.7 in most cells, the
%   flight-to-flight spread alone makes G4's 0.7 unreachable for a prediction that cannot tell flights apart
%   (P1). A clearly negative rank correlation shows the filter's covariance does tell flights apart.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
Wv = [20 50];
for s = {struct('set', 'v3', 'fn', @v3_cells), struct('set', 'ohr', 'fn', @ohr_cells)}
    s = s{1}; %#ok<FXSET>
    [conds, seeds, ~, cells] = s.fn();
    fprintf('%s (E1h): cell, W: q05(L*) / median(L*) = best ratio; Spearman(radius at 60 s, L*)\n', s.set);
    for ic = 1:numel(cells)
        c = cells(ic);
        L = NaN(numel(seeds), numel(Wv));
        R = NaN(numel(seeds), 1);
        for is = 1:numel(seeds)
            f = fullfile(od, sprintf('%s_%s_v%d_%s_Y0_cle1h_%d.mat', s.set, c.wind, round(c.speed), c.model, seeds(is)));
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t)
                continue;
            end
            e = Z.r.mis.S0(1).env;
            j = find(strcmp(Z.r.bank, 'e1h'), 1);
            for q = 1:numel(Wv)
                k = find(e.e(j + 1, :) > Wv(q)/2, 1);
                if isempty(k)
                    L(is, q) = e.d(end);      % censored at the branch: at least this
                else
                    L(is, q) = e.d(k);
                end
            end
            k60 = find(e.t >= 60, 1);
            if ~isempty(k60)
                P = e.Pp(3*j + (1:3), k60);
                R(is) = sqrt((P(1) + P(3))/2 + sqrt(((P(1) - P(3))/2)^2 + P(2)^2));
            end
        end
        for q = 1:numel(Wv)
            x = L(isfinite(L(:, q)), q);
            if numel(x) < 10
                continue;
            end
            xs = sort(x);
            q05 = xs(max(1, floor(0.05*numel(xs))));
            k = isfinite(L(:, q)) & isfinite(R);
            rho = corr_rank(R(k), L(k, q));
            fprintf('  %-26s W %2d: %5.0f / %5.0f = %.2f; rho %+.2f (%d)\n', sprintf('%s_%s', c.wind, c.model), Wv(q), ...
                q05, median(x), q05/median(x), rho, sum(k));
        end
    end
end
end

function r = corr_rank(a, b)
% Spearman rank correlation (ties averaged; base MATLAB).
ra = tiedrank_(a);
rb = tiedrank_(b);
c = corrcoef(ra, rb);
r = c(1, 2);
end

function r = tiedrank_(x)
[~, i] = sort(x(:));
r = zeros(numel(x), 1);
r(i) = 1:numel(x);
[u, ~, g] = unique(x(:));
for k = 1:numel(u)
    m = g == k;
    r(m) = mean(r(m));
end
end
