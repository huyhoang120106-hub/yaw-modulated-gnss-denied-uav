function R = rot2d(psi)
%ROT2D Heading rotation of the 2D prototype: body x-y to North-East.
%   R = ROT2D(psi) = [cos psi, -sin psi; sin psi, cos psi]. psi is the yaw
%   angle from North toward East (NED convention); dR/dpsi = R*[0 -1; 1 0].
c = cos(psi);
s = sin(psi);
R = [c, -s; s, c];
end
