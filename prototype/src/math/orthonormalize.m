function R = orthonormalize(R)
%ORTHONORMALIZE Project a nearly orthogonal matrix back onto SO(3).
[U, ~, V] = svd(R);
R = U*diag([1, 1, det(U*V')])*V';
end
