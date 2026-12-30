function a = akf_params()
%AKF_PARAMS Settings of the two published noise-adaptive competitors of stage G3e (AKF_EKF_STEP;
%   sources read, analysis/staged/env/LIT_competitors.md). Each source states its settings in epochs of
%   its own filter; this filter runs at 200 Hz (accelerometer rows) and 5 Hz (GNSS). Both readings
%   are flown and pre-declared (G3e_criteria.md): the count of epochs as published ('iaer', 'iaeq',
%   'vb') and the same memory in seconds ('iaert', 'iaeqt', 'vbt'); the competitor scores its best.
a.iae_N = 20;                       % [epochs] SOURCE: Mohamed, diss. Calgary 1999 (UCGE 20127), Sec. 5.2.3 and ch. 9 concl. 12: 20 epochs suitable
                                    % (the journal paper, J. Geodesy 73 (1999) Sec. 4.1, chose 100 epochs for its own test: a
                                    % sensitivity case if needed; the paper cites the dissertation for 20)
a.iae_n_src = 15;                   % [-] SOURCE: same, Sec. 5.2.3: the 15-state filter that window was chosen for ("slightly larger than the number of states")
a.iae_T = 20;                       % [s] SOURCE: same, Sec. 5.2.6: windows of 10, 20, 50, 100 s at 1 Hz updates; 20 epochs = 20 s
a.vb_rho = 1 - exp(-4);             % [-] SOURCE: Sarkka & Nummenmaa, IEEE TAC 54 (2009), Sec. III: rho = 1 - exp(-4)
a.vb_dt_src = 0.1;                  % [s] SOURCE: same, Sec. III: time step 1/10 s of that example
a.vb_n_iter = 2;                    % [-] SOURCE: same, Sec. III: N = 2 fixed-point iterations
a.vb_alpha0 = 1;                    % [-] SOURCE: same, Sec. III: prior Inv-Gamma(1, .) (shape 1); scale = shape x E0's default variance
end
