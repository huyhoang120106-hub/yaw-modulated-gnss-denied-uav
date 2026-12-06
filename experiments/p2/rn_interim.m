function T = rn_interim(od)
%RN_INTERIM Stage RN interim report (RN_criteria.md, revision 11 "interim"): do RN's flights on the 15 segments of
%   RN_PRE_SEEDS fly as they should? Per set and flyer: flights done / expected, entered, infeasible, median entry time
%   after the loss, wall time; per segment: the spread of the entry time across all flyers (the same wind, revision 8).
%   Descriptive medians of L*200 and NEES60 are printed as INTERIM (15 segments decide nothing; no rule is applied and
%   nothing is changed from them). Truth is used only to score. No flight.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
add_project_paths();
seeds = rn_pre_seeds();
sets = {'rn', 'r4'; 'rnw', 'r4w'; 'rnt05', 'r4t05'; 'rnt2', 'r4t2'; 'rnq', 'r4q'; 'rnqw', 'r4qw'};
W = 200;                            % [m] CHECK: RN's main corridor width
T = struct('set', {}, 'flyer', {}, 'done', {}, 'entered', {}, 'infeas', {}, 'te', {}, 'L', {}, 'nees', {}, 'wall', {});
E = NaN(numel(seeds), 0);           % entry time per segment (rows) and flight (columns)
for is = 1:size(sets, 1)
    conds = s3_cells(sets{is, 1});
    for ic = 1:numel(conds)
        fl = conds(ic).main;
        v = NaN(numel(seeds), 6);   % done, entered, infeasible, entry time, L*200, NEES60
        wl = NaN(numel(seeds), 1);
        for k = 1:numel(seeds)
            f = fullfile(od, sprintf('%s_seg_v5_tdb2a_Y0_cl%s_%d.mat', sets{is, 2}, fl, seeds(k)));
            if ~exist(f, 'file')
                v(k, 1) = 0;
                continue;
            end
            Z = load(f);
            o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
            v(k, 1:3) = [1, ~isempty(o) && o.entered, any(Z.r.infeasible(:))];
            wl(k) = Z.r.wall;
            if v(k, 2) && ~isempty(o.S)
                e = o.S.env;
                te = o.t_entry - Z.r.t_loss;
                kk = find(e.t > te);
                j = find(e.e(2, kk) > W/2, 1);
                if isempty(j), L = e.d(kk(end)); else, L = e.d(kk(j)); end
                qn = oc_nees(e, 1, te, 60);
                v(k, 4:6) = [te, L, qn.nees];
            end
        end
        E(:, end + 1) = v(:, 4); %#ok<AGROW>
        T(end + 1) = struct('set', sets{is, 1}, 'flyer', fl, 'done', sum(v(:, 1)), 'entered', sum(v(:, 2) == 1), ...
            'infeas', sum(v(:, 3) == 1), 'te', med(v(:, 4)), 'L', med(v(:, 5)), ...
            'nees', med(v(:, 6)), 'wall', med(wl)); %#ok<AGROW>
    end
end
n = numel(seeds);
fprintf('RN interim: %d segments %s\n', n, mat2str(seeds));
fprintf('%-6s %-6s | done | entered | infeasible | entry after loss [s] | L*%d med [m] | NEES60 med | wall med [s]\n', 'set', 'flyer', W);
for i = 1:numel(T)
    t = T(i);
    fprintf('%-6s %-6s | %2d/%d | %2d | %2d | %6.1f | %6.0f | %6.2f | %5.0f\n', t.set, t.flyer, t.done, n, t.entered, ...
        t.infeas, t.te, t.L, t.nees, t.wall);
end
sp = max(E, [], 2) - min(E, [], 2);
fprintf('entry-time spread across all flyers per segment [s]: %s (median %.1f)\n', mat2str(round(sp.'), 3), med(sp));
fprintf('flights done %d / %d, entered %d, infeasible %d\n', sum([T.done]), n*numel(T), sum([T.entered]), sum([T.infeas]));
fprintf('INTERIM: 15 of 150 segments; the medians are descriptive, no RN rule is applied and nothing is changed from them.\n');
end

function m = med(x)
% median of the finite values (NaN if none); 'omitnan' is not in Octave
x = x(isfinite(x));
if isempty(x), m = NaN; else, m = median(x); end
end
