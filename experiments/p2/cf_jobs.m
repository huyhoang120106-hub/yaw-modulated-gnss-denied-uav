function cf_jobs(part, nparts)
%CF_JOBS Stage CF (analysis/staged/env/CF_criteria.md): RN's cells for E2 YC (e2c, its own claim) and the set-claim
%   reference (e2k1) flown first, on S3's 150 segments and seeds; worker part of nparts. The files carry the
%   calibration's full input (S.env.e1cal.dat), read by CF_EXPORT. Same prefix as RN (rn_*): RN_JOBS skips them.
[conds, seeds, e_stop] = s3_cells('rn');
conds = conds(ismember({conds.main}, {'e2c', 'e2k1'}));   % since RN revision 11 (2026-12-04) e2k1 is not in RN's cells: this flies e2c only
env_run(part, nparts, 'rn', conds, seeds, {}, e_stop, [], []);
end
