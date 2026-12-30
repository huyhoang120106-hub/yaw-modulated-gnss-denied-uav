% S5_E3X_JAC Symbolic derivation of the e3x drag Jacobians (stage S5, ticket T-E; S5_design.md Section 4, J-E1, J-E2).
%   Derives Ab = d fd / d vb and Fkd = d fd / d kd of the mixed drag law
%       fd = -(d0 + D1 diag(kd) vb + |vb| D2 diag(kd) vb)
%   (D1, D2 diagonal, as the truth's) and the chain-rule rows of the velocity equation
%       a = R Sxy fd(R'(v - w)) / m :   d a / d v = G, d a / d w = -G, d a / d kd = R Sxy Fkd / m, G = R Sxy Ab R' / m
%   and errors if they differ from the formulas of the design (E3X_DRAG, E3X_DYN). Needs the Symbolic Math
%   Toolbox (MATLAB) or the Octave 'symbolic' package, as the other analysis/ scripts; run from the repo root
%   after add_project_paths. No random draw, no flight.
vb = sym('b', [3 1]); assume(vb, 'real');
kd = sym('k', [3 1]); assume(kd, 'real');
d0 = sym('d0_', [3 1]); assume(d0, 'real');
a1 = sym('a', [3 1]); assume(a1, 'positive');      % D1 = diag(a1)
c2 = sym('c', [3 1]); assume(c2, 'positive');      % D2 = diag(c2)
D1 = diag(a1);
D2 = diag(c2);
K = diag(kd);
nv = sqrt(vb.'*vb);
fd = -(d0 + D1*K*vb + nv*(D2*K*vb));
Ab_sym = jacobian(fd, vb);
Fkd_sym = jacobian(fd, kd);
% formulas of the design (E3X_DRAG)
Ab_f = -(D1*K + D2*K*(nv*eye(3) + (vb*vb.')/nv));
Fkd_f = -(D1 + nv*D2)*diag(vb);
if ~isequal(simplify(Ab_sym - Ab_f), sym(zeros(3)))
    error('s5_e3x_jac:Ab', 'Ab differs from -(D1k + D2k(|vb| I + vb vb''/|vb|))');
end
if ~isequal(simplify(Fkd_sym - Fkd_f), sym(zeros(3)))
    error('s5_e3x_jac:Fkd', 'Fkd differs from -(D1 + |vb| D2) diag(vb)');
end
% chain rule through the body rotation: vb = R'(v - w), a = R Sxy fd / m (R generic: the chain rule needs no orthogonality)
R = sym('R', [3 3]); assume(R, 'real');
v = sym('v', [3 1]); assume(v, 'real');
w = sym('w', [3 1]); assume(w, 'real');
m = sym('m'); assume(m, 'positive');
Sxy = diag([1 1 0]);
vbR = R.'*(v - w);
fdR = subs(fd, vb, vbR);
acc = R*Sxy*fdR/m;
Gs = jacobian(acc, v);
Ab_R = subs(Ab_f, vb, vbR);
Gf = R*Sxy*Ab_R*R.'/m;
if ~isequal(simplify(Gs - Gf), sym(zeros(3)))
    error('s5_e3x_jac:G', 'd a / d v differs from R Sxy Ab R''/m');
end
if ~isequal(simplify(jacobian(acc, w) + Gf), sym(zeros(3)))
    error('s5_e3x_jac:Gw', 'd a / d w differs from -G (wbar, wz, wg columns)');
end
Fkd_R = subs(Fkd_f, vb, vbR);
if ~isequal(simplify(jacobian(acc, kd) - R*Sxy*Fkd_R/m), sym(zeros(3)))
    error('s5_e3x_jac:Fkd_v', 'd a / d kd differs from R Sxy Fkd / m');
end
% numeric agreement with the code at one point (E3X_DRAG)
dm = struct('d0', [0.05; -0.04; 0.02], 'D1', diag([0.3 0.25 0.3]), 'D2', diag([0.36 0.28 0.35]));
kd0 = [1.1; 0.9; 1.05];
vb0 = [4; -1.5; 0.7];
Rn = eye(3);
[~, Ab_n, Fkd_n] = e3x_drag(vb0, Rn, zeros(3, 1), dm, kd0, 1e-9);
sub_s = [vb; kd; d0; a1; c2];
sub_n = [vb0; kd0; dm.d0; diag(dm.D1); diag(dm.D2)];
if max(max(abs(double(subs(Ab_sym, sub_s, sub_n)) - Ab_n))) > 1e-12 || max(max(abs(double(subs(Fkd_sym, sub_s, sub_n)) - Fkd_n))) > 1e-12
    error('s5_e3x_jac:code', 'E3X_DRAG differs from the symbolic Jacobians');
end
disp('s5_e3x_jac: Ab, Fkd, d a / d (v, w, kd) equal the design formulas and E3X_DRAG');
