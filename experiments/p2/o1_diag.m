function S = o1_diag(od, set, seeds, flyers)
%O1_DIAG Stage O1 (analysis/staged/env/O1_criteria.md): where does E1g lose to E0+noise at low vibration?
%   No new flight: reads the G3d files (set 'g3d', G3D_CELLS seeds; flyers default {'e1g', 'e0c', 'e0p'}).
%   From the flying estimator's position-error vector after the loss (1 Hz log, env.ev), a least-squares fit
%   e(t) = e0 + v0 t + a t^2 / 2 per axis over t in [1, T_fit] s gives the position error e0, the velocity
%   error v0 (= the air-velocity / wind error at the loss) and the error acceleration a (what happens after
%   the loss). Per core cell: medians of |e0|, |v0|, |a| and the paired Hodges-Lehmann ratios of flyer 1 to
%   flyers 2 and 3 with 95 % CI (WSR_HL on log ratios). Flights that lost control before T_fit are left out.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'g3d';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[~, s0, ~, cells, ~, core] = g3d_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
if nargin < 4 || isempty(flyers)
    flyers = {'e1g', 'e0c', 'e0p'};
end
T_fit = 10;                         % [s] CHECK: fit window after the loss (O1_criteria.md)
qn = {'|e0| [m]', '|v0| [m/s]', '|a| [m/s^2]'};
nf = numel(flyers);
nc = numel(cells);
ns = numel(seeds);
Q = NaN(nc, ns, nf, 3);
for ic = 1:nc
    c = cells(ic);
    for im = 1:nf
        for is = 1:ns
            f = fullfile(od, sprintf('%s_%s_v%d_%s_Y0_cl%s_%d.mat', set, c.wind, round(c.speed), c.model, ...
                flyers{im}, seeds(is)));
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                continue;
            end
            S0 = Z.r.mis.S0(1);
            td = S0.diverged - Z.r.t_loss;
            e = S0.env;
            j = find(strcmp(Z.r.bank, flyers{im}), 1);
            k = e.t >= 1 & e.t <= T_fit;
            if (isfinite(td) && td < T_fit) || sum(k) < 4
                continue;
            end
            t = e.t(k).';
            Y = e.ev(2*j + (1:2), k).';
            B = [ones(numel(t), 1), t, t.^2/2]\Y;   % rows: e0, v0, a; columns: north, east
            Q(ic, is, im, :) = sqrt(sum(B.^2, 2));
        end
    end
end
fprintf('O1 [%s]: error at / after the loss of the flying estimator, fit t = 1-%d s, seeds %d-%d\n', set, ...
    T_fit, seeds(1), seeds(end));
for ic = 1:nc
    fprintf('%s_v%d_%s%s\n', cells(ic).wind, round(cells(ic).speed), cells(ic).model, ...
        ifelse(any(core == ic), '', '  (reported)'));
    for q = 1:3
        md = NaN(1, nf);
        for im = 1:nf
            x = Q(ic, :, im, q);
            x = x(isfinite(x));
            if ~isempty(x)
                md(im) = median(x);
            end
        end
        fprintf('  %-12s median', qn{q});
        for im = 1:nf
            fprintf(' %s %.3g', flyers{im}, md(im));
        end
        for im = 2:nf
            a = Q(ic, :, 1, q);
            b = Q(ic, :, im, q);
            kk = isfinite(a) & isfinite(b) & a > 0 & b > 0;
            if sum(kk) >= 5
                [~, ~, hl, ci] = wsr_hl(log(a(kk)./b(kk)));
                fprintf('; %s / %s %.2f [%.2f, %.2f] (%d)', flyers{1}, flyers{im}, exp(hl), exp(ci(1)), ...
                    exp(ci(2)), sum(kk));
            end
        end
        fprintf('\n');
    end
end
S = struct('Q', Q, 'flyers', {flyers}, 'cells', cells);
end

function s = ifelse(c, a, b)
if c
    s = a;
else
    s = b;
end
end
