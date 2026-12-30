function s = rn_pre_seeds()
%RN_PRE_SEEDS Stage RN, interim part (RN_criteria.md, revision 11, "interim"; the user 2026-12-04: about 500 flights
%   done first for a meeting): 15 of RN's 150 segments, 5 per wind class, each on a different wind day. Rule (fixed
%   before any RN flight): per class, segments sorted by seed, positions round(linspace(1, 50, 5)); a segment whose
%   day is already taken is replaced by the next seed (wrapping) on a new day. Computed from data/s3_segments.csv.
s = [92651 92663 92675 92688 92700 ...   % light    CHECK: the rule above
     92701 92713 92725 92738 92702 ...   % moderate
     92751 92763 92776 92788 92800];     % strong
% 2026-12-14 (WQC.md): 92775 failed wind QC (stuck values, L21) and is replaced by 92776 under the same rule (next
% seed of its class that passes QC, on a day not taken). The interim RN flights of 2026-12-09 used 92775.
end
