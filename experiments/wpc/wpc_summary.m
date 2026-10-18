function [S, txt] = wpc_summary(resc, resg, md_file)
%WPC_SUMMARY WP-C tables (criterion: analysis/decision_criterion_wpc.md).
%   [S, txt] = WPC_SUMMARY(resc, resg, md_file): resc from WPC_MONTE_CARLO,
%   resg from WPG_MONTE_CARLO on the same seeds (E0, E4, G1, G3 are taken from it).
%   For each estimator: share of NEES in band, NEES at t_eval, current error
%   (median, RMS), reduction vs E0, gap to the truth-model PCRB and to the WP-R
%   PCRB, b_a residual at t_loss in sigma (median, share < 2), the three
%   conditions. A4 = the OC variant of the best of A1-A3 (highest NEES share,
%   then lower median error at 60 s). The removal chain E0 -> A1 -> A2 -> A3 -> A4.
c = resc.c;
Rc = resc.runs;
Rg = resg.runs;
if ~isequal([Rc.seed], [Rg.seed])
    error('wpc_summary:seeds', 'The WP-C and WP-G runs must cover the same seeds.');
end
N = numel(Rc);
ix = wpr_index();
t = Rc(1).t;
jloss = find(abs(t - Rc(1).t_loss) < 1e-9);
ne = numel(c.t_eval);
jl = zeros(1, ne);
for i = 1:ne
    jl(i) = find(abs(t - (Rc(1).t_loss + c.t_eval(i))) < 1e-9);
end
jw = find(t > Rc(1).t_loss + c.nees_window(1) + 1e-9 & t <= Rc(1).t_loss + c.nees_window(2) + 1e-9);
tmv = zeros(N, ne);
wrv = zeros(N, ne);
for s = 1:N
    for i = 1:ne
        tmv(s, i) = trace(Rc(s).tm_Ppp(:, :, jl(i)));
        wrv(s, i) = trace(Rc(s).pcrb_Ppp(:, :, jl(i)));
    end
end
S.tm_pcrb = sqrt(mean(tmv, 1));
S.wpr_pcrb = sqrt(mean(wrv, 1));
S.N = N;
names = [c.ref_names, c.names];
for k = 1:numel(names)
    nm = names{k};
    if any(strcmp(nm, c.ref_names))
        R = Rg;
    else
        R = Rc;
    end
    nees = zeros(N, numel(t));
    e = zeros(N, ne);
    ba = zeros(N, 1);
    bam = zeros(N, 1);
    tf = zeros(N, 1);
    dc = [0 0];
    for s = 1:N
        o = R(s).est.(nm);
        d = o.x_hat(1:2, :) - Rc(s).x_true(1:2, :);
        for j = 1:numel(t)
            nees(s, j) = d(:, j).'*(o.Ppp(:, :, j)\d(:, j));
        end
        e(s, :) = sqrt(sum(d(:, jl).^2, 1));
        db = o.x_hat(ix.ba, jloss) - Rc(s).x_true(ix.ba, jloss);
        ba(s) = norm(db)/sqrt(sum(o.P_diag(ix.ba, jloss)));
        bam(s) = norm(db);
        tf(s) = o.time;
        if isfield(o, 'dc')
            dc = max(dc, o.dc);
        end
    end
    mn = mean(nees, 1);
    r = struct();
    r.nees_frac = mean(mn(jw) >= c.nees_band(1) & mn(jw) <= c.nees_band(2));
    r.nees = mn(jl);
    r.e = e;
    r.med = median(e, 1);
    r.rms = sqrt(mean(e.^2, 1));
    r.gap_tm = (r.rms - S.tm_pcrb)./S.tm_pcrb;
    r.gap_wpr = (r.rms - S.wpr_pcrb)./S.wpr_pcrb;
    r.ba_sig = median(ba);
    r.ba_ok = mean(ba < c.ba_sigma_ok);
    r.ba_abs = median(bam);
    r.time = median(tf);
    r.dc = dc;
    S.(nm) = r;
end
for k = 1:numel(names)
    nm = names{k};
    r = S.(nm);
    r.red = 1 - r.med./S.E0.med;
    r.c_nees = r.nees_frac >= c.nees_frac_min;
    r.c_gap = all(r.gap_tm <= c.gap_max);
    r.c_err = all(r.red >= c.err_red_min);
    r.success = r.c_nees && r.c_gap && r.c_err;
    r.consistent = r.c_nees && r.ba_sig <= c.ba_sigma_ok;
    S.(nm) = r;
end
% A4: OC variant of the best of A1-A3
base = {'A1', 'A2', 'A3'};
fr = cellfun(@(nm) S.(nm).nees_frac, base);
md = cellfun(@(nm) S.(nm).med(1), base);
cand = find(fr == max(fr));
[~, b] = min(md(cand));
S.best = base{cand(b)};
S.A4 = S.([S.best 'oc']);
S.A4.from = S.best;
% removal chain
chain = {'E0', 'A1', 'A2', 'A3', 'A4'};
S.removed_by = '';
for k = 2:numel(chain)
    if S.(chain{k}).consistent && ~S.(chain{k - 1}).consistent
        S.removed_by = chain{k};
        break;
    end
end
dfr = cellfun(@(nm) S.(nm).nees_frac, chain);
dba = cellfun(@(nm) S.(nm).ba_sig, chain);
[~, kf] = max(diff(dfr));
[~, kb] = max(-diff(dba));
S.largest_nees_step = chain{kf + 1};
S.largest_ba_step = chain{kb + 1};

yn = {'no', 'YES'};
L = {};
L{end+1} = sprintf('WP-C, N = %d seeds (%d-%d); times after t_loss; criterion analysis/decision_criterion_wpc.md.', N, min([Rc.seed]), max([Rc.seed]));
L{end+1} = '';
L{end+1} = sprintf('Truth-model PCRB: %.1f m at %d s, %.1f m at %d s (WP-R PCRB: %.1f / %.1f m).', S.tm_pcrb(1), c.t_eval(1), S.tm_pcrb(2), c.t_eval(2), S.wpr_pcrb);
L{end+1} = sprintf('Best of A1-A3: %s; A4 = %soc.', S.best, S.best);
if isempty(S.removed_by)
    L{end+1} = sprintf('**Inconsistency not removed** (no step reaches NEES share >= %.0f%% and b_a <= %g sigma). Largest gain in NEES share: %s; largest b_a reduction: %s.', 100*c.nees_frac_min, c.ba_sigma_ok, S.largest_nees_step, S.largest_ba_step);
else
    L{end+1} = sprintf('**Inconsistency removed by %s** (first step with NEES share >= %.0f%% and b_a <= %g sigma).', S.removed_by, 100*c.nees_frac_min, c.ba_sigma_ok);
end
L{end+1} = '';
L{end+1} = sprintf('| estimator | NEES in band [%% of time] | NEES mean %d / %d s | b_a at t_loss [sigma] median (share < 2) | b_a at t_loss [m/s^2] median | current error median [m] | RMS [m] | vs E0 | gap to truth-model PCRB | gap to WP-R PCRB | conditions NEES / gap / error | success | filter [s/run] |', c.t_eval);
L{end+1} = '|---|---|---|---|---|---|---|---|---|---|---|---|---|';
rows = [c.ref_names, {'A1', 'A2', 'A3', 'A4'}];
for k = 1:numel(rows)
    nm = rows{k};
    r = S.(nm);
    lab = nm;
    sc = yn{1 + r.success};
    if any(strcmp(nm, c.ref_names))
        sc = '(reference)';
    end
    if strcmp(nm, 'A4')
        lab = sprintf('A4 (OC on %s)', S.best);
    end
    L{end+1} = sprintf('| %s | %.0f%% | %.2f / %.2f | %.1f (%.0f%%) | %.3f | %.1f / %.1f | %.1f / %.1f | %+.0f%% / %+.0f%% | %+.0f%% / %+.0f%% | %+.0f%% / %+.0f%% | %s / %s / %s | %s | %.0f |', ...
        lab, 100*r.nees_frac, r.nees, r.ba_sig, 100*r.ba_ok, r.ba_abs, r.med, r.rms, 100*r.red, 100*r.gap_tm, 100*r.gap_wpr, ...
        yn{1 + r.c_nees}, yn{1 + r.c_gap}, yn{1 + r.c_err}, sc, r.time); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = sprintf('OC corrections, max over runs and steps: |Phi* - Phi| %s, |H* - H| %s (A1oc / A2oc / A3oc).', ...
    strjoin(cellfun(@(nm) sprintf('%.1e', S.(nm).dc(1)), {'A1oc', 'A2oc', 'A3oc'}, 'UniformOutput', false), ' / '), ...
    strjoin(cellfun(@(nm) sprintf('%.1e', S.(nm).dc(2)), {'A1oc', 'A2oc', 'A3oc'}, 'UniformOutput', false), ' / '));
L{end+1} = 'E0, E4, G1, G3: the WP-G runs on the same data. Runtimes: GNU Octave 8.4, relative only.';
txt = strjoin(L, sprintf('\n'));
if nargin >= 3 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
