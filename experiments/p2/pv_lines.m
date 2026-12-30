function pv_lines(od, fout)
%PV_LINES Stage PV: per flight, the true position error against the distance flown from the final entry (as
%   AP_EXPORT's dref 'entry'), for figures/fig_pv_lines.py. No flight. Rows: seed, flyer, distance [m], error [m].
%   The honest flyer's files for 92757, 92777, 92761, 92768 are the DX2 rev. 2 flights (as PV_EVAL).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(fout)
    fout = fullfile('results', 'env', 'pv_lines.csv');
end
add_project_paths();
seg = [92754 92757 92790 92769 92758 92761 92768 92777];   % CHECK: PV_criteria.md
fl = {'e2c', 'e0p', 'iaer', 'vbt'};                        % CHECK: PV_criteria.md
DX = containers.Map({92757, 92777, 92761, 92768}, {'dxX2', 'dxX4', 'dxX6', 'dxX8'});
DS = 1;                                                    % NUMERIC: sample stride (1 = every logged sample)
fid = fopen(fout, 'w');
assert(fid > 0, 'pv_lines:file', 'cannot write %s', fout);
fprintf(fid, 'seed,flyer,d,err\n');
for is = 1:numel(seg)
    for im = 1:numel(fl)
        pre = 'pv';
        if strcmp(fl{im}, 'e2c') && isKey(DX, seg(is))
            pre = DX(seg(is));
        end
        Z = load(fullfile(od, sprintf('%s_seg_v5_tdb2a_Y0_cl%s_%d.mat', pre, fl{im}, seg(is))));
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        j = find(strcmp(Z.r.bank, fl{im}), 1);
        e = o.S.env;
        te = o.t_entry - Z.r.t_loss;
        k = find(e.t > te);
        k0 = find(e.t <= te, 1, 'last');
        if isempty(k0)
            k0 = k(1);
        end
        dk = sqrt(sum((e.pt(:, k) - e.pt(:, k0)).^2, 1));
        er = e.e(j + 1, k);
        ii = unique([1:DS:numel(k), numel(k)]);
        for i = ii
            fprintf(fid, '%d,%s,%.2f,%.3f\n', seg(is), fl{im}, dk(i), er(i));
        end
    end
end
fclose(fid);
end
