function D = p3n_draw_run(p, p3, n3, seed, T)
%P3N_DRAW_RUN Random draws of one S5 3D flight (CLAUDE.md rule 4), fixed order.
%   D = P3N_DRAW_RUN(p, p3, n3, seed, T): D = P3_DRAW_RUN(p, p3, seed, T) unchanged (every B3 draw
%   identical), then
%   stream RAND_STREAM(seed + n3.stream_offset) (700000), in this order:
%     u_td (2)   truth drag linear share, x, y  (P3N_TRUTH_DRAG)
%     u_gv (1)   GNSS velocity sigma within n3.gnss_vel.sigma_range
%     u_vib (2)  vehicle within the vibration group, start offset
%     Ngv (3 x ng)  GNSS velocity noise, one column per GNSS epoch
%     u_mag (1)  magnetometer noise sigma within n3.mag.noise_range (appended after Ngv, ticket T-S2)
%     Nm (3 x floor(T n3.mag.rate))  magnetometer noise, one column per sample (appended, T-S2)
%   and the stream RAND_STREAM(seed + 500000) of B3b exactly as P3_MISSION draws it (kept for the E0-3D
%   family): u_drag (3), u_gust (2), Nh (1 x round(T/dt)) heading noise. S5_design.md Section 3.
D = p3_draw_run(p, p3, seed, T);
T = D.T;
rs = rand_stream(seed + n3.stream_offset);
D.u_td = stream_rand(rs, 2, 1);
D.u_gv = stream_rand(rs, 1, 1);
D.u_vib = stream_rand(rs, 2, 1);
ng = floor(T*p3.gnss.rate);
D.Ngv = stream_randn(rs, 3, ng);
D.u_mag = stream_rand(rs, 1, 1);
D.Nm = stream_randn(rs, 3, floor(T*n3.mag.rate));
rs2 = rand_stream(seed + n3.stream_offset_b3b);
D.u_drag = 2*stream_rand(rs2, 3, 1) - 1;
D.u_gust = 2*stream_rand(rs2, 2, 1) - 1;
D.Nh = stream_randn(rs2, 1, round(T*p.imu.rate));
end
