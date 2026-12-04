function [conds, seeds, e_stop, cells, mains] = s3_cells(which)
%S3_CELLS PLAN_v5 S3 (analysis/staged/env/S3_criteria.md): E2 in the real estimator on measured wind segments.
%   The NM mission (NM_CELLS(1) settings) with the truth drag law per seed (tdb2a); the wind of each seed is its
%   segment of data/s3_segments.csv (data/s3_wind.mat), with the segment's vibration group. Flyers: E2, E1h,
%   E1hd, E0 (PX4), IAE-R, IAE-R(s), VB, VB(s), and E1h with q x 10 (RC's best constant, a reference). Seeds: dev block J 92651-92800 (one per segment).
%     cells  the segment classes (for the summary). s3_cells('extra'): the flyer added after the run had started
%     (e2d: E2 + E1hd's rehearsal drift correction; logged, not judged). s3_cells('e2o'): stage S3b's flyer
%     (analysis/staged/env/S3b_criteria.md), E2 v2 with its law from the observed wind, on the same segments and seeds.
%     s3_cells('oracle'): stage OB's two oracles on E2 v2 (O-init e2oi, O-full e2of; OB_criteria.md), bound only.
[c1, ~, e_stop] = nm_cells(1);
root = add_project_paths();
T = textscan(fileread(fullfile(root, 'data', 's3_segments.csv')), '%f %f %s %s %s %s %f %f %f %f %s', ...
    'Delimiter', ',', 'HeaderLines', 1);
tab = struct('seed', num2cell(T{1}), 'row', num2cell(T{2}), 'cls', T{3}, 'vib', T{4});
seeds = T{1}.';
cells = struct('wind', {'light', 'moderate', 'strong'});
nm = {'e2', 'e1h', 'e1hd', 'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e1hqw10'};   % e1hqw10: RC's best constant (added before any S3 flight)
if nargin >= 1 && strcmp(which, 'extra')
    nm = {'e2d'};                   % added after the S3 run had started (logged only): E2 + E1hd's drift correction
elseif nargin >= 1 && strcmp(which, 'e2o')
    nm = {'e2o'};                   % stage S3b (after S3's G1 FAIL; the user chose PLAN_v5 Section 8 option b)
elseif nargin >= 1 && strcmp(which, 'rn')
    nm = {'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e2o', 'e2c', 'e2cm', 'e2c60', 'e0cm'};   % stage RN (RN_criteria.md): every flyer
                                    % (revision 3: + e2cm, e2c60, e2cm20, the 2 x 2 of claim form x figure-eight width;
                                    % revision 4: + e0cm, e2cm without E2's law, the ablation of the mechanism;
                                    % revision 11, the user 2026-12-04: e2k1, e2k8, e2bc, e2cm20 dropped, they decide
                                    % nothing since OURS was frozen (set claims, bias re-init, the 20 m loop))
                                    % re-flown on the fixed base; the competitors and E2 v2 on the NM mission as before, the
                                    % E2 YC family on the YC mission (set per flyer below)
elseif nargin >= 1 && strcmp(which, 'rnw')
    nm = {'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e2o'};   % stage RN revision 5 (the user 2026-12-04: "cho cách thuật toán kia
                                    % chạy rộng ra"; "sao ko cho nó quay đầu"): the competitors and E2 v2 on OUR flight path
                                    % (60 m figure-eight with its heading changes), own last-loop calibration as published; files rnw_*
elseif nargin >= 1 && any(strcmp(which, {'rnt05', 'rnt2'}))
    nm = {'iaer', 'iaert', 'vb', 'vbt'};   % stage RN revision 7 (the user 2026-12-04, "Cả 4"): the noise-adaptive
                                    % competitors on our path (as rnw) with their memory x 0.5 / x 2 (AKF_MEMORY), so each
                                    % keeps its best of three memories, chosen on these dev segments as ours was; files rnt05_* / rnt2_*
elseif nargin >= 1 && strcmp(which, 'rnq')
    nm = {'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e0cm'};   % stage RN revision 10 (revision 11: + the 4 noise-adaptive
                                    % competitors, which adapt R only and keep q fixed) (the user 2026-12-04, "Bay cả hai giá trị"): E0's mean-wind random
                                    % walk at PX4's default EKF2_WIND_NSD instead of the unsourced 0.01; e0p on the NM mission,
                                    % e0cm on ours (per flyer below); each competitor keeps its better q, LAW must hold against
                                    % both e0cm; files r4q_*
elseif nargin >= 1 && strcmp(which, 'rnqw')
    nm = {'e0p', 'iaer', 'iaert', 'vb', 'vbt'};   % stage RN revision 10 / 11: the competitors on our path (as rnw) with
                                    % q at PX4's default; files r4qw_*
elseif nargin >= 1 && strcmp(which, 'cfa')
    nm = {'e2c'};                   % stage CF method 2: E2 YC with the self-sized figure-eight (CF_criteria.md, revision 2)
elseif nargin >= 1 && strcmp(which, 'rns')
    nm = {'e2cm', 'vbt'};           % stage RN sweep: ours (revision 3: e2cm, the PV-lead flyer) and the strongest competitor, drag noise swept (RNS_JOBS)
elseif nargin >= 1 && strcmp(which, 'rnc')
    nm = {'e2cf', 'e2k4'};          % stage RN sweep: the claimed drag uncertainty 2 / 4 % on the fixed base (with RN's 1 / 8 % / own)
elseif nargin >= 1 && strcmp(which, 'br')
    nm = {'e2b1', 'e2b2', 'e2b8'};  % stage BR (analysis/staged/env/BR_criteria.md): bias re-initialised at the calibration
elseif nargin >= 1 && strcmp(which, 'ks')
    nm = {'e2k1', 'e2k4', 'e2k8'};  % stage KS (analysis/staged/env/KS_criteria.md): the claimed drag uncertainty swept
elseif nargin >= 1 && strcmp(which, 'ycd')
    nm = {'e2cf', 'e2oy'};          % stage YD (analysis/staged/env/YD_criteria.md): diagnosis of YC's strong-wind gap
elseif nargin >= 1 && any(strcmp(which, {'e2c', 'yc'}))
    nm = {'e2c'};                   % stage YC (analysis/staged/env/YC_criteria.md): E2 + whole-series calibration on the YC figure-eight
    if strcmp(which, 'yc')
        nm = {'e2c', 'e2o', 'vbt', 'iaert'};   % stage YC fairness: every flyer on the YC mission, own calibrations
    end
elseif nargin >= 1 && strcmp(which, 'e2m')
    nm = {'e2m'};                   % stage DM (analysis/staged/env/DM_criteria.md): E2 v2 with the mixed-form drag calibration
elseif nargin >= 1 && strcmp(which, 'e2r')
    nm = {'e2r'};                   % stage V4 (analysis/staged/env/V4_criteria.md): E2 v4, E2 v3 + re-observation
elseif nargin >= 1 && strcmp(which, 'e2s')
    nm = {'e2s'};                   % stage V3 (analysis/staged/env/V3_criteria.md): E2 v3, E2 v2 + loss smoothing
elseif nargin >= 1 && strcmp(which, 'osplit')
    nm = {'e2od', 'e2ow'};          % stage OS (analysis/staged/env/OS_criteria.md): O-init split (drag / state at the loss)
elseif nargin >= 1 && strcmp(which, 'oracle')
    nm = {'e2oi', 'e2of'};          % stage OB (analysis/staged/env/OB_criteria.md): the two oracles on E2 v2, bound only
end
mains = struct('name', nm);
t = c1(1);
cs = cell(1, numel(nm));
for im = 1:numel(nm)
    c = t;
    c.wind = 'seg';
    c.speed = 5;
    c.model = 'tdb2a';
    c.main = nm{im};
    c.bank = nm(im);
    c.seg_table = tab;
    c.seg_bank = fullfile('data', 's3_wind.mat');
    ycm = nargin >= 1 && any(strcmp(which, {'e2c', 'yc', 'ycd', 'ks', 'br', 'cfa'}));   % cfa: stage CF method 2
    if nargin >= 1 && any(strcmp(which, {'rn', 'rnq'}))   % rnq: revision 10 (e0cm on our mission, e0p on NM, as in rn)
        ycm = any(strcmp(nm{im}, {'e2c', 'e2k1', 'e2k8', 'e2bc', 'e2cm', 'e2c60', 'e2cm20', 'e0cm'}));   % stage RN: the YC mission for the E2 YC family only
    end
    if nargin >= 1 && any(strcmp(which, {'rns', 'rnc'}))
        ycm = ~strcmp(nm{im}, 'vbt');   % the E2 YC family on the YC mission, the competitor on NM (as published)
    end
    if ycm
        c.relearn.f8_yaw = true;    % stage YC: heading changes in the calibration figure-eight (90 deg, 2 cycles per loop)
        c.relearn.f8_amp = 20;      % [m] CHECK: stage YC, the calibration figure-eight's half width (the planted test's
                                    % passing variant, DM_criteria.md; the designed one is 10 m)
        c.relearn.cal_all = true;   % stage YC: calibrate on all figure-eight loops
        if any(strcmp(nm{im}, {'e2cm', 'e2c60', 'e0cm'}))
            c.relearn.f8_amp = 60;  % [m] CHECK: stage RN revision 3, the widest figure-eight flown feasible (CF F1; the
                                    % safety cap of CF method 2), as PV's honest flyer (PV_criteria.md)
        end
    end
    if nargin >= 1 && any(strcmp(which, {'rn', 'rnw', 'rnt05', 'rnt2', 'rns', 'rnc', 'rnq', 'rnqw'}))
        c.relearn.loops = [4 4];    % [-] CHECK: stage RN revision 8 (the user 2026-12-04): every flyer flies 4 figure-eight
                                    % loops (the NM rule's largest), so on one segment all enter at about the same time and
                                    % meet the same wind; the settling rule (2-4 loops on the flyer's own wind estimate)
                                    % let a flyer with a noisier estimate wait for calmer wind
    end
    if nargin >= 1 && any(strcmp(which, {'rnt05', 'rnt2'}))
        c.akf_mem = str2double(strrep(which(4:end), '05', '0.5'));   % [-] CHECK: RN revision 7, memory x 0.5 / x 2
    end
    if nargin >= 1 && any(strcmp(which, {'rnq', 'rnqw'}))
        c.q_wbar = 0.05;            % [m/s/sqrt(s)] SOURCE: PX4 EKF2_WIND_NSD default 0.05 (m/s^2)/sqrt(Hz), "when unaided, the
                                    % wind estimate uncertainty (1-sigma) increases by this amount every second" (refs PX4d,
                                    % EK_audit.md); replaces params_default e.q_wbar (0.01, ASSUMPTION) for this set only
    end
    if nargin >= 1 && any(strcmp(which, {'rnw', 'rnt05', 'rnt2', 'rnqw'}))
        c.relearn.f8_amp = 60;      % [m] CHECK: stage RN revision 5, the same half width as e2cm / e0cm
        c.relearn.f8_yaw = true;    % revision 5b: the same heading changes as e2cm / e0cm (the path is shared; the
                                    % all-loop calibration, E2's law and the KM claim stay ours)
    end
    if nargin >= 1 && strcmp(which, 'cfa')
        % stage CF method 2 (the user 2026-12-02: "để nó tự ước lượng và chọn cỡ vòng"): the first loop as YC's, each
        % next one wider only while it adds more than data (F8_ADAPT in WPN_SIMULATE)
        c.relearn.f8_adapt = struct( ...
            'grow', 1.5, ...        % [-] NUMERIC: half width x this per widening (20 -> 30 -> 45 -> 60 m)
            'max', 60, ...          % [m] CHECK: the widest loop, the largest flown feasible (CF F1, 2 segments)
            'max_loops', 5);        % [-] NUMERIC: loops at most (the settling rule's 4, plus one)
    end
    cs{im} = c;
end
conds = [cs{:}];
end
