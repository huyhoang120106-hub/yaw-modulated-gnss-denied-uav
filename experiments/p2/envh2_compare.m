function [nid, ntot, dmax] = envh2_compare(set_a, set_b, conds, seeds, od)
%ENVH2_COMPARE Stage ENV-H2: are the flights of two file sets identical?
%   For every (cond, seed) both files are loaded; the flight is identical if the logged branch of the
%   main filter is bit-identical: env.t, env.d, env.e, env.ev, env.Pp of r.mis.S0(1), and the divergence
%   time. Prints one line per flight and returns the count of identical flights, the count compared and
%   the largest |difference| of env.e [m] (0 if identical; Inf if the lengths differ).
if nargin < 5 || isempty(od)
    od = fullfile('results', 'env');
end
fl = {'t', 'd', 'e', 'ev', 'Pp'};
nid = 0;
ntot = 0;
dmax = 0;
for ic = 1:numel(conds)
    c = conds(ic);
    tag = sprintf('%s_v%d_%s_%s_cl%s', c.wind, round(c.speed), c.model, c.yaw, c.main);
    for is = 1:numel(seeds)
        fa = fullfile(od, sprintf('%s_%s_%d.mat', set_a, tag, seeds(is)));
        fb = fullfile(od, sprintf('%s_%s_%d.mat', set_b, tag, seeds(is)));
        if ~exist(fa, 'file') || ~exist(fb, 'file')
            fprintf('  %s %d: missing\n', tag, seeds(is));
            continue;
        end
        A = load(fa);
        B = load(fb);
        ea = A.r.mis.S0(1);
        eb = B.r.mis.S0(1);
        same = isequaln(ea.diverged, eb.diverged);
        for k = 1:numel(fl)
            same = same && isequaln(ea.env.(fl{k}), eb.env.(fl{k}));
        end
        if isequal(size(ea.env.e), size(eb.env.e))
            x = abs(ea.env.e - eb.env.e);
            x(isnan(ea.env.e) & isnan(eb.env.e)) = 0;
            d = max([0, x(:)']);
        else
            d = Inf;
        end
        ntot = ntot + 1;
        nid = nid + same;
        dmax = max(dmax, d);
        s = 'identical';
        if ~same
            s = 'DIFFERENT';
        end
        fprintf('  %s %d: %s, max |e difference| %.3g m\n', tag, seeds(is), s, d);
    end
end
fprintf('%s vs %s: identical %d of %d, max |e difference| %.3g m\n', set_a, set_b, nid, ntot, dmax);
end
