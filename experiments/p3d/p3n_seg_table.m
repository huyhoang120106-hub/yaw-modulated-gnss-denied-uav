function tab = p3n_seg_table(file)
%P3N_SEG_TABLE The 150-segment table of data/s3_segments.csv, all 11 columns (stage S5, item W).
%   tab = P3N_SEG_TABLE(file) (default data/s3_segments.csv) is a struct array, one element per segment, with the
%   fields of the header: seed, row, class, vib, source, day, seg, start_sample, u_mean_20m, sigma_u, split.
%   Only calibration/dev segments are read: the loader errors (p3n_seg_table:split) if any split does not start with
%   'calibration' (the bank's test days are not in this file and must never be read before S8).
%   The 2D reader (S3_CELLS) keeps 4 columns and is not changed. Pure file read, no truth, no parameters.
if nargin < 1 || isempty(file)
    file = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'data', 's3_segments.csv');
end
txt = fileread(file);
cols = {'seed', 'row', 'class', 'vib', 'source', 'day', 'seg', 'start_sample', 'u_mean_20m', 'sigma_u', 'split'};
hdr = strtrim(strsplit(strtrim(txt(1:find(txt == char(10), 1) - 1)), ','));
assert(isequal(hdr, cols), 'p3n_seg_table:header', 'header of %s is not the 11 expected columns (%s)', file, strjoin(cols, ','));
T = textscan(txt, '%f %f %s %s %s %f %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
n = numel(T{1});
for j = 1:numel(T)
    assert(numel(T{j}) == n, 'p3n_seg_table:format', 'column %d has %d of %d values', j, numel(T{j}), n);
end
tab = struct('seed', num2cell(T{1}), 'row', num2cell(T{2}), 'class', T{3}, 'vib', T{4}, 'source', T{5}, ...
    'day', num2cell(T{6}), 'seg', num2cell(T{7}), 'start_sample', num2cell(T{8}), ...
    'u_mean_20m', num2cell(T{9}), 'sigma_u', num2cell(T{10}), 'split', T{11});
tab = tab(:).';
for i = 1:n
    assert(strncmp(tab(i).split, 'calibration', numel('calibration')), 'p3n_seg_table:split', ...
        'row %d: split "%s" is not calibration/dev', i, tab(i).split);
end
end
