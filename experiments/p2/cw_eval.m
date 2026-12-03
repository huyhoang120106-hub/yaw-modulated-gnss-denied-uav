function lab = cw_eval(od)
%CW_EVAL Stage CF revision 4 (analysis/staged/env/CF_criteria.md): e2cmw (60 m figure-eight, one wind in the drag
%   calibration) against e2cm (60 m, wind blocks of 2 s) on PV's 8 segments. Per flight: calibrated / true drag at
%   5 m/s (x / y), error e = larger axis |ratio - 1|, the claim (larger sig_rel), the calibration's ground speed
%   median / 95 %, its duration and the figure-eight's footprint, the feasibility flag, L*100 / L*200 and NEES60.
%   Truth is used only here, to score. Prints the gate label (rules in CF_criteria.md revision 4). No flight.
%   e2cm's files are PV's honest flyer (pv / dxX*, flyer 'e2c' there; identical to e2cm, RN_criteria.md pilot).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
add_project_paths();
seg = [92754 92757 92790 92769 92758 92761 92768 92777];   % CHECK: CF_criteria.md revision 4 (PV's segments)
E_BAD = 0.15;                                              % CHECK: CF_criteria.md (C-acc's error level)
V = 5;                                                     % [m/s] CHECK: the mission speed (as CF)
W = [100 200];                                             % [m] CHECK: PV / RN
[conds, ~] = s3_cells('rn');
A60 = conds(strcmp({conds.main}, 'e2cm')).relearn.f8_amp;  % the figure-eight half width both fly
R = NaN(8, 2, 10);   % per segment, flyer (1 e2cm, 2 e2cmw): e, rx, ry, claim, gs med, gs 95, T_cal, infeasible, L100, L200
N = NaN(8, 2);
fprintf('seg   flyer  | drag cal/true 5 m/s | e     | claim | ground speed med/95 | T_cal [s] | infeas | L*100 L*200 | NEES60\n');
for i = 1:8
    f = {find_file(od, seg(i)), fullfile(od, sprintf('cw_seg_v5_tdb2a_Y0_cle2cmw_%d.mat', seg(i)))};
    nm = {'e2cm', 'e2cmw'};
    for k = 1:2
        if isempty(f{k}) || ~exist(f{k}, 'file')
            fprintf('%d %-6s | missing\n', seg(i), nm{k});
            continue;
        end
        Z = load(f{k});
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        c = o.S.env.e1cal;
        P = Z.r.params;
        D1 = diag(P.truth_D1); D2 = diag(P.truth_D2);
        tr = (D1(1:2)*V + D2(1:2)*V^2)/P.m_truth;
        switch c.form
            case 'Q', es = c.c(:)*V^2;
            case 'L', es = c.c(:)*V;
            otherwise, es = c.c(:, 1)*V + c.c(:, 2)*V^2;
        end
        r = es(1:2)./tr(1:2);
        gsp = sqrt(sum(c.dat.U.^2, 1));
        L = [NaN NaN];
        if o.entered
            e = o.S.env; te = o.t_entry - Z.r.t_loss; kk = find(e.t > te); er = e.e(2, kk);
            for q = 1:2
                j = find(er > W(q)/2, 1);
                if isempty(j), L(q) = e.d(kk(end)); else, L(q) = e.d(kk(j)); end
            end
            qn = oc_nees(e, 1, te, 60); N(i, k) = qn.nees;
        end
        R(i, k, :) = [max(abs(r - 1)), r(1), r(2), max(c.sig_rel), median(gsp), prctile(gsp, 95), ...
                      c.dat.Tc(end) - c.dat.Tc(1), any(Z.r.infeasible(:)), L];
        fprintf('%d %-6s | %5.2f %5.2f | %5.3f | %5.3f | %4.1f %4.1f | %6.0f | %d | %5.0f %5.0f | %5.2f\n', seg(i), nm{k}, ...
                r, R(i, k, 1), R(i, k, 4), R(i, k, 5), R(i, k, 6), R(i, k, 7), R(i, k, 8), L, N(i, k));
    end
end
fprintf('figure-eight footprint (both): %.0f m x %.0f m (half width %.0f m)\n', 2*A60, A60, A60);
e1 = R(:, 1, 1); e2 = R(:, 2, 1);
fprintf('drag error e: median e2cm %.3f, e2cmw %.3f; share e > %.2f: e2cm %d/8, e2cmw %d/8\n', ...
        median(e1), median(e2), E_BAD, sum(e1 > E_BAD), sum(e2 > E_BAD));
for q = 1:2
    rr = R(:, 2, 8 + q)./R(:, 1, 8 + q);
    fprintf('L*%d e2cmw / e2cm: median %.2f, > 1 on %d/8 (logged)\n', W(q), median(rr), sum(rr > 1));
end
fprintf('NEES60 <= 2.1: e2cm %d/8, e2cmw %d/8 (logged)\n', sum(N(:, 1) <= 2.1), sum(N(:, 2) <= 2.1));
done = all(isfinite(R(:, 2, 1))) && all(isfinite(R(:, 2, 9)));
feas = all(R(:, 2, 8) == 0);
if ~done || ~feas
    lab = 'STOP-mechanics';
elseif median(e2) <= median(e1) && sum(e2 > E_BAD) <= sum(e1 > E_BAD)
    lab = 'TO-RN';
else
    lab = 'STOP-drag';
end
fprintf('CW LABEL: %s (all flown and entered %d, feasible %d)\n', lab, done, feas);
end

function f = find_file(od, s)
% PV's honest flyer: pv_ for 92754 / 92790 / 92769 / 92758, DX2 rev. 2 (dxX*) for the others (as PV_EVAL)
f = fullfile(od, sprintf('pv_seg_v5_tdb2a_Y0_cle2c_%d.mat', s));
if exist(f, 'file')
    return;
end
d = dir(fullfile(od, sprintf('dxX*_seg_v5_tdb2a_Y0_cle2c_%d.mat', s)));
if isempty(d), f = ''; else, f = fullfile(d(1).folder, d(1).name); end
end
