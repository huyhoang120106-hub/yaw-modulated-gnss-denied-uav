function p3_run(part, nparts, tag, cls, seeds, cfg)
%P3_RUN Stage B3 3D flights (B3b / B3d criteria), one file per seed: results/p3/<tag>_<cls>_<seed>.mat.
%   P3_RUN(part, nparts, tag, cls, seeds, cfg): seeds(part:nparts:end); cls 'light' (MoTUS
%   calibration/dev day, measured horizontal 20 Hz series from a random start + vertical
%   Dryden from the day's sigma) or 'moderate' / 'strong' (one WFIP2 calibration record, mean +
%   3-axis Dryden), as the 2D classes; cfg.mode 'e0' (default) or 'lg'; cfg.truth 'med'
%   (default, B2a medians), 'Q' (CB quadratic), 'L' (CB linear fit). Existing files are skipped.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
if nargin < 6
    cfg = struct();
end
mode = 'e0';
if isfield(cfg, 'mode')
    mode = cfg.mode;
end
truth = 'med';
if isfield(cfg, 'truth')
    truth = cfg.truth;
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
pl = mp.pl;
Mg = diag(pl.D2);
switch truth
    case 'med'
        sh = [0.80; 0.75; 0.75];         % SOURCE: B2a D5 medians (x, y); z = y (RANGE: no vertical data)
        pl.D1 = diag(sh.*Mg*10);         % V_ref 10 m/s (B2a D5)
        pl.D2 = diag((1 - sh).*Mg);
    case 'L'
        pl.D1 = pw.drag.linear_fit.D1;   % SOURCE: CB linear fit (as B1b / T_L)
        pl.D2 = zeros(3);
    case 'Q'
end
mp.pl = pl;
od = fullfile(root, 'results', 'p3');
if ~exist(od, 'dir')
    mkdir(od);
end
switch cls
    case 'light'
        T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', ...
            'Delimiter', ',', 'HeaderLines', 1);
        cal = strncmp(T{8}, 'calibration', 11);
        dd = T{1}(cal);
        dsig = T{4}(cal);
        WD = wpn_wind_data(cellfun(@(x) fullfile(root, 'results', 'wpn_motus', ['motus_' x '_anem7.csv']), dd, ...
            'UniformOutput', false));
    case {'light_r', 'moderate_r', 'strong_r'}
        % stage B3e: measured WFIP2 3D 20 Hz series of the class days (calibration/dev)
        R9 = {'20160223', '20160524', '20160314', '20160903', '20160923', '20160628', '20161129', '20160712', ...
            '20160611', '20160621', '20160731'};                 % format day + 10 moderate (wfip2_fetch.py plan)
        ex = jsondecode_simple(fullfile(root, 'data', 'wfip2_3d_extra_days.json'));
        switch cls
            case 'light_r'
                dd = ex.light;
                vr = [0 6.32];
            case 'moderate_r'
                dd = R9;
                vr = [6.32 12.41];
            otherwise
                dd = [{'20160526', '20160722', '20160730', '20160802', '20161128'}, ex.extra_strong];
                vr = [12.41 Inf];
        end
        WD = struct('fs', 20, 'w', {cell(1, numel(dd))});
        for i = 1:numel(dd)
            fcsv = fullfile(root, 'results', 'wfip2_3d', ['wfip2_' dd{i} '_son21m_3d.csv']);
            fmat = strrep(fcsv, '.csv', '.mat');
            if exist(fmat, 'file')
                Lw = load(fmat);
                A = Lw.A;
            else
                A = single(dlmread(fcsv, ','));
                save(fmat, 'A', '-v7');
            end
            WD.w{i} = double(A(:, 1:3).');
            WD.valid{i} = A(:, 4).' > 0;
        end
    otherwise
        T = textscan(fileread(fullfile(root, 'results', 'p2', ['wfip2_cal_' cls '.csv'])), '%s %f %f %f', 'Delimiter', ',');
        [days, ~, ixd] = unique(T{1});
end
seeds = seeds(part:nparts:end);
for sd = seeds(:).'
    f = fullfile(od, sprintf('%s_%s_%d.mat', tag, cls, sd));
    if exist(f, 'file')
        continue;
    end
    t0 = tic;
    rs = rand_stream(sd + 600000);       % NUMERIC: third stream of the run (wind draws)
    u = stream_rand(rs, 3, 1);
    Dd = p3_draw_run(pw, p3, sd, 1);
    Tfl = Dd.t_loss + 300 + 5;
    o = struct('T', Tfl, 'mode', mode, 'c', c, 'W', [20 50], 'horizon', 300);
    if any(strcmp(cls, {'light_r', 'moderate_r', 'strong_r'}))
        % B3e window: class day, random start with the window mean in the class range,
        % >= 95 % valid, read at the Taylor rate k = |v - wbar| / max(|wbar|, V_min)
        ok = false;
        for it = 1:500
            uu = stream_rand(rs, 2, 1);
            iday = min(floor(uu(1)*numel(WD.w)) + 1, numel(WD.w));
            N = size(WD.w{iday}, 2);
            s0 = floor(uu(2)*(N - 1)) + 1;
            n0 = min(15*60*WD.fs, N - s0);
            if n0 < 60*WD.fs
                continue;
            end
            wbar = mean(WD.w{iday}(1:2, s0:s0 + n0 - 1), 2);
            kT = norm([mp.v; 0] - wbar)/max(norm(wbar), p3.wind.V_min);
            nseg = ceil((Tfl + 10)*WD.fs*kT) + WD.fs;
            if s0 + nseg - 1 > N
                continue;
            end
            seg = WD.w{iday}(:, s0:s0 + nseg - 1);
            wbar = mean(seg(1:2, :), 2);
            if norm(wbar) < vr(1) || norm(wbar) >= vr(2) || mean(WD.valid{iday}(s0:s0 + nseg - 1)) < 0.95
                continue;
            end
            kT = norm([mp.v; 0] - wbar)/max(norm(wbar), p3.wind.V_min);
            ok = true;
            break;
        end
        if ~ok
            error('p3_run:window', 'no %s window found for seed %d', cls, sd);
        end
        chi = atan2(wbar(2), wbar(1));
        Rh = [cos(chi), sin(chi); -sin(chi), cos(chi)];
        ua = Rh*(seg(1:2, :) - wbar);
        sg = sqrt((var(ua(1, :)) + var(ua(2, :)))/2);
        dlt = seg(:, 1 + WD.fs:WD.fs:end) - seg(:, 1:WD.fs:end - WD.fs);
        dlt = dlt - mean(dlt, 2);
        kurt = mean(dlt.^4, 2)./mean(dlt.^2, 2).^2;
        o.wind = struct('series', seg, 'fs', WD.fs, 'rate', kT, 'sigma_u', sg, 'mean', [wbar; 0]);
        src = struct('day', dd{iday}, 'start', s0, 'rate', kT, 'sw_su', std(seg(3, :))/sg, 'kurt', kurt);
        wnom = [wbar; 0];
    elseif strcmp(cls, 'light')
        nseg = ceil((Tfl + 10)*WD.fs);
        iday = min(floor(u(1)*numel(WD.w)) + 1, numel(WD.w));
        s0 = floor(u(2)*(size(WD.w{iday}, 2) - nseg)) + 1;
        ser = WD.w{iday}(:, s0:s0 + nseg - 1);
        o.wind = struct('series', ser, 'fs', WD.fs, 'sigma_u', dsig(iday), 'mean', [mean(ser, 2); 0]);
        src = struct('day', dd{iday}, 'start', s0);
        wnom = [mean(ser, 2); 0];
        sg = dsig(iday);
    else
        iday = min(floor(u(1)*numel(days)) + 1, numel(days));
        Rr = [T{2}(ixd == iday), T{3}(ixd == iday)*pi/180, T{4}(ixd == iday)];
        irec = min(floor(u(2)*size(Rr, 1)) + 1, size(Rr, 1));
        chi = Rr(irec, 2) + pi;          % the record gives the from-direction
        wnom = Rr(irec, 1)*[cos(chi); sin(chi); 0];
        sg = Rr(irec, 3);
        o.wind = struct('mean', wnom, 'sigma_u', sg);
        src = struct('day', days{iday}, 'record', irec);
    end
    if isfield(cfg, 'sw_mult')
        o.wind.sw_mult = cfg.sw_mult;   % stage B3d C2
    end
    o.wind_nom = struct('mean', wnom, 'sigma', sg);
    va = norm([mp.v; 0; 0] - wnom);
    r = struct('seed', sd, 'cls', cls, 'truth', truth, 'mode', mode, 't_loss', Dd.t_loss, 'wind_mean', wnom, ...
        'sigma_u', sg, 'wind_source', src, 'airspeed', va, 'infeasible', va > mp.va_max);
    if ~r.infeasible
        out = p3_mission(pw, p3, mp, sd, o);
        r.L_e0 = out.L_e0;
        r.e0_tloss = out.e0_tloss;
        if isfield(out, 'L_lg')
            r.L_lg = out.L_lg;
            kk = k0lg(out);
            r.pre_err_lg = median(sqrt(sum((out.log.p(1:2, kk) - out.log.p_lg(1:2, kk)).^2, 1)));
        end
        kt = out.log.t >= out.t_loss & out.log.t > 0;
        r.alt_err = median(abs(out.log.p(3, kt) - out.log.p_e0(3, kt)));
        r.tilt_rms = sqrt(mean(out.log.tilt(kt).^2));
        k = out.log.t > 60 & out.log.t < out.t_loss;
        r.pre_err = median(sqrt(sum((out.log.p(1:2, k) - out.log.p_e0(1:2, k)).^2, 1)));
        r.finite = all(isfinite(out.log.p_e0(:)));
        r.frac_sat = out.frac_sat;
        r.frac_clamp = out.frac_clamp;
    end
    r.wall = toc(t0);
    save(f, 'r', '-v7');
    fprintf('p3 %s %s seed %d: infeasible %d, wall %.0f s\n', tag, cls, sd, r.infeasible, r.wall);
end
end

function k = k0lg(out)
% 1 Hz samples between the Lg start (+10 s) and t_loss
k = out.log.t > 70 & out.log.t < out.t_loss & ~isnan(out.log.p_lg(1, :));
end

function e = jsondecode_simple(f)
% the two string lists of data/wfip2_3d_extra_days.json (Octave-compatible, no jsondecode)
t = fileread(f);
for k = {'extra_strong', 'light'}
    m = regexp(t, ['"' k{1} '"\s*:\s*\[([^\]]*)\]'], 'tokens', 'once');
    e.(k{1}) = regexp(m{1}, '"(\d+)"', 'tokens');
    e.(k{1}) = cellfun(@(c) c{1}, e.(k{1}), 'UniformOutput', false);
end
end
