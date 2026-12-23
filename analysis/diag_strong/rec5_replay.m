function rec5_replay(files, variants, out)
%REC5_REPLAY Open-loop replay of the flights of run rec5 (analysis/staged/env/REC5_criteria.md): the recorded sensor stream through E2 v5 with the weight of the drag measurement changed.
%   REC5_REPLAY(files, variants, out): files = cell of rec5_*.mat, variants = cell of names, out = CSV (file, variant, k - k_entry in s, position error N E, velocity error N E).
%   'base'            as flown (must reproduce the flown error: check B of the criteria)
%   'pre<a>_post<b>'  em.R_acc0 (the drag measurement's fixed variance) times a before the entry and times b after it; Inf = no weight (1e8), e.g. 'preInf_post1'
%   For 'base' with a flight result in the file, <out>.chk holds check B: seconds from the entry, replayed and flown position error at the flight's own 1 Hz log steps (truth r.x_true).
%   Truth (rec.X) is used only for the errors written to the CSV. The sweep changes no repo file.
fid = fopen(out, 'w');
for i = 1:numel(files)
    q = load(files{i});
    rec = q.rec;
    if isempty(rec.F0)
        continue;
    end
    [~, nm] = fileparts(files{i});
    for j = 1:numel(variants)
        [a, b] = weights(variants{j});
        F = rec.F0;
        R0 = F.em.R_acc0;
        kl = [];
        if strcmp(variants{j}, 'base') && isfield(q, 'r')
            kl = round((q.r.env.t + q.r.t_loss)/F.em.dt);
            fb = fopen([out '.chk'], 'a');
        end
        for n = 1:size(rec.M, 2)
            z = rec.M(:, n);
            s = struct('t', z(1)*F.em.dt, 'k', z(1), 'gyro', z(2:4), 'acc', z(5:7), 'head', z(8), 'zb', some(z(9)), 'zg', some(z(10:12)), 'zv', some(z(13:15)), 'zm', some(z(16:18)));
            if z(1) <= rec.k_entry
                F.em.R_acc0 = min(R0*a, 1e8);
            else
                F.em.R_acc0 = min(R0*b, 1e8);
            end
            F = p3n_flyer_step(F, s);
            jl = find(kl == z(1), 1);
            if ~isempty(jl)
                fprintf(fb, '%s,%.3f,%.6f,%.6f,%.6f,%.6f\n', nm, (z(1) - rec.k_entry)*F.em.dt, F.x(F.em.ix.np(1:2)) - q.r.x_true(1:2, jl), q.r.env.ev(3:4, jl));
            end
            if mod(z(1) - rec.k_entry, 100) == 0
                m = find(rec.X(1, :) <= z(1), 1, 'last');       % truth at 20 Hz: at most 45 ms old, moved on with its velocity
                p = rec.X(2:3, m) + rec.X(5:6, m)*(z(1) - rec.X(1, m))*F.em.dt;
                fprintf(fid, '%s,%s,%.1f,%.5f,%.5f,%.5f,%.5f\n', nm, variants{j}, (z(1) - rec.k_entry)*F.em.dt, F.x(F.em.ix.np(1:2)) - p, F.x(F.em.ix.nv(1:2)) - rec.X(5:6, m));
            end
        end
        if ~isempty(kl)
            fclose(fb);
        end
    end
end
fclose(fid);
end

function [a, b] = weights(v)
if strcmp(v, 'base')
    a = 1;
    b = 1;
    return;
end
t = regexp(v, '^pre(Inf|\d+)_post(Inf|\d+)$', 'tokens', 'once');
assert(~isempty(t), 'rec5_replay:variant', 'unknown variant %s', v);
a = str2double(t{1});
b = str2double(t{2});
end

function z = some(v)
% [] when the record holds no sample
z = v;
if any(isnan(v))
    z = [];
end
end
