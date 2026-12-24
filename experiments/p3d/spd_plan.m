function n = spd_plan(od, fout, tag, seeds, flyers)
%SPD_PLAN The table of the stage SPEED (SPEED_criteria.md Section 4): one row per flight file od/<tag>_<flyer>_<seed>.mat.
%   n = SPD_PLAN(od, fout, tag, seeds, flyers) writes fout and returns the number of rows. Columns: seed, flyer, entered, t_speed (NaN: no decision, the
%   pass kept the mission speed), v_pass; the flyer's own plan at the decision: v_sel20, v_sel50, w_n, w_e, sig and per grid speed feas_i, tilt_i, D20_i,
%   D50_i (NaN for a flyer without a distance prediction); lag (s, the wait of the reference); truth for the log only: gs60 (mean speed over ground, North,
%   over the first 60 s of the pass or up to its end, m/s) and xt60 (largest distance from the mission's line in those 60 s, m).
gr = 4;                                     % [-] NUMERIC: grid speeds of n3.pass.grid
T = 60;                                     % [s] NUMERIC: window of the two truth columns
hd = {'seed', 'flyer', 'entered', 't_speed', 'v_pass', 'v_sel20', 'v_sel50', 'w_n', 'w_e', 'sig'};
for s = {'feas', 'tilt', 'D20', 'D50'}
    for i = 1:gr
        hd{end + 1} = sprintf('%s_%d', s{1}, i); %#ok<AGROW>
    end
end
hd = [hd, {'lag', 'gs60', 'xt60'}];
fid = fopen(fout, 'w');
assert(fid > 0, 'spd_plan:file', 'cannot write %s', fout);
fprintf(fid, '%s\n', strjoin(hd, ','));
n = 0;
for sd = seeds(:).'
    for i = 1:numel(flyers)
        f = fullfile(od, sprintf('%s_%s_%d.mat', tag, flyers{i}, sd));
        if exist(f, 'file') ~= 2
            continue;
        end
        Z = load(f);
        r = Z.r;
        a = NaN(1, 2 + 5 + 4*gr + 3);
        ent = isfield(r, 'entered') && r.entered;
        if isfield(r, 'speed')
            s = r.speed;
            a(1:2) = [s.t_speed, s.v_pass];
            a(end - 2) = s.lag;
            if ~isempty(s.plan)
                q = s.plan;
                assert(numel(q.v) == gr, 'spd_plan:grid', 'the plan has %d speeds, the table %d', numel(q.v), gr);
                a(3:7) = [q.v_sel(1:2), q.w(:).', q.sig];
                a(8:7 + 4*gr) = [double(q.feas), q.tilt, q.D(:, 1).', q.D(:, 2).'];
            end
        end
        if ent
            te = r.events.t_entry - r.t_loss;
            k = find(r.env.t > te & r.env.t <= te + T);
            if numel(k) > 1
                a(end - 1) = (r.env.pt(1, k(end)) - r.env.pt(1, k(1)))/(r.env.t(k(end)) - r.env.t(k(1)));
                a(end) = max(abs(r.env.pt(2, k)));
            end
        end
        fprintf(fid, '%d,%s,%d', sd, flyers{i}, double(ent));
        fprintf(fid, ',%.6g', a);
        fprintf(fid, '\n');
        n = n + 1;
    end
end
fclose(fid);
fprintf('SPD plan: %d rows to %s\n', n, fout);
end
