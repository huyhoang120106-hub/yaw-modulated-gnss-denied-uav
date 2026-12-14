function ci_summary(d, out)
%CI_SUMMARY Tables of a GitHub Actions run's flight files (.github/workflows/sim.yml): per file (CSV ci_flights.csv
%   next to OUT: file, prefix, flyer, seed, wall time, whether the final pass entered the denied zone on the flown
%   mission r.mis.mr leg 'nm') and per prefix and flyer (Markdown OUT: n, median and max wall time, entered).
%   The flyer is read from a 2D name <prefix>_..._cl<flyer>_<seed>.mat or a 3D name <tag>_<flyer>_<seed>.mat (P3N_RUN). Octave and MATLAB.
f = dir(fullfile(d, '*.mat'));
n = numel(f);
pre = cell(n, 1);
fl = cell(n, 1);
sd = NaN(n, 1);
w = NaN(n, 1);
en = NaN(n, 1);
for i = 1:n
    Z = load(fullfile(d, f(i).name));
    if ~isfield(Z, 'r') || ~isfield(Z.r, 'wall')
        continue;
    end
    w(i) = Z.r.wall;
    sd(i) = Z.r.seed;
    if isfield(Z.r, 'mis') && isfield(Z.r.mis, 'mr')
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if ~isempty(o)
            en(i) = double(o.entered);
        end
    end
    tok = regexp(f(i).name, '^([^_]+)_.*_cl([^_]+)_\d+\.mat$', 'tokens', 'once');
    if isempty(tok)
        % a 3D file of P3N_RUN: <tag>_<flyer>_<seed>.mat, the flyer name may hold an underscore (e0p_def)
        tok = regexp(f(i).name, '^([^_]+)_(.+)_\d+\.mat$', 'tokens', 'once');
    end
    if isempty(tok)
        tok = {strtok(f(i).name, '_'), '?'};
    end
    pre{i} = tok{1};
    fl{i} = tok{2};
end
k = isfinite(w);
[od, ~] = fileparts(out);
fid = fopen(fullfile(od, 'ci_flights.csv'), 'w');
fprintf(fid, 'file,prefix,flyer,seed,wall_s,entered\n');
for i = find(k).'
    fprintf(fid, '%s,%s,%s,%d,%.1f,%g\n', f(i).name, pre{i}, fl{i}, sd(i), w(i), en(i));
end
fclose(fid);
fid = fopen(out, 'w');
fprintf(fid, '| prefix | flyer | flights | median wall s | max wall s | entered |\n|---|---|---|---|---|---|\n');
key = strcat(pre(k), '|', fl(k));
[u, ~, g] = unique(key);
wk = w(k);
ek = en(k);
for j = 1:numel(u)
    m = g == j;
    p = strsplit(u{j}, '|');
    fprintf(fid, '| %s | %s | %d | %.0f | %.0f | %d |\n', p{1}, p{2}, sum(m), median(wk(m)), max(wk(m)), ...
        sum(ek(m) == 1));
end
fprintf(fid, '\n%d flight file(s); wall time per flight: median %.0f s, mean %.0f s, max %.0f s; total %.1f h\n', ...
    sum(k), median(w(k)), mean(w(k)), max(w(k)), sum(w(k))/3600);
fclose(fid);
fprintf('%d flight file(s), median wall %.0f s\n', sum(k), median(w(k)));
end
