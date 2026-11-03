function [x, f] = p3_truth_step(x, w_cmd, wind, pl, g, h)
%P3_TRUTH_STEP One RK4 step of P3_DERIV over h, inputs held; quaternion renormalized.
%   [x, f] = P3_TRUTH_STEP(x, w_cmd, wind, pl, g, h); f is the specific force (body)
%   at the end of the step.
k1 = p3_deriv(x, w_cmd, wind, pl, g);
k2 = p3_deriv(x + h/2*k1, w_cmd, wind, pl, g);
k3 = p3_deriv(x + h/2*k2, w_cmd, wind, pl, g);
k4 = p3_deriv(x + h*k3, w_cmd, wind, pl, g);
x = x + h/6*(k1 + 2*k2 + 2*k3 + k4);
x(7:10) = x(7:10)/norm(x(7:10));
if nargout > 1
    [~, f] = p3_deriv(x, w_cmd, wind, pl, g);
end
end
