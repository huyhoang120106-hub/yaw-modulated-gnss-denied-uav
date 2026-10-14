function s = tws_null_summary(N, x0, names, tol)
%TWS_NULL_SUMMARY Plain-language reading of an unobservable subspace of the TWS model.
%   s = TWS_NULL_SUMMARY(N, x0, names, tol): N orthonormal columns in the
%   state coordinates of TWS_STATE_NAMES at the point x0, tol = smallest
%   component counted (unit vectors).
%   The subspace is split into the directions no on-board sensor can fix
%   (TWS_STRUCTURAL: pos, off, yaw) and the rest. Each direction of the rest
%   is written in physical coordinates: attitude as a small world-frame
%   rotation (tilt_N, tilt_E, yaw_D) instead of quaternion components.
%   s.dim, s.n_pos, s.n_off, s.n_yaw   dimensions
%   s.rest        basis of the rest (state coordinates)
%   s.lines       one text line per rest direction
%   s.tilt, s.ba, s.wd   largest tilt (N, E), b_a, wd component of the null space
%                 in physical coordinates (0: not involved)
q0 = x0(7:10)/norm(x0(7:10));
d = tws_structural(x0, names);

s.dim = size(N, 2);
[s.n_pos, P1] = part_in(N, d.pos);
[s.n_off, P2] = part_in(N, d.off);
[s.n_yaw, P3] = part_in(N, d.yaw);
Q = orth([P1, P2, P3]);
E = N;
if ~isempty(Q)
    E = N - Q*(Q.'*N);
end
[U, S, ~] = svd(E, 'econ');
k = sum(diag(S) > 1e-6);
s.rest = U(:, 1:k);

[phys, labels] = physical(N, q0, names);
pick = @(lab) cellfun(@(l) any(strcmp(l, lab)), labels);
s.tilt = max([0, sqrt(sum(phys(pick({'tilt_N', 'tilt_E'}), :).^2, 1))]);
s.ba = max([0, sqrt(sum(phys(pick({'ba_x', 'ba_y', 'ba_z'}), :).^2, 1))]);
s.wd = max([0, sqrt(sum(phys(pick({'wd_N', 'wd_E', 'wd_D'}), :).^2, 1))]);

s.lines = {};
[phys_r, labels] = physical(s.rest, q0, names);
for j = 1:k
    v = phys_r(:, j)/max(abs(phys_r(:, j)));
    [~, order] = sort(abs(v), 'descend');
    parts = {};
    for i = order(:).'
        if abs(v(i)) > tol
            parts{end+1} = sprintf('%+.3f %s', v(i), labels{i}); %#ok<AGROW>
        end
    end
    s.lines{end+1} = strjoin(parts, ' '); %#ok<AGROW>
end
end

function [m, P] = part_in(N, A)
% Dimension and basis of the part of span(N) that lies in span(A).
if isempty(N)
    m = 0;
    P = zeros(size(A, 1), 0);
    return;
end
A = orth(A);
[U, S, ~] = svd(N.'*A);
c = diag(S);
inside = c > 1 - 1e-8;
P = N*U(:, inside);
m = size(P, 2);
end

function [Y, labels] = physical(V, q0, names)
% Columns of V with the quaternion components replaced by the world-frame
% rotation 2 vec(dq * q0^-1) = [tilt_N; tilt_E; yaw_D].
iq = 7:10;
rest = setdiff(1:numel(names), iq);
Y = zeros(numel(names) - 1, size(V, 2));
for j = 1:size(V, 2)
    r = quat_mult(V(iq, j), [q0(1); -q0(2:4)]);
    Y(:, j) = [V(1:6, j); 2*r(2:4); V(11:end, j)];
end
labels = [names(rest(rest < 7)), {'tilt_N', 'tilt_E', 'yaw_D'}, names(rest(rest > 10))];
end
