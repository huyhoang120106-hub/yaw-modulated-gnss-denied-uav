function rn3p_eval(od)
%RN3P_EVAL Stage RN revision 3 preview (RN_criteria.md; diagnosis, not judged): the 2 x 2's KM / Schmidt and loop
%   cells e2cm (PV's honest files, 'e2c' there = e2c + KM, 60 m), e2cm20, e2c60 on PV's 8 segments, against the
%   best of e0p / iaer / vbt. Prints L*_100 / L*_200 and NEES60 per segment and the paired ratios. No flight.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
tmp = tempname(); mkdir(tmp);
src = [dir(fullfile(od, 'pv_seg_*.mat')); dir(fullfile(od, 'dxX*_seg_*cle2c_*.mat')); ...
       dir(fullfile(od, 'rn3p_seg_*_cle2c60_*.mat')); dir(fullfile(od, 'rn3p_seg_*_cle2cm20_*.mat'))];
for i = 1:numel(src)
    nm = regexprep(regexprep(src(i).name, '^dxX\d_', 'pv_'), '^rn3p_', 'pv_');
    system(sprintf('ln -sf "%s" "%s"', fullfile(src(i).folder, src(i).name), fullfile(tmp, nm)));
end
csv = fullfile(tmp, 'rn3p.csv');
ap_export(tmp, csv, [100 200], 'entry', 'pv');
fid = fopen(csv); hd = strsplit(fgetl(fid), ','); fclose(fid);
M = dlmread(csv, ',', 1, 0);
C = textscan(fileread(csv), '%s', 'Delimiter', '\n'); Ls = C{1}(2:end);
fl = cell(numel(Ls), 1);
for i = 1:numel(Ls)
    s = strsplit(Ls{i}, ','); fl{i} = s{2};
end
col = @(n) find(strcmp(hd, n));
seg = [92754 92757 92790 92769 92758 92761 92768 92777];   % CHECK: RN_criteria.md (PV's segments)
comp = {'e0p', 'iaer', 'vbt'};                             % CHECK: PV_criteria.md
fv = {'e2c', 'e2cm20', 'e2c60'};                           % 'e2c' = PV's honest flyer = e2cm
nm_fv = {'e2cm', 'e2cm20', 'e2c60'};
NEES_MAX = 2.1;                                            % CHECK: PV_criteria.md
A = NaN(8, 3, 2); N = NaN(8, 3); B = NaN(8, 2);
fprintf('seg   | L100: e2cm e2cm20 e2c60 best-comp | L200: e2cm e2cm20 e2c60 best-comp | NEES60: e2cm e2cm20 e2c60\n');
for i = 1:8
    for k = 1:3
        A(i, k, 1) = getv(M, fl, col, seg(i), fv{k}, 'L100');
        A(i, k, 2) = getv(M, fl, col, seg(i), fv{k}, 'L200');
        N(i, k) = getv(M, fl, col, seg(i), fv{k}, 'nees60');
    end
    B(i, 1) = max(cellfun(@(f) getv(M, fl, col, seg(i), f, 'L100'), comp));
    B(i, 2) = max(cellfun(@(f) getv(M, fl, col, seg(i), f, 'L200'), comp));
    fprintf('%d | %6.1f %6.1f %6.1f %6.1f | %6.1f %6.1f %6.1f %6.1f | %5.2f %5.2f %5.2f\n', seg(i), ...
            A(i, :, 1), B(i, 1), A(i, :, 2), B(i, 2), N(i, :));
end
Wv = [100 200];
for w = 1:2
    q1 = A(:, 2, w) ./ A(:, 1, w); q2 = A(:, 1, w) ./ A(:, 3, w);
    fprintf('W%d: e2cm20 / e2cm median %.2f (> 1 on %d/8) | e2cm / e2c60 median %.2f (> 1 on %d/8)\n', ...
            Wv(w), median(q1), sum(q1 > 1), median(q2), sum(q2 > 1));
    for k = 1:3
        r = A(:, k, w) ./ B(:, w);
        fprintf('   %-6s / best competitor: r >= 1 on %d/8, median %.2f\n', nm_fv{k}, sum(r >= 1), median(r));
    end
end
fprintf('NEES60 <= %.1f: e2cm %d/8, e2cm20 %d/8, e2c60 %d/8\n', NEES_MAX, sum(N <= NEES_MAX));
end

function v = getv(M, fl, col, s, f, c)
x = M(M(:, 1) == s & strcmp(fl, f), col(c));
if isempty(x), v = NaN; else, v = x(1); end
end
