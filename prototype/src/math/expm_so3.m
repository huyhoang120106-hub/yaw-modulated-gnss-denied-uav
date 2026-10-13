function R = expm_so3(phi)
%EXPM_SO3 Exponential map from a rotation vector to a rotation matrix (Rodrigues).
th = sqrt(phi(1)^2 + phi(2)^2 + phi(3)^2);
if th < 1e-8
    S = skew(phi);
    R = eye(3) + S + 0.5*(S*S);
else
    K = skew(phi/th);
    R = eye(3) + sin(th)*K + (1 - cos(th))*(K*K);
end
end
