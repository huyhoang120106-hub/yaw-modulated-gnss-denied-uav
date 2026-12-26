function [r, J] = env_nn_eval(nn, vr)
%ENV_NN_EVAL Learned drag residual of stage ENV0b (hybrid model) and its Jacobian.
%   [r, J] = ENV_NN_EVAL(nn, vr): nn.net an MLP of WPN_NN_FORWARD (tanh hidden layers, linear
%   output), nn.box (2 x 2) the training range [min, max] of each input; vr (2 x 1) the body-frame
%   air velocity [m/s]. r (2 x 1) the residual specific force [m/s^2] added to the physical drag
%   term f_d / m; J = dr / dvr (2 x 2). Inputs are clipped to the box (no extrapolation): the
%   Jacobian column of a clipped input is zero.
net = nn.net;
lo = nn.box(:, 1);
hi = nn.box(:, 2);
vc = min(max(vr, lo), hi);
[r, A] = wpn_nn_forward(net, vc);
nl = numel(net.W);
J = net.W{nl};
for l = nl - 1:-1:1
    J = J*((1 - A{l + 1}.^2).*net.W{l});
end
J = (net.ysd.*J)./(net.sd.');
inside = (vr > lo) & (vr < hi);
J = J.*(inside.');
end
