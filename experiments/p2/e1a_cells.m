function [cs, ss, ck, sk, e_stop, train_log, win, core, robust] = e1a_cells()
%E1A_CELLS Stage E1a (analysis/staged/env/E1a_criteria.md): flights of the new estimator E1g (bank member
%   'e1g', passive, on E0's sensor stream; E0 flies), GNSS velocity logged.
%   Set K (G2 drag scale, and G1b at 5 m/s): winds x model {base, vp015, vp085} at 5 m/s, N = 50.
%   Set S (G1b at 3 and 8 m/s, and the robust cells): as G1_CELLS without the 5 m/s core cells, N = 8.
%   core / robust: G1b cell lists as indices into [cK, cS3/8 ...] as built by E1A_SUMMARY (by tag).
[cg, ~, e_stop, train_log, win, cg_core, cg_robust] = g1_cells();
v5 = [cg.speed] == 5;
[cg.bank] = deal({'kdall', 'e1g'});   % CHECK: E1g and kdall (A4, reference for G2) passive, E0 flies
ck = cg(cg_core(v5(cg_core)));        % 21 cells: 7 winds x 3 models at 5 m/s
cs = cg([cg_core(~v5(cg_core)), cg_robust]);   % 42 core cells at 3 / 8 m/s + 14 robust cells
sk = 92133:92182;                   % CHECK: new dev seeds, N = 50 (E1_gates.md: G2 at N = 50)
ss = 92125:92132;                   % CHECK: new dev seeds, N = 8 per cell (as G1)
core = cg(cg_core);
robust = cg(cg_robust);
end
