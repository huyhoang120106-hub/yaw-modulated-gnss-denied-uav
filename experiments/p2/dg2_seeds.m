function s = dg2_seeds()
%DG2_SEEDS Gate DG2 (analysis/staged/env/DG2_criteria.md Section 3): the 64 dev segments that no 3D run has flown, QC-accepted (data/s3_qc.csv, qc_ok = 1)
%   and flyable (rule H, wind_fly.fly_check), by class: light 23, moderate 25, strong 16. Written 2026-12-14 before any DG2 flight by
%   experiments/ml/dg2_segments.py (the file analysis/staged/env/DG2_dev_segments.csv is the same list; test_dg2_eval.py checks both agree).
%   Not in S6_SEEDS / DG (60 seeds), not in RN_PRE_SEEDS (15 + the replaced 92775), not 92801-92850, not 93201-93800, not 94001-94600.
s = [92653 92655 92657 92658 92660 92662 92665 92667 92669 92670 92672 92674 92677 92679 92680 92682 92684 92686 92689 92691 92692 92694 92697 ...   % light     CHECK: the rule above
     92706 92707 92709 92711 92714 92715 92717 92719 92721 92722 92723 92727 92729 92731 92732 92734 92735 92739 92740 92741 92744 92746 92747 92749 92750 ...   % moderate
     92754 92756 92758 92761 92764 92768 92770 92773 92778 92779 92780 92786 92789 92793 92795 92797];   % strong
end
