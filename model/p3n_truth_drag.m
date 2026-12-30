function pl = p3n_truth_drag(pl, u_td, n3)
%P3N_TRUTH_DRAG Truth drag of one S5 flight: tdb2a in 3D (S5_design.md Section 3).
%   pl = P3N_TRUTH_DRAG(pl, u_td, n3), pl a platform (P3_PARAMS), u_td (2 x 1, uniform in (0, 1): x, y draws),
%   n3 = P3N_PARAMS. Case 'tdb2a': linear share sh = range(1) + u_td diff(range) for x, y and z = y
%   (as p3_run.m:32, RANGE: no vertical data); M = diag(CB D2);
%   D1 = diag(sh .* M V_ref), D2 = diag((1 - sh) .* M)  (wpn_simulate.m:399-403).
%   Case 'L': the CB linear fit, D1 = linear_D1, D2 = 0 (p3_run.m:35-37).
td = n3.truth_drag;
switch td.case
    case 'tdb2a'
        sh = td.range(1) + u_td(:)*(td.range(2) - td.range(1));
        sh = [sh; sh(2)];
        M = diag(pl.D2);
        pl.D1 = diag(sh.*M*td.V_ref);
        pl.D2 = diag((1 - sh).*M);
    case 'L'
        pl.D1 = td.linear_D1;
        pl.D2 = zeros(size(pl.D2));
    otherwise
        error('p3n_truth_drag:case', 'unknown truth drag case %s', td.case);
end
end
