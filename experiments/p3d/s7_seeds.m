function s = s7_seeds()
%S7_SEEDS The seeds of the S7 calibration set: every row of data/s7/s7_segments.csv (600 segments, seeds 94001-94600), read from the file, not typed.
%   s = S7_SEEDS() is a 1 x n row in the file's order. Calibration/dev segments only (P3N_SEG_TABLE refuses any other split). Pure file read, no truth.
root = add_project_paths();
S = p3n_seg_set('s7', root);
s = [S.tab.seed];
end
