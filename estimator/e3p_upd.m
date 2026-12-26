function [x, P, rej, tr, S] = e3p_upd(x, P, H, innov, R, gate, ix)
%E3P_UPD One scalar measurement update with the PX4 gate (E0P_spec.md Section 5, common rules): S = H P H' + R,
%   test ratio = innov^2 / (gate^2 S), rejected when > 1 (the sample is skipped, nothing else changes);
%   otherwise K = P H' / S, error state dx = -K innov injected into x, Joseph form P = (I - K H) P (I - K H)' + K R K'.
%   H is 1 x 23, innov = prediction - measurement, gate in sigma (Inf: no gate). Returns the test ratio and S.
S = H*P*H.' + R;
if ~(S > 0)
    rej = true;
    tr = Inf;
    return;
end
tr = innov^2/(gate^2*S);
rej = tr > 1;
if rej
    return;
end
K = P*H.'/S;
x = e3p_inject(x, -K*innov, ix);
IKH = eye(ix.n) - K*H;
P = IKH*P*IKH.' + K*R*K.';
P = (P + P.')/2;
end
