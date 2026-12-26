function [net, hist] = wpn_nn_train(X, Y, Xv, Yv, nn)
%WPN_NN_TRAIN Train the WP-N MLP with Adam and early stopping (plain MATLAB).
%   [net, hist] = WPN_NN_TRAIN(X, Y, Xv, Yv, nn): training inputs X (n_in x N), targets
%   Y (n_out x N), validation Xv, Yv; nn = WPN_PARAMS(p).nn. Inputs and targets are
%   standardized with the training means and std; loss = mean squared standardized
%   error; Xavier-normal weights and minibatch order from RAND_STREAM(nn.init_seed);
%   the weights of the lowest validation loss are kept (patience nn.patience).
%   hist: train / val loss per epoch, best epoch, number of parameters.
rs = rand_stream(nn.init_seed);
[ni, N] = size(X);
no = size(Y, 1);
sz = [ni, nn.hidden, no];
nl = numel(sz) - 1;
net.mu = mean(X, 2);
net.sd = std(X, 0, 2);
net.sd(net.sd == 0) = 1;
net.ymu = mean(Y, 2);
net.ysd = std(Y, 0, 2);
net.W = cell(1, nl);
net.b = cell(1, nl);
for l = 1:nl
    net.W{l} = sqrt(2/(sz(l) + sz(l + 1)))*stream_randn(rs, sz(l + 1), sz(l));
    net.b{l} = zeros(sz(l + 1), 1);
end
hist.n_params = sum(cellfun(@numel, net.W)) + sum(cellfun(@numel, net.b));
Ys = (Y - net.ymu)./net.ysd;
Yvs = (Yv - net.ymu)./net.ysd;
mW = cellfun(@(w) 0*w, net.W, 'UniformOutput', false);
vW = mW;
mb = cellfun(@(w) 0*w, net.b, 'UniformOutput', false);
vb = mb;
b1 = nn.beta(1);
b2 = nn.beta(2);
it = 0;
best = Inf;
best_net = net;
wait = 0;
hist.train = [];
hist.val = [];
for ep = 1:nn.epochs
    [~, order] = sort(stream_rand(rs, 1, N));
    for j0 = 1:nn.batch:N
        idx = order(j0:min(j0 + nn.batch - 1, N));
        [~, A] = wpn_nn_forward(net, X(:, idx));
        nb = numel(idx);
        d = 2*(A{nl + 1} - Ys(:, idx))/(nb*no);
        it = it + 1;
        for l = nl:-1:1
            gW = d*A{l}.';
            gb = sum(d, 2);
            if l > 1
                d = (net.W{l}.'*d).*(1 - A{l}.^2);
            end
            mW{l} = b1*mW{l} + (1 - b1)*gW;
            vW{l} = b2*vW{l} + (1 - b2)*gW.^2;
            mb{l} = b1*mb{l} + (1 - b1)*gb;
            vb{l} = b2*vb{l} + (1 - b2)*gb.^2;
            c1 = 1 - b1^it;
            c2 = 1 - b2^it;
            net.W{l} = net.W{l} - nn.lr*(mW{l}/c1)./(sqrt(vW{l}/c2) + nn.adam_eps);
            net.b{l} = net.b{l} - nn.lr*(mb{l}/c1)./(sqrt(vb{l}/c2) + nn.adam_eps);
        end
    end
    hist.train(ep) = loss(net, X, Ys, nl);
    hist.val(ep) = loss(net, Xv, Yvs, nl);
    if hist.val(ep) < best
        best = hist.val(ep);
        best_net = net;
        hist.best_epoch = ep;
        wait = 0;
    else
        wait = wait + 1;
        if wait >= nn.patience
            break;
        end
    end
end
net = best_net;
end

function L = loss(net, X, Ys, nl)
% Mean squared standardized error over all outputs.
[~, A] = wpn_nn_forward(net, X);
L = mean(mean((A{nl + 1} - Ys).^2));
end
