function env_matlab_run(stage, part, nparts)
%ENV_MATLAB_RUN Run the ENV stages in MATLAB R2022b (or Octave), resumable, with the gates of
%   analysis/PLAN_ENV.md: ENV0a (checks K1-K8) -> ENV0b (training flights, networks, checks N2-N3)
%   -> ENV1 (dev envelope, 2350 flights) -> ENV1 summary. A stage starts only after the previous
%   gate PASSED (CHECK_ENV0A / CHECK_ENV0B error on FAIL and stop the run).
%   stage  'env0a' | 'env0b' | 'env1' | 'summary' | 'all' (all four in order) | 'env1b' | 'summary1b'
%          | 'env1c' | 'summary1c' | 'env1d' | 'summary1d' | 'g1' | 'summaryg1' | 'e1a' | 'summarye1a' | 'g3' | 'summaryg3' | 'g1c' | 'summaryg1c' | 'dr' | 'summarydr' | 'g3b' | 'summaryg3b' | 'g3c' | 'summaryg3c' | 'g3d' | 'summaryg3d' | 'o2' | 'summaryo2' | 'o4' | 'summaryo4' | 'oh' | 'summaryoh' | 'v3' | 'summaryv3' | 'v4' | 'summaryv4' | 'os' | 'dcexport' | 'dm' | 'summarydm' | 'yc' | 'summaryyc' | 'yd' | 'summaryyd' | 'ks' | 'summaryks' | 'br' | 'summarybr' | 'rn' | 'summaryrn' | 'rnpre' | 'summaryrnpre' | 'cf' | 'summarycf' | 'cfrefit' | 'rns' | 'summaryrns' | 'ohr' | 'summaryohr' | 'g3f' | 'summaryg3f' | 'sc' | 'summarysc' | 'g3e' | 'summaryg3e' | 'rt' | 'summaryrt' | 'ce' | 'summaryce' | 'ab' | 'summaryab' | 'rh' | 'summaryrh' | 'rhg' | 'summaryrhg' | 'rd' | 'summaryrd' | 're' | 'summaryre' | 'ce2' | 'summaryce2' | 'ce3' | 'summaryce3' | 'yr' | 'summaryyr' | 'mr' | 'summarymr' | 'm8' | 'summarym8' | 'nm' | 'nm2' | 'summarynm' | 'summaryoc' | 'rc' | 'summaryrc' | 's3' | 's3d' | 'summarys3' | 's3b' | 'summarys3b' | 'diags3b' | 'summarysd' | 'sdsweep' | 'sdrank' | 'ob' | 'summaryob' | 'apexport' | 'tddiag' | 'lhexport' | 'v3' | 'summaryv3'
%   part, nparts (optional): run only worker part of nparts of each flight stage, for several MATLAB
%     sessions side by side (start one per core: env_matlab_run('env1', p, N), p = 1..N; then
%     env_matlab_run('summary') in one session). Without them: parfor over the local pool when the
%     Parallel Computing Toolbox is installed, else one serial worker.
%   Run from the repository root. Data: results/wpn_motus/motus_<day>_anem7.csv (+ .mat cache) for the
%   calibration/dev days of data/motus_days.csv, and results/p2/wfip2_cal_{moderate,strong}.csv.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root, 'checks'));
addpath(fullfile(root, 'experiments', 'p2'));
add_project_paths();
od = fullfile(root, 'results', 'env');
if strcmp(stage, 'all')
    for s = {'env0a', 'env0b', 'env1', 'summary'}
        env_matlab_run(s{1});
    end
    return;
end
manual = nargin >= 3;
if ~manual
    part = 1;
    nparts = 1;
end
switch stage
    case 'env0a'
        flights(@env0a_jobs, manual, part, nparts);
        if ~manual
            check_env0a(od);                % errors on FAIL: nothing after it runs
        end
    case 'env0b'
        flights(@env_nn_jobs, manual, part, nparts);
        if manual
            return;                         % training, check flights and check: run without part / nparts
        end
        for law = {'base', 'sh08'}
            if ~exist(fullfile(od, ['nn_' law{1} '.mat']), 'file')
                env_nn_train(law{1});
            end
        end
        flights(@env0b_jobs, false, 1, 1);
        check_env0b(od);
    case 'env1'
        flights(@env1_jobs, manual, part, nparts);
    case 'summary'
        env1_summary('env1');
    case 'env1b'
        flights(@env1b_jobs, manual, part, nparts);   % stage ENV1b (ENV1b_criteria.md); summary: 'summary1b'
    case 'summary1b'
        env1b_summary('env1b');
    case 'env1c'
        flights(@env1c_jobs, manual, part, nparts);   % stage ENV1c (ENV1c_criteria.md); summary: 'summary1c'
    case 'summary1c'
        env1c_summary('env1c');
    case 'env1d'
        flights(@env1d_jobs, manual, part, nparts);   % stage ENV1d, closed loop (ENV1d_criteria.md); summary: 'summary1d'
    case 'summary1d'
        env1d_summary();
    case 'g1'
        flights(@g1_jobs, manual, part, nparts);      % stage G1 (analysis/staged/env/G1_criteria.md); summary: 'summaryg1'
    case 'summaryg1'
        g1_summary();
    case 'e1a'
        flights(@e1a_jobs, manual, part, nparts);     % stage E1a (analysis/staged/env/E1a_criteria.md); summary: 'summarye1a'
    case 'summarye1a'
        e1a_summary();
    case 'g3'
        flights(@g3_jobs, manual, part, nparts);      % stage G3 (analysis/staged/env/G3_criteria.md); summary: 'summaryg3'
    case 'summaryg3'
        g3_summary();
    case 'g1c'
        flights(@g1c_jobs, manual, part, nparts);     % stage G1c (analysis/staged/env/G1c_criteria.md); summary: 'summaryg1c'
    case 'summaryg1c'
        g1c_summary();
    case 'dr'
        flights(@dr_jobs, manual, part, nparts);      % stage DR (analysis/staged/env/DR_criteria.md); summary: 'summarydr'
    case 'summarydr'
        dr_summary();
    case 'g3b'
        flights(@g3b_jobs, manual, part, nparts);     % stage G3b (analysis/staged/env/G3b_criteria.md); summary: 'summaryg3b'
    case 'summaryg3b'
        g3b_summary();
    case 'g3c'
        flights(@g3c_jobs, manual, part, nparts);     % stage G3c (analysis/staged/env/G3c_criteria.md); summary: 'summaryg3c'
    case 'summaryg3c'
        g3c_summary();
    case 'g3d'
        flights(@g3d_jobs, manual, part, nparts);     % stage G3d (analysis/staged/env/G3d_criteria.md); summary: 'summaryg3d'
    case 'summaryg3d'
        g3d_summary();
    case 'o2'
        flights(@o2_jobs, manual, part, nparts);      % stage O2 (analysis/staged/env/O2_criteria.md); summary: 'summaryo2'
    case 'summaryo2'
        o2_summary();
    case 'o4'
        flights(@o4_jobs, manual, part, nparts);      % stage O4 (analysis/staged/env/O4_criteria.md); summary: 'summaryo4'
    case 'summaryo4'
        o4_summary();
    case 'oh'
        flights(@oh_jobs, manual, part, nparts);      % stage OH (analysis/staged/env/OH_criteria.md); summary: 'summaryoh'
    case 'summaryoh'
        oh_summary();
    case 'v3'
        flights(@v3_jobs, manual, part, nparts);      % stage V3 (analysis/staged/env/V3_criteria.md); summary: 'summaryv3'
    case 'summaryv3'
        v3_summary();
    case 'ohr'
        flights(@ohr_jobs, manual, part, nparts);     % stage OHR (analysis/staged/env/OHR_criteria.md); summary: 'summaryohr'
    case 'summaryohr'
        ohr_summary();
    case 'g3f'
        flights(@g3f_jobs, manual, part, nparts);     % stage G3f (analysis/staged/env/G3f_criteria.md); summary: 'summaryg3f'
    case 'summaryg3f'
        g3f_summary();
    case 'sc'
        flights(@sc_jobs, manual, part, nparts);      % stage SC (analysis/staged/env/SC_criteria.md); summary: 'summarysc'
    case 'summarysc'
        sc_summary();
    case 'rh'
        flights(@rh_jobs, manual, part, nparts);      % stage RH development (analysis/staged/env/RH_criteria.md); summary: 'summaryrh'
    case 'summaryrh'
        rh_summary('dev');
    case 'rd'
        flights(@rd_jobs, manual, part, nparts);      % stage RD development (analysis/staged/env/RD_criteria.md); summary: 'summaryrd'
    case 'summaryrd'
        rh_summary('rd');
    case 're'
        flights(@re_jobs, manual, part, nparts);      % stage RE development (analysis/staged/env/RE_criteria.md); summary: 'summaryre'
    case 'summaryre'
        rh_summary('re');
    case 'ce2'
        flights(@ce2_jobs, manual, part, nparts);     % stage CE2 (analysis/staged/env/CE2_criteria.md); summary: 'summaryce2'
    case 'summaryce2'
        ce_summary([], 'g3f', 'ce2', [], struct('test_set', 'rd', 'test_name', 'e1hd', 'test_label', 'E1hd', ...
            'oracle_cells', @ce2_cells));
    case 'ce3'
        flights(@ce3_jobs, manual, part, nparts);     % stage CE3 (analysis/staged/env/CE3_criteria.md); summary: 'summaryce3'
    case 'summaryce3'
        ce3_summary();
    case 'yr'
        flights(@yr_jobs, manual, part, nparts);      % stage YR (analysis/staged/env/YR_criteria.md); summary: 'summaryyr'
    case 'summaryyr'
        yr_summary();
    case 'mr'
        flights(@mr_jobs, manual, part, nparts);      % stage MR (analysis/staged/env/MR_criteria.md); summary: 'summarymr'
    case 'summarymr'
        mr_summary();
    case 'm8'
        flights(@m8_jobs, manual, part, nparts);      % stage M8 (analysis/staged/env/M8_criteria.md); summary: 'summarym8'
    case 'summarym8'
        m8_summary();
    case 'nm'
        flights(@nm_jobs, manual, part, nparts);      % stage NM step 1 (analysis/staged/env/NM_criteria.md); summary: 'summarynm'
    case 'nm2'
        flights(@nm2_jobs, manual, part, nparts);     % stage NM step 2 (competitors and E0), only after step 1 is read
    case 'summarynm'
        nm_summary();
    case 'rc'
        flights(@rc_jobs, manual, part, nparts);      % stage RC (analysis/staged/env/RC_criteria.md); summary: 'summaryrc'
    case 'summaryrc'
        rc_summary();
    case 's3'
        flights(@s3_jobs, manual, part, nparts);      % PLAN_v5 S3 (analysis/staged/env/S3_criteria.md); summary: 'summarys3'
    case 's3d'
        flights(@s3d_jobs, manual, part, nparts);     % S3's added comparison flyer e2d (after the S3 run); summary: 'summarys3'
    case 'summarys3'
        s3_summary();
    case 's3b'
        flights(@s3b_jobs, manual, part, nparts);     % stage S3b, E2 v2 (analysis/staged/env/S3b_criteria.md); summary: 'summarys3b'
    case 'summarys3b'
        s3b_summary();
    case 'ob'
        flights(@ob_jobs, manual, part, nparts);      % stage OB, the oracle performance bound (analysis/staged/env/OB_criteria.md); summary: 'summaryob'
    case 'summaryob'
        ob_summary();
    case 'v3'
        flights(@v3_jobs, manual, part, nparts);      % stage V3, E2 v3 (analysis/staged/env/V3_criteria.md); summary: 'summaryv3'
    case 'summaryv3'
        v3_summary();
    case 'v4'
        flights(@v4_jobs, manual, part, nparts);      % stage V4, E2 v4 (analysis/staged/env/V4_criteria.md); summary: 'summaryv4'
    case 'summaryv4'
        v3_summary([], 'e2r');
    case 'os'
        flights(@os_jobs, manual, part, nparts);      % stage OS (analysis/staged/env/OS_criteria.md); then 'lhexport' and send lh_features.csv
    case 'dm'
        flights(@dm_jobs, manual, part, nparts);      % stage DM (analysis/staged/env/DM_criteria.md); summary: 'summarydm'
    case 'summarydm'
        v3_summary([], 'e2m');                        % G-tail, G-noloss (W 20 / 50), G-honest
        dc_export([], fullfile('results', 'env', 'dc_drag_e2m.csv'), 'e2m');   % G-drag
        ap_export([], fullfile('results', 'env', 'lh_features.csv'), [20 50 100 200]);   % G-gain (Python, dm_eval.py)
    case 'yc'
        flights(@yc_jobs, manual, part, nparts);      % stage YC phase 1 (analysis/staged/env/YC_criteria.md); summary: 'summaryyc'
    case 'summaryyc'
        v3_summary([], 'e2c');                        % G-tail, G-noloss (W 20 / 50), G-honest
        dc_export([], fullfile('results', 'env', 'dc_drag_e2c.csv'), 'e2c');   % G-drag
        ap_export([], fullfile('results', 'env', 'lh_features.csv'), [20 50 100 200]);   % G-gain (Python dm_eval.py ... e2c)
    case 'cf'
        flights(@cf_jobs, manual, part, nparts);      % stage CF (analysis/staged/env/CF_criteria.md); then 'summarycf'
    case 'summarycf'
        cf_export();                                  % results/env/cf_dump.mat, read by CF_REFIT
    case 'cfrefit'
        cf_refit();                                   % results/env/cf_refit.csv, read by cf_eval.py (no flight)
    case 'rns'
        flights(@rns_jobs, manual, part, nparts);     % stage RN sweep (RN_criteria.md); then 'summaryrns'
    case 'summaryrns'
        rns_export();                                 % one CSV per drag-noise value, read by rn_sweep_eval.py
    case 'rn'
        flights(@rn_jobs, manual, part, nparts);      % stage RN (analysis/staged/env/RN_criteria.md); then 'summaryrn'
    case 'rnpre'
        flights(@rn_pre_jobs, manual, part, nparts);  % stage RN interim: every RN flight on 15 segments first (RN_PRE_SEEDS)
    case 'summaryrnpre'
        pd_ = fullfile('results', 'env', 'pre');      % interim tables, apart from the full run's
        if ~exist(pd_, 'dir')
            mkdir(pd_);
        end
        rn_interim();
        for st = {'rn', 'r4'; 'rnw', 'r4w'; 'rnt05', 'r4t05'; 'rnt2', 'r4t2'; 'rnq', 'r4q'; 'rnqw', 'r4qw'}.'
            nm_ = 'lh_features_rn.csv';
            if ~strcmp(st{1}, 'rn'), nm_ = sprintf('lh_features_%s.csv', st{1}); end
            ap_export([], fullfile(pd_, nm_), [20 50 100 200], 'entry', st{2});   % rn_eval.py interim: results/env/pre/
        end
    case 'summaryrn'
        % revision 8: the flights' file prefixes are r4* (4 loops for every flyer); the table names stay
        ap_export([], fullfile('results', 'env', 'lh_features_rn.csv'), [20 50 100 200], 'entry', 'r4');       % rn_eval.py
        ap_export([], fullfile('results', 'env', 'lh_features_rnw.csv'), [20 50 100 200], 'entry', 'r4w');     % revision 5
        ap_export([], fullfile('results', 'env', 'lh_features_rnt05.csv'), [20 50 100 200], 'entry', 'r4t05'); % revision 7
        ap_export([], fullfile('results', 'env', 'lh_features_rnt2.csv'), [20 50 100 200], 'entry', 'r4t2');   % revision 7
        ap_export([], fullfile('results', 'env', 'lh_features_rnq.csv'), [20 50 100 200], 'entry', 'r4q');     % revision 10
        ap_export([], fullfile('results', 'env', 'lh_features_rnqw.csv'), [20 50 100 200], 'entry', 'r4qw');   % revision 10
    case 'br'
        flights(@br_jobs, manual, part, nparts);      % stage BR (analysis/staged/env/BR_criteria.md); then 'summarybr'
    case 'summarybr'
        ap_export([], fullfile('results', 'env', 'lh_features.csv'), [20 50 100 200]);   % read by experiments/ml/br_eval.py
    case 'ks'
        flights(@ks_jobs, manual, part, nparts);      % stage KS (analysis/staged/env/KS_criteria.md); then 'summaryks'
    case 'summaryks'
        ap_export([], fullfile('results', 'env', 'lh_features.csv'), [20 50 100 200]);   % read by experiments/ml/ks_eval.py
    case 'yd'
        flights(@yd_jobs, manual, part, nparts);      % stage YD (analysis/staged/env/YD_criteria.md); then 'summaryyd'
    case 'summaryyd'
        ap_export([], fullfile('results', 'env', 'lh_features.csv'), [20 50 100 200]);   % read by experiments/ml/yd_eval.py
    case 'dcexport'
        dc_export();                                  % stage DC (analysis/staged/env/OS.md): drag calibration vs truth per segment; no flight
    case 'lhexport'
        ap_export([], fullfile('results', 'env', 'lh_features.csv'), [20 50 100 200]);   % stage LH (analysis/staged/env/LH_criteria.md); no flight
    case 'tddiag'
        td_diag();                                    % stage TD (analysis/staged/env/TD_criteria.md): E2 v2's bad tail; no flight
    case 'apexport'
        ap_export();                                  % stage AP (analysis/staged/env/AP_criteria.md): features + L* to results/env/ap_features.csv; no flight
    case 'diags3b'
        s3b_diag();                                   % S3b diagnosis (analysis/staged/env/S3b.md): why rho changed; no flights
    case 'sdrank'
        sd_rank();                                    % SD rank check (analysis/staged/env/SD_rank_criteria.md): gate for option A; no flights
    case 'sdsweep'
        sd_sweep();                                   % SD follow-up (analysis/staged/env/SD.md): fine confidence grid, danger at the stop; no flights
    case 'summarysd'
        sd_summary();                                 % stage SD (analysis/staged/env/SD_criteria.md): no flights, reads S3's (and S3b's) files
    case 'summaryoc'
        oc_summary();                                 % stage OC (analysis/staged/env/OC_criteria.md): no flights, reads the NM files
    case 'rhg'
        flights(@rhg_jobs, manual, part, nparts);     % stage RH decision, new seeds; summary: 'summaryrhg'
    case 'summaryrhg'
        rh_summary('decide');
    case 'ab'
        flights(@ab_jobs, manual, part, nparts);      % stage AB (analysis/staged/env/AB_criteria.md); summary: 'summaryab'
    case 'summaryab'
        ab_summary();
    case 'ce'
        flights(@ce_jobs, manual, part, nparts);      % stage CE (analysis/staged/env/CE_criteria.md); summary: 'summaryce'
    case 'summaryce'
        ce_summary();
    case 'rt'
        flights(@rt_jobs, manual, part, nparts);      % stage RT (analysis/staged/env/RT_criteria.md); summary: 'summaryrt'
    case 'summaryrt'
        rt_eval();
    case 'g3e'
        flights(@g3e_jobs, manual, part, nparts);     % stage G3e (analysis/staged/env/G3e_criteria.md); summary: 'summaryg3e'
    case 'summaryg3e'
        g3e_summary();
    otherwise
        error('env_matlab_run:stage', 'unknown stage %s', stage);
end
end

function flights(fn, manual, part, nparts)
if manual
    fn(part, nparts);
    return;
end
if exist('parpool', 'file') && license('test', 'Distrib_Computing_Toolbox')
    pool = gcp();
    nw = pool.NumWorkers;
    parfor p = 1:nw
        feval(fn, p, nw);           % a function handle cannot be called directly inside parfor
    end
else
    fn(1, 1);
end
end
