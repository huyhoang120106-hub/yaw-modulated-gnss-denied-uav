function phi = logm_so3(R)
%LOGM_SO3 Logarithm map from a rotation matrix to a rotation vector.
c = max(min((trace(R) - 1)/2, 1), -1);
th = acos(c);
if th < 1e-7
    phi = 0.5*vee(R - R');
elseif pi - th < 1e-6
    % Near pi: R + I ~ 2*a*a', take the axis from its best-conditioned column.
    [~, i] = max(diag(R));
    a = R(:, i);
    a(i) = a(i) + 1;
    a = a/norm(a);
    phi = th*a;
else
    phi = th/(2*sin(th))*vee(R - R');
end
end
