function s = s8_seeds()
%S8_SEEDS The seeds of the S8 test set: every row of data/s8/s8_segments.csv (600 segments, seeds 93201-93800), read from the file, not typed.
%   s = S8_SEEDS() is a 1 x n row in the file's order. P3N_SEG_SET refuses without data/s8/RELEASED (S78_criteria.md Section 20). Pure file read, no truth.
root = add_project_paths();
S = p3n_seg_set('s8', root);
s = [S.tab.seed];
assert(isequal(s, S.cfg.seeds(1):S.cfg.seeds(2)), 's8_seeds:block', 'the S8 table does not hold exactly the seeds %d-%d', S.cfg.seeds(1), S.cfg.seeds(2));
end
