function th = p2d_trim_tilt(w, psi, tm)
%P2D_TRIM_TILT Tilt that holds the vehicle at rest in the wind w (N-E).
%   th = P2D_TRIM_TILT(w, psi, tm): g*th + R f_d(R'(0 - w))/m = 0.
R = rot2d(psi);
fd = p2d_drag(R.'*(-w), tm.drag);
th = -R*fd/(tm.m*tm.g);
end
