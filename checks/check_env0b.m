function ok = check_env0b(od)
%CHECK_ENV0B Stage ENV0b checks N2-N4 (analysis/staged/env/ENV0b_criteria.md); N1 is
%   tests/test_env_nn.m.
if nargin < 1
    od = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'results', 'env');
end
seeds = 92101:92110;
ok = true;
for law = {'base', 'sh08'}
    Z = load(fullfile(od, ['nn_' law{1} '.mat']));
    o = Z.out;
    fprintf('nn %s: flights %d / %d, samples %d / %d, params %d, best epoch %d, R2_nn %.3f, R2_label %.3f, rms true %.4f, err %.4f m/s^2\n', ...
        law{1}, o.n_flights, o.n_samples, o.hist.n_params, o.hist.best_epoch, o.R2_nn, o.R2_label, o.rms_true, o.rms_err);
    if strcmp(law{1}, 'sh08')
        ok = rep(ok, 'N2', o.R2_nn >= 0.5, sprintf('sh08 R2 of the network at the true air velocity = %.3f', o.R2_nn));
    end
end
tq = [120 300];                 % [s] CHECK: ratio times after the loss
for law = {'base', 'sh08'}
    r = NaN(numel(seeds), 2);
    for i = 1:numel(seeds)
        f = fullfile(od, sprintf('env0b_light_v5_%s_Y0_%d.mat', law{1}, seeds(i)));
        if exist(f, 'file')
            Z = load(f);
            e = Z.r.mis.S0(1).env;
            for j = 1:2
                c = find(abs(e.t - tq(j)) < 1e-6, 1);
                r(i, j) = e.e(3, c)/e.e(2, c);    % rows: E0, kd, kdnn
            end
        end
    end
    m = median(r(~isnan(r(:, 1)), :), 1);
    nv = sum(~isnan(r(:, 1)));
    if strcmp(law{1}, 'base')
        ok = rep(ok, 'N3', nv == 10 && m(1) >= 0.8 && m(1) <= 1.25, sprintf( ...
            'base n %d, median e_kdnn/e_kd(120 s) = %.3f [%.3f, %.3f]', nv, m(1), min(r(:, 1)), max(r(:, 1))));
    else
        fprintf('N4 REPORT: sh08 n %d, median e_kdnn/e_kd = %.3f (120 s), %.3f (300 s); per seed (120 s): %s\n', ...
            nv, m(1), m(2), sprintf('%.2f ', r(:, 1)));
    end
end
if ~ok
    error('check_env0b:fail', 'ENV0b: at least one check FAILED');
end
end

function ok = rep(ok, id, pass, msg)
s = 'FAIL';
if pass
    s = 'PASS';
end
fprintf('%s %s: %s\n', id, s, msg);
ok = ok && pass;
end
