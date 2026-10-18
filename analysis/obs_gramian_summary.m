function s = obs_gramian_summary(W, tol)
%OBS_GRAMIAN_SUMMARY Unobservable directions and accelerometer-bias information of a Gramian.
%   s = OBS_GRAMIAN_SUMMARY(W, tol): eigenvalues below tol times the largest
%   count as unobservable.
%   s.null_dim      number of such eigenvalues
%   s.null          the corresponding eigenvectors, summarised by OBS_NULL_SUMMARY in s.null_info
%   s.ba_info_min   smallest eigenvalue of the b_a Schur complement
%                   W_bb - W_bo pinv(W_oo) W_ob: information about the
%                   worst-observed b_a direction when every other state is
%                   unknown too (0 = not observable)
%   s.ba_info_rel   the same divided by the largest eigenvalue of W
%   s.ba_observable s.ba_info_rel above tol (below it the value is rounding noise)
names = obs_state_names();
[V, D] = eig(0.5*(W + W.'));
[lam, order] = sort(diag(D));
V = V(:, order);
small = lam < tol*lam(end);
s.eig = lam;
s.null_dim = sum(small);
s.null = V(:, small);
s.null_info = obs_null_summary(s.null, 1e-3);

ib = find(strncmp(names, 'ba_', 3));
io = setdiff(1:numel(names), ib);
Woo = W(io, io);
S = W(ib, ib) - W(ib, io)*pinv(Woo, tol*max(abs(eig(Woo))))*W(io, ib);
S = 0.5*(S + S.');
s.ba_info = sort(eig(S));
s.ba_info_min = s.ba_info(1);
s.ba_info_rel = s.ba_info_min/lam(end);
s.ba_observable = s.ba_info_rel > tol;
end
