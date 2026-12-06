function n = nrel_m5_convert(day_dir, out_csv, names)
%NREL_M5_CONVERT NREL NWTC M5 20 Hz .mat files of one day -> MoTUS-format CSV (Stage P1).
%   NREL_M5_CONVERT(day_dir) lists the variables of the first .mat file in day_dir (inspect
%   mode): the variable names are NOT assumed here, they must be read from a real file.
%   n = NREL_M5_CONVERT(day_dir, out_csv, names) concatenates all .mat files of day_dir in
%   name (time) order and writes out_csv with one row per 20 Hz sample:
%       a, b, valid
%   the two horizontal wind components [m/s] and valid = 1 if both are finite (0 rows hold
%   the linearly interpolated value, as in wpn_motus_convert.py). names is a struct with
%   either fields u, v (names of the two horizontal sonic components) or fields speed, dir
%   (horizontal speed and the direction the wind comes from, deg). A variable stored as a
%   struct with a field 'val' is read from that field. The components keep the sonic's own
%   horizontal axes (a constant rotation from North-East, which the classification and the 2D
%   wind input do not need; same limitation as MoTUS). Returns the number of samples.
files = dir(fullfile(day_dir, '*.mat'));
assert(~isempty(files), 'no .mat file in %s', day_dir);
[~, k] = sort({files.name});
files = files(k);
if nargin < 2
    S = load(fullfile(day_dir, files(1).name));
    f = fieldnames(S);
    fprintf('%s: %d variables\n', files(1).name, numel(f));
    for i = 1:numel(f)
        x = S.(f{i});
        if isstruct(x)
            fprintf('  %-40s struct: %s\n', f{i}, strjoin(fieldnames(x)', ', '));
        else
            fprintf('  %-40s %s %s\n', f{i}, class(x), mat2str(size(x)));
        end
    end
    n = 0;
    return
end
A = [];
for i = 1:numel(files)
    S = load(fullfile(day_dir, files(i).name));
    if isfield(names, 'u')
        a = getv(S, names.u);
        b = getv(S, names.v);
    else
        s = getv(S, names.speed);
        d = getv(S, names.dir)*pi/180;
        a = -s.*cos(d);
        b = -s.*sin(d);
    end
    A = [A; a(:) b(:)]; %#ok<AGROW>
end
ok = all(isfinite(A), 2);
assert(any(ok), 'no valid sample');
t = (1:size(A, 1))';
for j = 1:2
    A(~ok, j) = interp1(t(ok), A(ok, j), t(~ok), 'linear', 'extrap');
end
fid = fopen(out_csv, 'w');
fprintf(fid, '%.3f,%.3f,%d\n', [A double(ok)]');
fclose(fid);
n = size(A, 1);
fprintf('%s: %d samples, %d invalid\n', out_csv, n, sum(~ok));
end

function x = getv(S, name)
assert(isfield(S, name), 'variable %s not in file (run inspect mode)', name);
x = S.(name);
if isstruct(x)
    x = x.val;
end
x = double(x);
end
