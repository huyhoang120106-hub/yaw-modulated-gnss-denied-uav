function S = envf_summary()
%ENVF_SUMMARY Stage ENV-F diagnosis readings (analysis/staged/env/ENVF_criteria.md) from results/env/envf_*.
%   Drag scale at the loss (first 1 Hz sample after it, mean of x and y) over the true one, per member
%   and cell; the analytic rectification of the quadratic drag; the pre-registered diagnostic rules.
%   Writes results/env/envf_summary.mat.
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[conds, seeds] = envf_cells();
names = {'kdall', 'kdtau', 'kdng', 'kdg4'};
lim_none = 0.15;                % CHECK: "no inflation", median k / k_true - 1
lim_infl = 0.30;                % CHECK: "inflated"
f_rect = 0.5;                   % CHECK: rectification explains if its prediction >= f_rect x the inflation
f_fix = 1/3;                    % CHECK: a member removes the inflation if <= lim_none or <= f_fix x kdall's
nc = numel(conds);
ns = numel(seeds);
nm = numel(names);
K = NaN(nc, ns, nm);            % k_hat / k_true at the loss
rho = NaN(nc, ns);              % analytic rectification - 1 (synthetic winds)
tag = cell(nc, 1);
nfl = zeros(nc, 1);
for ic = 1:nc
    c = conds(ic);
    tag{ic} = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        f = fullfile(od, sprintf('envf_%s_%d.mat', tag{ic}, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            continue;
        end
        e = Z.r.mis.S0(1).env;
        if isempty(e.t)
            continue;
        end
        nfl(ic) = nfl(ic) + 1;
        kt = mean(Z.r.params.kd_true);
        for j = 1:numel(Z.r.bank)
            im = find(strcmp(names, Z.r.bank{j}), 1);
            K(ic, is, im) = mean(e.kd(2*j + (1:2), 1))/kt;
        end
        ws = Z.r.params.wind_source;
        if isfield(ws, 'spec')
            % E|v|v_x over |Ev|Ev_x for Gaussian along / across gusts of sigma, to second order:
            % 1 + (sigma_a^2 + sigma_b^2 / 2) / V^2 (both axes sigma; V the Taylor air speed)
            rho(ic, is) = 1.5*ws.spec.sigma^2/ws.spec.V^2;
        end
    end
end
I = squeeze(nmed2(K - 1));      % cell x member: median inflation
Rr = nmed2(rho);
HL = NaN(nc, nm, 3);            % paired HL ratio member / kdall [hl lo hi]
for ic = 1:nc
    for im = 2:nm
        a = K(ic, :, im);
        b = K(ic, :, 1);
        k = ~isnan(a) & ~isnan(b);
        if sum(k) >= 5
            [~, ~, hl, ci] = wsr_hl(log(a(k)./b(k)));
            HL(ic, im, :) = exp([hl, ci(1), ci(2)]);
        end
    end
end
fprintf('ENV-F diagnosis (Octave, dev seeds %d-%d, replay): drag scale at the loss / true, median - 1\n', ...
    seeds(1), seeds(end));
fprintf('%-22s %4s %8s %8s %8s %8s %10s   HL member / kdall [95 %% CI]\n', 'cell', 'n', names{:}, 'rect pred');
for ic = 1:nc
    fprintf('%-22s %4d', tag{ic}, nfl(ic));
    fprintf(' %8.2f', I(ic, :));
    fprintf(' %10.3f  ', Rr(ic));
    for im = 2:nm
        fprintf(' %s %.2f [%.2f, %.2f];', names{im}, HL(ic, im, 1), HL(ic, im, 2), HL(ic, im, 3));
    end
    fprintf('\n');
end
cx = @(w) find(strcmp({conds.wind}, w), 1);
still = cellfun(cx, {'calm', 'steady2', 'steady5'});
turb = cellfun(cx, {'dry05', 'dry10', 'vk05'});
dry = cellfun(cx, {'dry02', 'dry05', 'dry10'});
fix = @(im, ix) all(I(ix, im) <= lim_none | I(ix, im) <= f_fix*I(ix, 1));
D = struct();
D.R1_turbulence = all(I(still, 1) <= lim_none) && all(I(turb, 1) >= lim_infl);
D.R1_steady2 = I(cx('steady2'), 1) >= lim_infl;
D.R2_rectification = all(Rr(turb) >= f_rect*I(turb, 1));
D.R3_time_scale = fix(2, dry);
D.R4_no_gust_state_removes = fix(3, dry);
D.R4_gust_state_reduces = all(I(dry, 3) > I(dry, 1));
D.R5_prior_width = fix(4, dry);
fprintf('\nR1 turbulence is the trigger (still <= %.2f, turbulent >= %.2f): %d; steady2 inflated: %d\n', lim_none, ...
    lim_infl, D.R1_turbulence, D.R1_steady2);
fprintf('R2 rectification explains (prediction >= %.1f x inflation in dry05, dry10, vk05): %d\n', f_rect, ...
    D.R2_rectification);
fprintf('R3 gust time scale explains (kdtau removes it in dry02, dry05, dry10): %d\n', D.R3_time_scale);
fprintf('R4 no gust state removes it: %d; the gust state reduces it (kdng > kdall): %d\n', ...
    D.R4_no_gust_state_removes, D.R4_gust_state_reduces);
fprintf('R5 gust intensity x 4 removes it: %d\n', D.R5_prior_width);
S = struct('tag', {tag}, 'names', {names}, 'seeds', seeds, 'K', K, 'rho', rho, 'I', I, 'Rr', Rr, 'HL', HL, ...
    'nfl', nfl, 'D', D);
save(fullfile(od, 'envf_summary.mat'), 'S', '-v7');
end

function m = nmed2(X)
% median over dimension 2, NaN left out
sz = size(X);
m = NaN([sz(1), 1, sz(3:end)]);
for i = 1:sz(1)
    for j = 1:prod(sz(3:end))
        v = X(i, :, j);
        v = v(~isnan(v));
        if ~isempty(v)
            m(i, 1, j) = median(v);
        end
    end
end
m = reshape(m, [sz(1), sz(3:end), 1]);
end
