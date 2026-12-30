addpath('checks'); add_project_paths; addpath('experiments/p2');
f = dir('results/env/rhdiag_*_cle1hr_*.mat');
Wv = [20 50];
fprintf('%-46s ch nR  consis | L*20 raw corrV corrVA | L*50 raw corrV corrVA\n', 'flight');
for i = 1:numel(f)
    Z = load(fullfile(f(i).folder, f(i).name));
    if ~isfield(Z.r, 'mis'), continue; end
    e = Z.r.mis.S0(1).env;
    rl = e.reh;
    j = find(strcmp(Z.r.bank, 'e1hr'), 1);
    ev = e.ev(2*j + (1:2), :);
    t = e.t;
    c = rl.choice;
    L = rl.rlog;
    if isempty(L)
        continue;
    end
    n = numel(L);
    use = max(1, n - 4):n;          % the last 5 completed rehearsals
    V = zeros(2, numel(use));
    A = zeros(2, numel(use));
    for u = 1:numel(use)
        E3 = squeeze(L(use(u)).ev(c, :, :));   % 2 x 3 at 10, 20, 30 s
        tc = [10 20 30];
        M = [tc.', tc.'.^2/2];
        B = M\E3.';                 % 2 x 2: [v; a] per axis
        V(:, u) = B(1, :).';
        A(:, u) = B(2, :).';
    end
    v30 = zeros(2, n);
    for u = 1:n
        v30(:, u) = squeeze(L(u).ev(c, :, 3)).'/30;
    end
    consis = norm(mean(v30, 2))/mean(sqrt(sum(v30.^2, 1)));
    vb = mean(v30(:, use), 2);
    ab = mean(A, 2);
    vv = mean(V, 2);
    e0 = sqrt(sum(ev.^2, 1));
    e1 = sqrt(sum((ev - vb*t).^2, 1));
    e2 = sqrt(sum((ev - vv*t - ab*t.^2/2).^2, 1));
    Ls = zeros(3, 2);
    for q = 1:2
        for m = 1:3
            ee = {e0, e1, e2};
            k = find(ee{m} > Wv(q)/2, 1);
            if isempty(k), Ls(m, q) = e.d(end); else, Ls(m, q) = e.d(k); end
        end
    end
    fprintf('%-46s %d %2d  %.2f | %4.0f %4.0f %4.0f | %4.0f %4.0f %4.0f\n', strrep(f(i).name, 'rhdiag_', ''), c, n, consis, Ls(:, 1), Ls(:, 2));
end
