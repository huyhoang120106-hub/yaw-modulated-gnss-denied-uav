% TEST_E1J Script-based tests for the block second-difference noise estimate of E1G_PRE (stage V2, estimator
% E1j): it equals the per-sample variance for white noise, is not biased by a slow drag signal, and on a
% real coloured vibration (data/vib_real.csv) it tracks the long-run variance at the block scale where the
% white statistic (a_k - a_k-1)^2 / 2 does not.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_e1j.m')
root = add_project_paths();
g = struct('noise_est', 'blk2', 'n_blk', 40, 'a_blk', exp(-40*0.005/5), 'a_n', exp(-0.005/5), 's_nom2', 0, ...
    'noise_adapt', true);
E0 = struct('g', g, 'oc', struct('Ram', diag([0.01 0.01 0.01])), 'dn', [0; 0], 'ap', [NaN; NaN], ...
    'bs', [0; 0], 'bn', 0, 'bm', NaN(2, 2));
T = textscan(fileread(fullfile(root, 'data', 'vib_real.csv')), '%f %f %f', 'Delimiter', ',', 'HeaderLines', 1);

%% White noise: the estimate equals the per-sample variance; a slow ramp (drag signal) does not bias it
rs = rand_stream(92107);
n = 40000;
z = stream_randn(rs, 2, n);
E = E0;
Ew = E0;
Ew.g.noise_est = 'diff';
for k = 1:n
    a = 0.85*z(:, k) + [0.3; -0.2]*(k*0.005/60);   % 0.85 m/s^2 white + a slow drag change
    E = e1g_pre(E, a);
    Ew = e1g_pre(Ew, a);
end
assert(all(abs(E.dn/0.85^2 - 1) < 0.15), sprintf('white: %s', mat2str(E.dn', 3)));
assert(all(abs(Ew.dn/0.85^2 - 1) < 0.15), 'white: the diff statistic agrees');

%% Real coloured vibration: the block estimate is within 2x of the long-run block variance, the diff is not
iv = T{1};
h = [T{2}(iv == 4).'; T{3}(iv == 4).'];            % vehicle 4 (high-frequency vibration, q 0.04)
nb = floor(size(h, 2)/40);
v40 = 40*var(squeeze(mean(reshape(h(:, 1:nb*40), 2, 40, nb), 2)), 0, 2);
E = E0;
Ew = E0;
Ew.g.noise_est = 'diff';
Db = zeros(2, 0);
Dw = zeros(2, 0);
for k = 1:size(h, 2)
    E = e1g_pre(E, h(:, k));
    Ew = e1g_pre(Ew, h(:, k));
    if k > 8000 && mod(k, 40) == 0
        Db(:, end + 1) = E.dn; %#ok<SAGROW>
        Dw(:, end + 1) = Ew.dn; %#ok<SAGROW>
    end
end
rb = mean(Db, 2)./v40;
rw = mean(Dw, 2)./v40;
assert(all(rb > 0.5 & rb < 2), sprintf('block / v40 %s', mat2str(rb', 3)));
assert(all(rw > 5), sprintf('diff / v40 %s (the white statistic is far off on this vehicle)', mat2str(rw', 3)));
disp('test_e1j PASS');
