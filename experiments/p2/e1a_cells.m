function [conds, seeds, e_stop, train_log, win, core, robust] = e1a_cells()
%E1A_CELLS Stage E1a (analysis/staged/env/E1a_criteria.md): flights of the new estimator E1g (bank member
%   'e1g', passive, on E0's sensor stream; E0 flies), GNSS velocity logged.
%     core    the G1 core cells: turbulent winds x path speed 3, 5, 8 m/s x model base, vp015, vp085
%     robust  5 m/s, the same winds x model vp280, sh08 (as G1) and dp15, dm15 (drag calibration off by
%             +15 / -15 %, the ends of the per-seed draw: estimator D2 = truth x 1.15 / 0.85)
[cg, ~, e_stop, train_log, win, core, rg] = g1_cells();
[cg.bank] = deal({'e1g'});          % CHECK: E1g passive, E0 flies
conds = cg([core, rg]);
core = 1:numel(core);
winds = unique({cg.wind}, 'stable');
t = cg(1);
for m = {'dp15', 'dm15'}
    for iw = 1:numel(winds)
        c = t;
        c.wind = winds{iw};
        c.speed = 5;
        c.model = m{1};
        conds(end + 1) = c; %#ok<AGROW>
    end
end
robust = numel(core) + 1:numel(conds);
seeds = 92125:92132;                % CHECK: new dev seeds (G1 used 92117-92124), 8 per cell as G1
end
