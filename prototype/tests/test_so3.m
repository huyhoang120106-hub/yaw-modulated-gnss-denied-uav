function test_so3()
%TEST_SO3 Exponential/logarithm maps and Euler conversions are consistent.
rng(1);
for k = 1:50
    phi = randn(3, 1);
    phi = phi/norm(phi)*(3*rand);      % angles in [0, 3) rad
    R = expm_so3(phi);
    assert(norm(R'*R - eye(3)) < 1e-12, 'expm_so3 is not orthogonal');
    assert(abs(det(R) - 1) < 1e-12, 'expm_so3 has det ~= 1');
    assert(norm(logm_so3(R) - phi) < 1e-9, 'logm_so3(expm_so3(phi)) ~= phi');
    e = [0.8*(2*rand - 1); 1.2*(2*rand - 1); pi*(2*rand - 1)];
    assert(norm(rot_to_euler(euler_to_rot(e(1), e(2), e(3))) - e) < 1e-9, 'Euler round trip');
end
phi = [0; 0; pi - 1e-8];
assert(norm(logm_so3(expm_so3(phi)) - phi) < 1e-6, 'logm_so3 near pi');
assert(norm(expm_so3([1e-10; 0; 0]) - eye(3)) < 1e-9, 'expm_so3 small angle');
assert(abs(wrap_to_pi(3*pi) + pi) < 1e-12 || abs(wrap_to_pi(3*pi) - pi) < 1e-12, 'wrap_to_pi');
end
