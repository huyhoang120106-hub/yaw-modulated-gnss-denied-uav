% TEST_OC_NEES Stage OC: NEES of the final pass (sample choice, covariance layout, consistency on draws).
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
% layout and sample choice: flyer j = 1 (rows 3:4 of ev, 4:6 of Pp); entry at 100 s after the loss
e2.t = 0:1:300;
nt = numel(e2.t);
e2.ev = NaN(4, nt);
e2.Pp = NaN(6, nt);
e2.ev(3:4, :) = repmat([3; 4], 1, nt);
e2.Pp(4:6, :) = repmat([4; 1; 9], 1, nt);
q = oc_nees(e2, 1, 100, [5 60 250]);
P = [4 1; 1 9];
assert(abs(q.nees(1) - [3 4]*(P\[3; 4])) < 1e-12 && abs(q.e(1) - 5) < 1e-12 && abs(q.s(1) - sqrt(13)) < 1e-12, 'layout');
assert(isnan(q.nees(3)) && isnan(q.e(3)), 'beyond the log: NaN');
e2.ev(3:4, 161) = NaN;              % t = 160 s: member stopped
q = oc_nees(e2, 1, 100, 60);
assert(isnan(q.nees), 'missing sample: NaN');
q = oc_nees(e2, 1, 100.3, 5);
assert(~isnan(q.nees), 'nearest sample within 0.5 s');
q = oc_nees(e2, 1, 100, 5, [-60 -1]);
assert(numel(q.ng) == 60 && all(abs(q.ng - [3 4]*(P\[3; 4])) < 1e-12), 'GNSS-phase window: t 40..99 s');
q = oc_nees(e2, 1, 200, 5, [-60 -1]);
assert(numel(q.ng) == 59, 'GNSS-phase window: the missing sample (t 160 s) dropped');
% consistency on draws: errors drawn from P give median NEES / 1.386 near 1; P four times too small gives near 4
rs = rand_stream(1);
L = chol(P, 'lower');
nd = 4000;
r1 = zeros(1, nd);
r4 = zeros(1, nd);
for i = 1:nd
    f.t = 0;
    f.ev = [NaN; NaN; L*stream_randn(rs, 2, 1)];
    f.Pp = [NaN(3, 1); 4; 1; 9];
    r1(i) = oc_nees(f, 1, 0, 0).nees;
    f.Pp = [NaN(3, 1); 1; 0.25; 2.25];
    r4(i) = oc_nees(f, 1, 0, 0).nees;
end
assert(abs(median(r1)/1.386 - 1) < 0.1 && abs(median(r4)/1.386 - 4) < 0.4, 'consistency ratio');
disp('test_oc_nees PASS');
