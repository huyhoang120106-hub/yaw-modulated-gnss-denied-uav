function a = akf3_snap(A)
%AKF3_SNAP Stage S5, ticket T-A: the adapted noise of an AKF3_STEP block (no buffers), as WPN_SIMULATE's akf_snap for the 2D
%   members: R_am (3 x 1, accelerometer x, y and heading), R_b (barometer), R_g (3 x 1, GNSS position) as diagonal variances (the
%   default while a window is not full or a prior is fresh), n = [epochs of am; baro; GNSS].
a = struct('mode', A.mode, 'R_am', [], 'R_b', [], 'R_g', [], 'n', [A.am.n; A.b.n; A.g.n]);
switch A.mode
    case 'iaer'
        a.R_am = A.am.R;
        a.R_b = A.b.R;
        a.R_g = A.g.R;
    case 'vb'
        a.R_am = A.am.be./A.am.al;
        a.R_b = A.b.be./A.b.al;
        a.R_g = A.g.be./A.g.al;
    otherwise
        error('akf3_snap:mode', 'unknown mode %s', A.mode);
end
end
