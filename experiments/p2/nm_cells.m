function [conds, seeds, e_stop, cells, mains, core] = nm_cells(step)
%NM_CELLS Stage NM (analysis/staged/env/NM_criteria.md): the advisor's principle. Normal mission before the loss (no
%   figure-eight, no calibration, no rehearsal); GNSS lost at an unforeseen point; fixed return (nose held); in the
%   GNSS zone a back leg, a figure-eight on which every flyer calibrates its drag, a forward run-up (E1hd / E1hdc
%   rehearse there) and the final pass. step 1 (default): E1h, E1hd, E1hdc (the ablation); step 2: the four
%   strongest competitors and E0 (PX4) on the same seeds. Seeds: dev block I 92601-92650 (new; purpose written
%   in NM_criteria.md before use).
if nargin < 1 || isempty(step)
    step = 1;
end
[c3, ~, e_stop, cells, ~, core] = g3f_cells();
if step == 1
    nm = {'e1h', 'e1hd', 'e1hdc'};
else
    nm = {'iaer', 'iaert', 'vb', 'vbt', 'e0p'};
end
mains = struct('name', nm);
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
rl = struct('Tmin', 60, 'Tmax', 180, 'lag', 20, 'tol', 0.3, 'man', 0, 'cal_man', 0, 'back', 25, ...
    'legs', {{'nm'}}, 'Tfwd', 150, 'loops', [2 4], 'cal_tail', 10, 'until_regain', true, 'ret_max', 120, ...
    'ret_settle', 2);
                                    % revised after step 1 (NM_criteria.md): no GNSS at the stop point -> on back until it
                                    % returns, [s] CHECK at most 120 (600 m); [s] CHECK re-anchored 2 s (10 fixes) after it
                                    % [m/s] CHECK settling tolerance of the flyer's wind estimate at the loop ends (MR);
                                    % return nose held only (fixed, the review); [m] CHECK stop before the edge (MR);
                                    % [s] CHECK back leg / forward run-up (about 4 rehearsals of 30 s); [-] CHECK loops
                                    % min / max (M8); [s] CHECK calibration window tail after the speed-up (as the
                                    % earlier pre-loss window: figure-eight + speed-up + 10 s). Tmin / Tmax / lag: unused
t = c3(1);
t.relearn = rl;
t.normal = true;
t.T_extra = 1000;                   % [s] CHECK: noise draws after the latest loss; the NM mission needs about 815 s at most
                                    % (return ~20 + back leg 155 + figure-eight <= 180 + run-up ~160 + final pass 300)
conds = t([]);
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        c = t;
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
seeds = 92601:92650;                % CHECK: dev block I (new; user 2026-11-24: the advisor's principle, NM_criteria.md)
end
