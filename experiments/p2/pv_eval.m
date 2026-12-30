function lab = pv_eval(od)
%PV_EVAL Stage PV (analysis/staged/env/PV_criteria.md): L*_100 / L*_200 of the honest flyer (e2c + KM) against
%   e0p, iaer, vbt on the 8 RQ segments, and the PV label. No flight. The honest flyer's files for 92757, 92777,
%   92761, 92768 are the DX2 rev. 2 flights (dxX2 / X4 / X6 / X8), linked in under the 'pv' prefix.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
tmp = tempname(); mkdir(tmp);
src = [dir(fullfile(od, 'pv_seg_*.mat')); dir(fullfile(od, 'dxX*_seg_*cle2c_*.mat'))];
for i = 1:numel(src)
    nm = regexprep(src(i).name, '^dxX\d_', 'pv_');
    system(sprintf('ln -sf "%s" "%s"', fullfile(src(i).folder, src(i).name), fullfile(tmp, nm)));
end
csv = fullfile(tmp, 'pv.csv');
ap_export(tmp, csv, [100 200], 'entry', 'pv');
fid = fopen(csv); hd = strsplit(fgetl(fid), ','); fclose(fid);
M = dlmread(csv, ',', 1, 0);
C = textscan(fileread(csv), '%s', 'Delimiter', '\n'); Ls = C{1}(2:end);
fl = cell(numel(Ls), 1);
for i = 1:numel(Ls)
    s = strsplit(Ls{i}, ','); fl{i} = s{2};
end
col = @(n) find(strcmp(hd, n));
seg = [92754 92757 92790 92769 92758 92761 92768 92777];   % CHECK: PV_criteria.md
comp = {'e0p', 'iaer', 'vbt'};                             % CHECK: PV_criteria.md
NEES_MAX = 2.1;                                            % CHECK: PV_criteria.md
r1 = NaN(1, 8); r2 = r1; nz = r1;
fprintf('seg   | W100 ours e0p iaer vbt  r | W200 ours e0p iaer vbt  r | cen200 ours | NEES60 ours\n');
for i = 1:8
    g = @(f, c) first(M(M(:, 1) == seg(i) & strcmp(fl, f), col(c)));
    o1 = g('e2c', 'L100'); o2 = g('e2c', 'L200');
    c1 = cellfun(@(f) g(f, 'L100'), comp); c2 = cellfun(@(f) g(f, 'L200'), comp);
    assert(all(isfinite([o1 o2 c1 c2])), 'pv_eval:missing', 'segment %d: a flight is missing', seg(i));
    r1(i) = o1/max(c1); r2(i) = o2/max(c2); nz(i) = g('e2c', 'nees60');
    fprintf('%d | %6.1f %6.1f %6.1f %6.1f %5.2f | %6.1f %6.1f %6.1f %6.1f %5.2f | %d | %5.2f\n', seg(i), o1, c1, ...
        r1(i), o2, c2, r2(i), g('e2c', 'cen200'), nz(i));
end
fprintf('W200: r >= 1 on %d/8, median r %.3f, r < 1 on %d/8; NEES60 <= %.1f on %d/8\n', sum(r2 >= 1), ...
    median(r2), sum(r2 < 1), NEES_MAX, sum(nz <= NEES_MAX));
fprintf('W100: r >= 1 on %d/8, median r %.3f\n', sum(r1 >= 1), median(r1));
if sum(r2 >= 1) >= 6 && median(r2) >= 1.2 && sum(nz <= NEES_MAX) >= 6
    lab = 'PV-lead';
elseif sum(r2 < 1) >= 4
    lab = 'PV-behind';
else
    lab = 'mixed';
end
fprintf('PV label: %s\n', lab);
end

function v = first(v)
if isempty(v)
    v = NaN;
else
    v = v(1);
end
end
