function p2_survival(tag, T_cal)
%P2_SURVIVAL Stage P2 main figure: P(L* >= L) versus L for S1, S2, O3 (and S0), from
%   results/p2_<tag>_summary.mat (CHECK_P2); one panel per class x W, solid L*_cross,
%   dashed L*_return; T_cal (default 40 s). Writes figures/p2_survival_<tag>_T<T_cal>.png.
if nargin < 2
    T_cal = 40;
end
root = add_project_paths();
L = load(fullfile(root, 'results', sprintf('p2_%s_summary.mat', tag)));
c = L.S.cells([L.S.cells.T_cal] == T_cal);
cls = {'light', 'moderate'};
Ws = unique([c.W]);
nm = {'S0', 'S1', 'S2', 'O3'};
col = {[0.6 0.6 0.6], [0.0 0.45 0.74], [0.85 0.33 0.10], [0.47 0.67 0.19]};
fh = figure('Visible', 'off', 'Position', [100 100 900 650]);
k = 0;
for ic = 1:2
    for iW = 1:numel(Ws)
        k = k + 1;
        subplot(2, numel(Ws), k);
        hold on;
        for ty = {'Lc', 'Lr'}
            q = c(strcmp({c.cls}, cls{ic}) & [c.W] == Ws(iW) & strcmp({c.type}, ty{1}));
            if isempty(q)
                continue;
            end
            ls = '-';
            if strcmp(ty{1}, 'Lr')
                ls = '--';
            end
            for j = 1:numel(nm)
                x = sort(q.L.(nm{j}));
                x = x(isfinite(x));
                stairs([0; x(:)], [1; 1 - (1:numel(x))'/numel(x)], ls, 'Color', col{j}, 'LineWidth', 1.2);
            end
        end
        title(sprintf('%s, W = %d m, T_{cal} = %d s', cls{ic}, Ws(iW), T_cal));
        xlabel('L [m]');
        ylabel('P(L^* \geq L)');
        grid on;
        if k == 1
            legend(nm, 'Location', 'northeast');
        end
    end
end
print(fh, fullfile(root, 'figures', sprintf('p2_survival_%s_T%d.png', tag, T_cal)), '-dpng', '-r120');
close(fh);
end
