function [conds, conds_a, seeds_a, seeds_b, seed_rep] = envh2_cells()
%ENVH2_CELLS Stage ENV-H2 (analysis/staged/env/ENVH2_criteria.md): ENV-H V0 diagnosis, then ENV-H on new
%   dev seeds, every flight with one BLAS / OpenMP thread.
%     Part A: the E0-flying flights of the two cells whose ENV-H medians did not match ENV-G (steady5,
%             vk05), seeds 92101-92108, flown with the current code (set envh2a) and with the code of
%             4e69234 (set envh2b, no error-split log).
%     Part B: all ENV-H cells (E0 and kdall flying), new dev seeds 92109-92116 (set envh2); the flights
%             of seed_rep flown a second time (set envh2r) for the repeatability check.
[conds, ~, ~] = envh_cells();
conds_a = conds(ismember({conds.wind}, {'steady5', 'vk05'}) & strcmp({conds.main}, 'std'));
seeds_a = 92101:92108;              % ENV-H seeds (Part A)
seeds_b = 92109:92116;              % new dev seeds (Part B, N = 8 per cell as ENV-H)
seed_rep = 92109;                   % Part B repeatability flights
end
