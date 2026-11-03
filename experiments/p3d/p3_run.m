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
    if strcmp(cls, 'light')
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
