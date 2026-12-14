function rn_pre_jobs(part, nparts)
%RN_PRE_JOBS Stage RN interim part: every RN flight (all sets of RN_JOBS) on the 15 segments of RN_PRE_SEEDS only;
%   worker part of nparts. The same files as the full run, which skips them later.
rn_jobs(part, nparts, rn_pre_seeds());
end
