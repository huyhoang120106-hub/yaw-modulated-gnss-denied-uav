function [a, b, c] = akf3_group_update(op, varargin)
%AKF3_GROUP_UPDATE Stage S5, ticket T-A: the update kernels of AKF_EKF_STEP (the local functions group_update, win_push, kf_update
%   of estimator/akf_ekf_step.m:105-169, copied as one public function, working in ERROR space: the caller injects the
%   correction). The mode switch is the first argument.
%   [dx, P, B] = AKF3_GROUP_UPDATE('group', mode, P, res, H, R0, keep, B, n_iter)
%       one measurement group's update with its adaptive block B (AKF3_INIT). res the group's residual (linearised at the
%       prior), H its Jacobian (m x n), R0 the default R (m x m), keep the consider mask (n x 1, 0 = no correction) or [].
%         'iaer'  Mohamed & Schwarz, J. Geodesy 73 (1999) 193-203; Mohamed, diss. Univ. Calgary 1999, eq. 4.17, 4.24: update with
%                 R = diag(B.R) once the window holds N epochs (before: R0); then r = res - H dx (linearised z - h(x+)), pushed
%                 squared, and B.R = mean over the window + diag(H P+ H'), from the next epoch of the group
%         'vb'    Sarkka & Nummenmaa, IEEE TAC 54 (2009) 596-600, Algorithm 1 (EKF form): alpha = 1/2 + rho alpha, beta- = rho beta,
%                 then n_iter fixed-point iterations { update from the prior with R = diag(beta / alpha); beta = beta- +
%                 (r.^2 + diag(H P H')) / 2 }
%   B = AKF3_GROUP_UPDATE('push', B, v)   moving window of the last B.N column vectors (circular buffer, running sum, exact re-sum
%       at each wrap)
%   [dx, P] = AKF3_GROUP_UPDATE('kf', P, r, H, Rm, keep)   Kalman update in Joseph form, dx = K r, K masked by keep
%   Nothing here reads the truth.
switch op
    case 'group'
        [a, b, c] = group_update(varargin{:});
    case 'push'
        a = win_push(varargin{:});
    case 'kf'
        [a, b] = kf_update(varargin{:});
    otherwise
        error('akf3_group_update:op', 'unknown operation %s', op);
end
end

function [dx, P, B] = group_update(mode, P, res, H, R0, keep, B, n_iter)
switch mode
    case 'iaer'
        Rm = R0;
        if B.n >= B.N
            Rm = diag(B.R);
        end
        [dx, P] = kf_update(P, res, H, Rm, keep);
        rr = res - H*dx;                % residual r = z - h(x+), linearised (eq. 4.17)
        B = win_push(B, rr.^2);
        if B.n >= B.N
            B.R = B.s/B.N + diag(H*P*H.');      % eq. 4.24, diagonal case
        end
    case 'vb'
        al = 0.5 + B.rho*B.al;          % Algorithm 1: predicted alpha, beta (eq. 8), then alpha update
        bm = B.rho*B.be;
        be = bm;
        Pm = P;
        for it = 1:n_iter
            [dx, P] = kf_update(Pm, res, H, diag(be./al), keep);
            rr = res - H*dx;            % y - h(m), linearised at the prior (EKF form)
            be = bm + (rr.^2 + diag(H*P*H.'))/2;
        end
        B.al = al;
        B.be = be;
        B.n = B.n + 1;
    otherwise
        error('akf3_group_update:mode', 'unknown mode %s', mode);
end
end

function B = win_push(B, v)
% Moving window of the last B.N column vectors (circular buffer, running sum; exact re-sum at each wrap).
B.i = mod(B.i, B.N) + 1;
B.s = B.s - B.buf(:, B.i) + v;
B.buf(:, B.i) = v;
B.n = B.n + 1;
if B.i == B.N
    B.s = sum(B.buf, 2);
end
end

function [dx, P] = kf_update(P, r, H, Rm, keep)
% Kalman update in Joseph form (as AKF_EKF_STEP's kf_update); keep: consider-state mask or [].
PHt = P*H.';
K = PHt/(H*PHt + Rm);
if ~isempty(keep)
    K = K.*keep;
end
dx = K*r;
IKH = eye(size(P, 1)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
