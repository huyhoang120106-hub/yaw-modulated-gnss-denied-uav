function n3 = p3n_params(p, p3)
%P3N_PARAMS Settings of stage S5 (the 3D port of the NM mission and flyers): sensor and truth-drag part.
%   n3 = P3N_PARAMS(p, p3), p = the WORST-case params of P3_RUN (wpn_sk8px4), p3 = P3_SK8PX4(...).
%   Design: analysis/staged/env/S5_design.md Sections 0, 3. Every value carries one class tag
%   (checks/p3_param_classes.m): SOURCE / STATE / RANGE / NUMERIC / CHECK. The mission part (item M) is
%   added by its own ticket. Nothing here is read from the truth.
nw = wpn_params(p);                % SOURCE: the 2D settings (GNSS velocity range), reused so the two cannot drift

% --- random draws (S5_design.md Section 0) -------------------------------------------------------
n3.stream_offset = 700000;          % [-] NUMERIC: seed offset of the S5 stream; no RAND_STREAM(seed + 700000) existed (grep 2026-12-13), B3 streams use seed, +500000, +600000
n3.stream_offset_b3b = 500000;    % [-] SOURCE: p3_mission.m:80, the B3b second stream (estimator draws, heading noise), kept for the E0-3D family

% --- truth drag per seed (tdb2a in 3D; env_run.m:216-219, wpn_simulate.m:399-403) --------------------
n3.truth_drag.case = 'tdb2a';       % [-] NUMERIC: truth drag law, 'tdb2a' (share drawn per seed) or 'L' (CB linear fit, S7 sensitivity case)
n3.truth_drag.range = [0.68 0.98];  % [-] RANGE: B2a D5 IQR of the linear share at V_ref, x axis (analysis/staged/B2a.md); y = x draw, z = y (no vertical data)
n3.truth_drag.V_ref = 10;           % [m/s] SOURCE: B2a D5 airspeed (analysis/staged/B2a.md), as e1_ranges.m G.V_ref
n3.truth_drag.linear_D1 = p.drag.linear_fit.D1;   % [N s/m] SOURCE: CB Sec. IV-B linear fit, case 'L' (p3_run.m)

% --- GNSS velocity (Doppler), drawn per flight ----------------------------------------------------
n3.gnss_vel.sigma_range = nw.gnss_vel.sigma_range;   % [m/s] RANGE: per-axis std, [UBX] 0.05 m/s read as circular or per-axis figure (wpn_params.m:123)
n3.gnss_vel.vert = p3.gnss.vert;    % [-] RANGE: vertical / horizontal ratio, taken as the position's (the receiver data sheet gives no vertical velocity figure; GIẢ THUYẾT)

% --- real vibration (data/vib_real3.csv; README_vib.md) --------------------------------------------
n3.vib.file = 'vib_real3.csv';      % [-] SOURCE: data/vib_real3.csv, 12 healthy vehicles of RV2, ax, ay, az high-passed (README_vib.md)
n3.vib.lim = [0.6 1.3];             % [m/s^2] CHECK: group bounds of the horizontal per-sample sigma (low < 0.6 <= mid < 1.3 <= high), as env_run.m:235
n3.vib.n_cols = 4;                  % [-] NUMERIC: columns of the file (vehicle, ax, ay, az)

% --- measured wind segment (item W; data/s3_wind.mat) ----------------------------------------------
n3.wind.cm_per_m = 100;             % [cm/s per m/s] SOURCE: unit of data/s3_wind.mat segs_cms (int16 cm/s; analysis/staged/env/S5_design.md Section 2)
n3.wind.n_hold = 2;                 % [samples] NUMERIC: samples read past the flight window by the linear interpolation, held at the last value (as wpn_simulate.m:348-353)
end
