function s = obs_null_summary(N, tol)
%OBS_NULL_SUMMARY Classify an unobservable subspace (orthonormal columns N).
%   s = OBS_NULL_SUMMARY(N, tol) separates the directions that no sensor can
%   fix without an absolute reference, span{p_N, p_E, v_N+w_N, v_E+w_E}
%   (horizontal position; v and w shifted together = absolute wind), from the
%   rest of N.
%   s.dim             dimension of N
%   s.ba_involved     true if some b_a component of N exceeds tol
%   s.ba_component    largest row norm of N over the b_a states
%   s.n_absolute      dimension of the part of N inside that span
%   s.only_absolute   true if all of N lies inside it
%   s.extra           orthonormal basis of the rest of N (orthogonal to that part)
%   s.lines           text description of every extra direction
names = obs_state_names();
n = numel(names);
idx = @(nm) find(strcmp(names, nm));
A = zeros(n, 4);
A(idx('p_N'), 1) = 1;
A(idx('p_E'), 2) = 1;
A([idx('v_N'), idx('w_N')], 3) = 1/sqrt(2);
A([idx('v_E'), idx('w_E')], 4) = 1/sqrt(2);

s.dim = size(N, 2);
iba = [idx('ba_x'), idx('ba_y'), idx('ba_z')];
s.ba_component = 0;
s.n_absolute = 0;
s.extra = zeros(n, 0);
s.lines = {};
if s.dim == 0
    s.ba_involved = false;
    s.only_absolute = true;
    return;
end
s.ba_component = max(sqrt(sum(N(iba, :).^2, 2)));
s.ba_involved = s.ba_component > tol;

% Directions of N inside span(A): principal angles with cosine 1.
[U, S, ~] = svd(N.'*A);
c = diag(S);
inside = c > 1 - 1e-8;
Q = N*U(:, inside);
s.n_absolute = size(Q, 2);
E = N - Q*(Q.'*N);
[U2, S2, ~] = svd(E, 'econ');
k = sum(diag(S2) > tol);
s.extra = U2(:, 1:k);
s.only_absolute = (k == 0);
for j = 1:k
    v = s.extra(:, j);
    v = v/max(abs(v));
    [~, order] = sort(abs(v), 'descend');
    parts = {};
    for i = order(:).'
        if abs(v(i)) > 1e-3
            parts{end+1} = sprintf('%+.3f %s', v(i), names{i}); %#ok<AGROW>
        end
    end
    s.lines{end+1} = strjoin(parts, ' '); %#ok<AGROW>
end
end
