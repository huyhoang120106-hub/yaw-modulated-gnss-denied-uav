function tab = p3n_seg_table(file, kind)
%P3N_SEG_TABLE The 150-segment table of data/s3_segments.csv, all 11 columns (stage S5, item W).
%   tab = P3N_SEG_TABLE(file) (default data/s3_segments.csv) is a struct array, one element per segment, with the
%   fields of the header: seed, row, class, vib, source, day, seg, start_sample, u_mean_20m, sigma_u, split.
%   kind 'calibration' (default): only calibration/dev segments are read; the loader errors (p3n_seg_table:split) if any split does
%   not start with 'calibration', and refuses the S8 table by its name before opening it (p3n_seg_table:kind).
%   kind 'test' (P3N_SEG_SET('s8') only, after the release): the file must be s8_segments.csv and every split must start with 'test'.
%   The two kinds never mix (analysis/staged/env/S7_data_criteria.md Section 6).
%   The 2D reader (S3_CELLS) keeps 4 columns and is not changed. Pure file read, no truth, no parameters.
if nargin < 1 || isempty(file)
    file = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'data', 's3_segments.csv');
end
if nargin < 2
    kind = 'calibration';
end
[~, fn, fe] = fileparts(file);
assert(any(strcmp(kind, {'calibration', 'test'})) && strcmp([fn fe], 's8_segments.csv') == strcmp(kind, 'test'), 'p3n_seg_table:kind', ...
    'kind "%s" does not fit the table %s (only s8_segments.csv holds test segments)', kind, [fn fe]);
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
    assert(strncmp(tab(i).split, kind, numel(kind)), 'p3n_seg_table:split', ...
        'row %d: split "%s" is not %s', i, tab(i).split, kind);
end
end
