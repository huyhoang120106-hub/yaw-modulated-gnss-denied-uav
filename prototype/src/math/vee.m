function v = vee(S)
%VEE Inverse of SKEW: extracts the vector from a skew-symmetric matrix.
v = [S(3,2); S(1,3); S(2,1)];
end
