function T = dx_rq(files, Wh)
%DX_RQ Stage DX (analysis/staged/env/DX_criteria.md): where the flyer's position error after the loss comes from,
%   from the logs of the RQ flights (no new flight; truth used for evaluation only).
%   files: cell of result files (r.mis.mr.S.env, the flyer = bank member 1, rows 3:4 of env.ev);
%   Wh [m]: the error level that ends the window (the straight L* at W = 2 Wh).
%   Per flight: T_W, the time the flyer's error first reaches Wh (Inf if never); on [0, T_W] a least-squares fit per
%   axis e(t) = e0 + s t + a t^2 / 2; at T_W the shares of the error from the linear part (s T_W) and the quadratic
%   part (a T_W^2 / 2), each as its norm over the norm of the error at T_W; ewl, the flyer's wind error at the loss
%   (env.ewl), and s; NEES of the 2-D position error at 60 s (env.Pp rows 4:6).
T = struct('file', {}, 'TW', {}, 'e0', {}, 's', {}, 'a', {}, 'sh_lin', {}, 'sh_quad', {}, 'ewl', {}, 'nees60', {});
for i = 1:numel(files)
    Z = load(files{i});
    E = Z.r.mis.mr.S.env;
    t = E.t(:);
    ev = E.ev(3:4, :).';
    en = sqrt(sum(ev.^2, 2));
    k = find(en >= Wh, 1);
    if isempty(k)
        k = numel(t);
        TW = Inf;
    else
        TW = t(k);
    end
    j = 1:k;
    X = [ones(numel(j), 1), t(j), t(j).^2/2];
    c = X\ev(j, :);                     % 3x2: e0, s, a per axis
    tk = t(k);
    ek = norm(ev(k, :));
    lin = norm(c(2, :)*tk);
    quad = norm(c(3, :)*tk^2/2);
    j60 = find(t >= 60, 1);
    n60 = NaN;
    if ~isempty(j60)
        Pp = [E.Pp(4, j60), E.Pp(5, j60); E.Pp(5, j60), E.Pp(6, j60)];
        n60 = ev(j60, :)*(Pp\ev(j60, :).');
    end
    T(end + 1) = struct('file', files{i}, 'TW', TW, 'e0', c(1, :), 's', c(2, :), 'a', c(3, :), ...
        'sh_lin', lin/ek, 'sh_quad', quad/ek, 'ewl', E.ewl(:).', 'nees60', n60); %#ok<AGROW>
end
end
