function s = s6_seeds()
%S6_SEEDS Stage S6 (analysis/staged/env/S6_criteria.md Section 2): the 60 dev segments of the 3D pilot on dev segments, 20 per wind class,
%   computed on 2026-12-14 before any S6 flight. Rule: from the 128 segments of data/s3_segments.csv that are QC-accepted (data/s3_qc.csv,
%   qc_ok = 1) and not in RN_PRE_SEEDS, per class the accepted non-interim segments sorted by seed, positions round(linspace(1, n, 20));
%   a segment whose day is already taken inside the class is replaced by the next seed (wrapping) on a new day. 51 distinct days.
%   Not in RN_PRE_SEEDS (S5 5f / 5g), 92801-92850 (S5 unit tests), the calibration (94001-94600) or the test (93201-93800) seeds.
% 2026-12-14, before any S6 flight: 92765 -> 92766 and 92774 -> 92777 (flyability rule H of S7_data_criteria.md, applied to S6
% too; replacement by the same rule as above, QC- and H-passing, new day).
s = [92652 92654 92656 92659 92661 92664 92666 92668 92671 92673 92676 92678 92681 92683 92685 92687 92690 92693 92695 92698 ...   % light    CHECK: the rule above
     92703 92705 92708 92710 92712 92716 92718 92720 92724 92726 92728 92730 92733 92736 92737 92742 92743 92745 92748 92704 ...   % moderate
     92752 92755 92757 92760 92762 92766 92767 92769 92771 92777 92781 92783 92784 92785 92790 92791 92794 92796 92798 92799];    % strong
end
