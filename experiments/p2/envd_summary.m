function S = envd_summary()
%ENVD_SUMMARY Stage ENV-D pilot readings (analysis/staged/env/ENVD_criteria.md) from results/env/envd_*.
%   Prints the paired HL ratios of T_50 (and T_25) and the medians; writes results/env/envd_summary.mat.
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[conds, seeds] = envd_cells();
epsm = [25 50];                 % [m] CHECK: ENV-D criteria
tq = [60 120 300];              % [s] CHECK: error log times
winds = unique({conds.wind}, 'stable');
H = conds(1).horizon;
nw = numel(winds);
ns = numel(seeds);
% rows: 1 E0 in T, 2 kdall in T, 3 kd in T, 4 E0 flying (E), 5 kdall passive (E), 6 kdall flying (K), 7 E0 passive (K)
lab = {'E0 replay', 'kdall replay', 'kd replay', 'E0 flying', 'kdall passive (E0 flies)', 'kdall flying', ...
    'E0 passive (kdall flies)'};
T = NaN(nw, ns, 7, numel(epsm));
E = NaN(nw, ns, 7, numel(tq));
Dg = NaN(nw, ns, 3);            % true ground distance at the branch end, flights T / E / K
for iw = 1:nw
    for is = 1:ns
        base = sprintf('envd_%s_v5_base_Y0', winds{iw});
        fl = {[base sprintf('_%d.mat', seeds(is))], [base sprintf('_clstd_%d.mat', seeds(is))], ...
            [base sprintf('_clkdall_%d.mat', seeds(is))]};
        map = {[1 3 2], [4 5], [6 7]};      % log rows (main, then the bank) -> table rows
        for k = 1:3
            f = fullfile(od, fl{k});
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                continue;
            end
            e = Z.r.mis.S0(1).env;
            Dg(iw, is, k) = e.d(end);
            for j = 1:numel(map{k})
                r = map{k}(j);
                v = e.e(j, :);
                for q = 1:numel(epsm)
                    i = find(v > epsm(q), 1);
                    if isempty(i)
                        T(iw, is, r, q) = H;            % censored at the branch end
                    elseif i == 1
                        T(iw, is, r, q) = e.t(1)*epsm(q)/v(1);
                    else
                        T(iw, is, r, q) = e.t(i - 1) + (epsm(q) - v(i - 1))/(v(i) - v(i - 1))*(e.t(i) - e.t(i - 1));
                    end
                end
                for q = 1:numel(tq)
                    i = find(abs(e.t - tq(q)) < 1e-6, 1);
                    if ~isempty(i)
                        E(iw, is, r, q) = e.e(j, i);
                    end
                end
            end
        end
    end
end
pairs = {'R_open', 2, 1; 'R_own', 6, 4; 'A_E0', 4, 1; 'A_kdall', 6, 2; 'P_kdall', 5, 6; 'P_E0', 7, 4};
R = struct('name', pairs(:, 1), 'hl', NaN(1, 2), 'lo', NaN(1, 2), 'hi', NaN(1, 2), 'n', 0);
fprintf('ENV-D pilot: T_eps ratios, HL [95 %% CI], pooled over winds (paired by wind and seed)\n');
for ip = 1:size(pairs, 1)
    for q = 1:numel(epsm)
        a = reshape(T(:, :, pairs{ip, 2}, q), 1, []);
        b = reshape(T(:, :, pairs{ip, 3}, q), 1, []);
        k = ~isnan(a) & ~isnan(b) & ~(a >= H & b >= H);
        R(ip).n = sum(k);
        if sum(k) >= 5 && any(a(k) ~= b(k))
            [~, ~, hl, ci] = wsr_hl(log(a(k)./b(k)));
            R(ip).hl(q) = exp(hl); R(ip).lo(q) = exp(ci(1)); R(ip).hi(q) = exp(ci(2));
        end
    end
    fprintf('  %-8s T25 %.2f [%.2f, %.2f]   T50 %.2f [%.2f, %.2f]   (n = %d)\n', R(ip).name, R(ip).hl(1), ...
        R(ip).lo(1), R(ip).hi(1), R(ip).hl(2), R(ip).lo(2), R(ip).hi(2), R(ip).n);
end
fprintf('\nMedians per wind: T25 / T50 [s]; e at 60 / 120 / 300 s [m]\n');
for iw = 1:nw
    fprintf(' %s (flights complete: %d)\n', winds{iw}, sum(all(~isnan(Dg(iw, :, :)), 3)));
    for r = 1:7
        fprintf('  %-26s %5.0f / %5.0f    %6.0f / %6.0f / %6.0f\n', lab{r}, nmed(T(iw, :, r, 1)), nmed(T(iw, :, r, 2)), ...
            nmed(E(iw, :, r, 1)), nmed(E(iw, :, r, 2)), nmed(E(iw, :, r, 3)));
    end
    fprintf('  ground distance flown in %d s (T / E / K): %.0f / %.0f / %.0f m\n', H, nmed(Dg(iw, :, 1)), ...
        nmed(Dg(iw, :, 2)), nmed(Dg(iw, :, 3)));
end
S = struct('winds', {winds}, 'seeds', seeds, 'eps', epsm, 'tq', tq, 'labels', {lab}, 'T', T, 'E', E, 'Dg', Dg, 'R', R);
save(fullfile(od, 'envd_summary.mat'), 'S', '-v7');
end

function m = nmed(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end
