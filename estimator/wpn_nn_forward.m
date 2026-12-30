function [Y, A] = wpn_nn_forward(net, X)
%WPN_NN_FORWARD MLP of WP-N: Y (n_out x N) from inputs X (n_in x N), physical units.
%   [Y, A] = WPN_NN_FORWARD(net, X): standardized inputs (net.mu, net.sd), tanh hidden
%   layers net.W{1:end-1}, net.b, linear output layer, de-standardized output
%   (net.ymu, net.ysd). A{1} = standardized X, A{l + 1} = hidden activations; the last
%   cell is the standardized output (for WPN_NN_TRAIN).
nl = numel(net.W);
A = cell(1, nl + 1);
A{1} = (X - net.mu)./net.sd;
for l = 1:nl - 1
    A{l + 1} = tanh(net.W{l}*A{l} + net.b{l});
end
A{nl + 1} = net.W{nl}*A{nl} + net.b{nl};
Y = A{nl + 1}.*net.ysd + net.ymu;
end
