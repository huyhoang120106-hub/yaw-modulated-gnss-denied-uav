function R = check_a1d()
%CHECK_A1D Stage A1d classification (analysis/staged/A1d_criteria.md).
%   Reads results/p2/a1d_<cls>_<seed>.mat (P2_RUN with the shadow); per W: m = median L*_lin
%   (shadow), e = median L*_E0 (S0), b = the A1c bound (d) median (results/a1c_summary.mat,
%   moderate); H-E0 if m >= 0.8 b, H-phys if m <= 1.2 e, else mixed. Paired ratio
%   L*_lin / L*_E0 with a 95 % percentile bootstrap CI (2000, RAND_STREAM(1)).
root = add_project_paths();
Ws = [20 50];
A = load(fullfile(root, 'results', 'a1c_summary.mat'));
bd = median(A.R.B.d);
R = struct();
for cls = {'moderate', 'light'}
    F = dir(fullfile(root, 'results', 'p2', ['a1d_' cls{1} '_*.mat']));
    Le = [];
    Ll = [];
    nf = 0;
    for i = 1:numel(F)
        L = load(fullfile(F(i).folder, F(i).name));
        r = L.r;
        if r.infeasible
            continue;
        end
        j = size(Le, 1) + 1;
        for iW = 1:2
            Le(j, iW) = r.mis.S0(iW).Lc; %#ok<AGROW>
            Ll(j, iW) = r.mis.S0(iW).L_lin; %#ok<AGROW>
        end
        nf = nf + any(~isfinite(Ll(j, :)));
    end
    rs = rand_stream(1);
    U = stream_rand(rs, size(Le, 1), 2000);
    idx = min(size(Le, 1), floor(U*size(Le, 1)) + 1);
    fprintf('\n=== %s: %d seeds, %d with a non-finite shadow result\n', cls{1}, size(Le, 1), nf);
    for iW = 1:2
        q = Ll(:, iW)./max(Le(:, iW), 5);
        bs = sort(arrayfun(@(k) median(q(idx(:, k))), 1:2000));
        m = median(Ll(:, iW));
        e = median(Le(:, iW));
        if strcmp(cls{1}, 'moderate')
            b = bd(iW);
            if m >= 0.8*b
                h = 'H-E0';
            elseif m <= 1.2*e
                h = 'H-phys';
            else
                h = 'mixed';
            end
            fprintf('W %d: shadow %.0f m, E0 %.0f m, bound (d) %.0f m | shadow/E0 %.2f [%.2f, %.2f] | %s\n', ...
                Ws(iW), m, e, b, median(q), bs(50), bs(1950), h);
        else
            fprintf('W %d: shadow %.0f m, E0 %.0f m | shadow/E0 %.2f [%.2f, %.2f] (reported)\n', ...
                Ws(iW), m, e, median(q), bs(50), bs(1950));
        end
    end
    R.(cls{1}) = struct('Le', Le, 'Ll', Ll);
end
save(fullfile(root, 'results', 'a1d_summary.mat'), 'R', '-v7');
end
