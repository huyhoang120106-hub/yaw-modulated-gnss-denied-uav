function kc_eval(seeds)
%KC_EVAL Stage KC (analysis/staged/env/KC_criteria.md; diagnosis): measures and the two labels from the KC flights.
if nargin < 1
    seeds = 92751:92760;
end
add_project_paths();
addpath(fullfile(fileparts(mfilename('fullpath')), '..', '..', 'checks'));
sets = {'kcs1', 'kcs8', 'kcn1', 'kcn8'};
M = NaN(numel(seeds), numel(sets), 7);   % G, e30, e60, e200, L100, L200, nees60
for is = 1:numel(seeds)
    for iv = 1:numel(sets)
        fl = ['e2k', sets{iv}(end)];
        f = fullfile('results', 'env', sprintf('%s_seg_v5_tdb2a_Y0_cl%s_%d.mat', sets{iv}, fl, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if isempty(o) || ~o.entered
            continue;
        end
        e = o.S.env;
        te = o.t_entry - Z.r.t_loss;
        D = e.dbg;
        [~, i0] = min(abs(D(1, :) - te));
        G = max(abs(D(10:11, i0)))/e.e2law.sig;   % gust states (dbg rows 10:11 = x(15:16)) over the law's sigma
        k = find(e.t > te);
        er = e.e(2, k);
        ep = @(tau) er(max(1, min(numel(er), round(tau))));
        L = NaN(1, 2);
        W = [100 200];
        for q = 1:2
            kk = find(er > W(q)/2, 1);
            if isempty(kk)
                L(q) = e.d(k(end));
            else
                L(q) = e.d(k(kk));
            end
        end
        qn = oc_nees(e, 1, te, 60);
        M(is, iv, :) = [G, ep(30), ep(60), ep(200), L, qn.nees];
    end
end
fprintf('KC (diagnosis): %d segments\n', numel(seeds));
fprintf('  set  | G>3 count | median G | median e30 / e60 / e200 [m] | median L*100 / L*200 [m] | median NEES60\n');
for iv = 1:numel(sets)
    m = squeeze(M(:, iv, :));
    fprintf('  %s | %2d / %2d | %5.2f | %6.1f / %6.1f / %6.1f | %6.0f / %6.0f | %6.2f\n', sets{iv}, sum(m(:, 1) > 3), ...
        sum(isfinite(m(:, 1))), nmed(m(:, 1)), nmed(m(:, 2)), nmed(m(:, 3)), ...
        nmed(m(:, 4)), nmed(m(:, 5)), nmed(m(:, 6)), nmed(m(:, 7)));
end
r = @(a, b) nmed(M(:, a, 6)./M(:, b, 6));
mg = sum(M(:, 2, 1) > 3) >= 6 && sum(M(:, 4, 1) > 3) <= 2;
mc = r(1, 2) >= 1.3 && r(3, 4) >= 0.8 && r(3, 4) <= 1.25;
fprintf('  median L*200 ratios: kcs1/kcs8 %.2f; kcn1/kcn8 %.2f; kcn8/kcs1 %.2f (logged)\n', r(1, 2), r(3, 4), r(4, 1));
fprintf('M-gust (kcs8 G>3 in >= 6/10, kcn8 in <= 2/10): %d\nM-claim (kcs1/kcs8 >= 1.3 and kcn1/kcn8 in [0.8, 1.25]): %d\n', mg, mc);
end

function m = nmed(x)
% median over the finite values (Octave has no 'omitnan')
x = x(isfinite(x));
if isempty(x)
    m = NaN;
else
    m = median(x);
end
end
