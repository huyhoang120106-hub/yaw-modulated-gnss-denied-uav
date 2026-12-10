% TEST_E1G_DRAGFIT Script-based matlab.unittest tests for E1G_DRAGFIT (stage DR): the batch drag
% calibration recovers the drag of a known law at the cruise air velocity, picks the form, and is not a
% filter. Run: addpath('checks'); add_project_paths; runtests('tests/test_e1g_dragfit.m')

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
rs = rand_stream(92103);
n = 300;                            % 60 s of fixes at 5 Hz (the figure-eight window)
tt = (0:n - 1)*0.2;
U = 2.8*[sin(2*pi*tt/45); sin(4*pi*tt/45)];      % figure-eight ground velocity, peak 2.8 m/s
PSI = (pi/2)*sin(2*pi*2*tt/45);                  % two heading cycles of +/-90 deg
w = [3; -2];
z = stream_randn(rs, 2, n);
g = struct('n_min_cal', 100, 'chunk', 25, 'wmax', 15, 'wstep', 1, 'wtol', 1e-3, 'maxfev', 400, ...
    'sig_floor_rel', 0.02);
c1 = [0.20; 0.18];                  % linear part per unit mass [1/s]
c2 = [0.006; 0.005];                % quadratic part per unit mass [1/m]
b = [0.04; -0.03];
Vc = [7; -1];                       % a cruise air velocity (body) for the check
A = zeros(2, n);
for j = 1:n
    cp = cos(PSI(j));
    sp = sin(PSI(j));
    v = [cp, sp; -sp, cp]*(U(:, j) - w);
    A(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.03*z(:, j);
end
dtrue = c1.*Vc + c2.*(norm(Vc)*Vc);

%% Mixed, linear-dominated law: the drag at cruise is recovered within 15 %; wind found
cal = e1g_dragfit(U, PSI, A, g);
assert(cal.ok);
if cal.form == 'Q'
    dc = cal.c.*(norm(Vc)*Vc);
else
    dc = cal.c.*Vc;
end
assert(all(abs(dc./dtrue - 1) < 0.15), sprintf('form %s, ratio %s', cal.form, mat2str(dc./dtrue, 3)));
assert(norm(cal.w - w) < 0.5 && all(cal.sig_rel >= 0.02));

%% Pure quadratic law: form Q chosen, coefficient within 5 %
Aq = zeros(2, n);
for j = 1:n
    cp = cos(PSI(j));
    sp = sin(PSI(j));
    v = [cp, sp; -sp, cp]*(U(:, j) - w);
    Aq(:, j) = -(0.02*norm(v)*v) + b + 0.03*z(:, j);
end
cq = e1g_dragfit(U, PSI, Aq, g);
assert(cq.ok && cq.form == 'Q' && all(abs(cq.c/0.02 - 1) < 0.05), sprintf('%s %s', cq.form, mat2str(cq.c', 3)));

%% Too few fixes: not calibrated
c0 = e1g_dragfit(U(:, 1:50), PSI(1:50), A(:, 1:50), g);
assert(~c0.ok);

%% Stage NM: heading held, the filter's own wind per fix (W): the drag at cruise is recovered within 20 %
% (with a free constant wind the same data give form Q, a wind of about 60 m/s and 6 % of the drag: NM_pilot.txt)
P0 = zeros(1, n);                   % heading held (the NM figure-eight)
Ah = zeros(2, n);
for j = 1:n
    v = U(:, j) - w;
    Ah(:, j) = -(c1.*v + c2.*(norm(v)*v)) + b + 0.03*z(:, j);
end
Wf = w + [0.5; -0.3] + 0.1*stream_randn(rs, 2, n);   % a filter's wind estimate: offset and noise
cw = e1g_dragfit(U, P0, Ah, g, Wf);
assert(cw.ok);
if cw.form == 'Q'
    dw = cw.c.*(norm(Vc)*Vc);
else
    dw = cw.c.*Vc;
end
assert(all(abs(dw./dtrue - 1) < 0.20), sprintf('form %s, ratio %s', cw.form, mat2str(dw./dtrue, 3)));
assert(norm(cw.w - mean(Wf, 2)) < 1e-12);
