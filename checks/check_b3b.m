function R = check_b3b()
%CHECK_B3B Stage B3b (analysis/staged/B3b_criteria.md): check R (PCRB-3D vs 2D bound, moderate),
%   V (PIT validity of E0-3D's L* in the PCRB-3D distribution), S (sanity). Check J is
%   tests/test_e3.m.
root = add_project_paths();
Ws = [20 50];
ok = true;
R = struct();
for cls = {'moderate', 'light'}
    F = dir(fullfile(root, 'results', 'p3', ['b3_e0_' cls{1} '_*.mat']));
    U = []; B3 = []; B2 = []; Le = []; pre = []; fin = true; ninf = 0; wall = [];
    for i = 1:numel(F)
        Z = load(fullfile(F(i).folder, F(i).name));
        r = Z.r;
        if r.infeasible
            ninf = ninf + 1;
            continue;
        end
        fb = fullfile(root, 'results', 'p3b', F(i).name);
        if ~exist(fb, 'file')
            continue;
        end
        Y = load(fb);
        b = Y.R;
        j = size(U, 1) + 1;
        for iW = 1:2
            U(j, iW) = mean(b.v*b.B3.T(iW, :) < r.L_e0(iW)); %#ok<AGROW>
        end
        B3(j, :) = b.B3.Lmed(:).'; %#ok<AGROW>
        B2(j, :) = b.B2.Lmed(:).'; %#ok<AGROW>
        Le(j, :) = r.L_e0; %#ok<AGROW>
        pre(j) = r.pre_err; %#ok<AGROW>
        fin = fin && r.finite;
        wall(j) = r.wall; %#ok<AGROW>
    end
    fprintf('%s: %d flights, %d infeasible, wall median %.0f s\n', cls{1}, size(U, 1), ninf, median(wall));
    for iW = 1:2
        pv = sign_p(U(:, iW));
        viol = median(U(:, iW)) > 0.5 && pv < 0.05;
        ok = ok && ~viol;
        fprintf('  W %d: E0-3D L* %.0f m, B3D %.0f m, B2D %.0f m | E0/B3D %.2f | u %.2f (sign p %.2g) -> V %s', ...
            Ws(iW), median(Le(:, iW)), median(B3(:, iW)), median(B2(:, iW)), median(Le(:, iW)./B3(:, iW)), ...
            median(U(:, iW)), pv, ifs(viol, 'VIOLATED', 'ok'));
        if strcmp(cls{1}, 'moderate')
            rr = median(B3(:, iW)./B2(:, iW));
            pr = rr >= 0.80 && rr <= 1.25;
            ok = ok && pr;
            fprintf(' | B3D/B2D %.2f -> R %s', rr, ifs(pr, 'PASS', 'FAIL'));
        end
        fprintf('\n');
    end
    ps = fin && median(pre) <= 3;
    ok = ok && ps;
    fprintf('  S: finite %d, pre-loss horizontal error median %.2f m -> %s\n', fin, median(pre), ifs(ps, 'PASS', 'FAIL'));
    R.(cls{1}) = struct('U', U, 'B3', B3, 'B2', B2, 'Le', Le, 'pre', pre);
end
R.ok = ok;
fprintf('\nB3b (R, V, S; J in tests/test_e3.m): %s\n', ifs(ok, 'PASS', 'FAIL'));
save(fullfile(root, 'results', 'b3b_summary.mat'), 'R', '-v7');
end

function s = ifs(b, a, c)
if b
    s = a;
else
    s = c;
end
end

function p = sign_p(u)
k = sum(u > 0.5);
m = sum(u ~= 0.5);
if m == 0
    p = 1;
    return;
end
q = min(k, m - k);
p = min(1, 2*sum(arrayfun(@(i) nchoosek(m, i), 0:q))/2^m);
end
