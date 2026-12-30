function T = rf_replay(d, flyers, ncut, set)
%RF_REPLAY One recorded flight through the filters, GNSS hidden from each cut on (RF_criteria.md, stages A and B).
%   T = RF_REPLAY(d, flyers, ncut, set): set = start setting (default the one in force, RF_PARAMS); d = the streams of RF_CONVERT.PY (struct), flyers (default RF_PARAMS), ncut = which cuts (default all).
%   T: struct array, one per cut and filter: the columns of rf_eval.py that a filter gives, and veh (the vehicle layer, for the log).
if nargin < 4
    set = [];
end
b = rf_build(d, set);
r = b.r;
if nargin < 2 || isempty(flyers)
    flyers = r.flyers;
    if isempty(r.law_dev)                                       % stage A only, before the dev law is fitted
        flyers = setdiff(flyers, {'e0cm5_dev'}, 'stable');
    end
end
if nargin < 3 || isempty(ncut)
    ncut = 1:numel(d.cut);
end
kc = zeros(size(d.cut));
for c = ncut
    kc(c) = d.kg(find(d.t_last <= d.cut(c), 1, 'last'));            % the last GNSS epoch a filter may use
end
% alignment pass: attitude and accelerometer bias of a strapdown filter with GNSS, no drag used; each cut reads only its own past
F = rf_make('e0cm5_pool', b, d, []);
F.em.R_acc0(:) = r.no_weight;
[~, al] = rf_fly(F, d, d.cut(max(ncut)), max(kc(ncut)) + 40, true);
T = struct([]);
for c = ncut
    m = al.k <= kc(c) + 40;
    a = struct('k', al.k(m), 'R', al.R(:, m), 'ba', al.ba(:, m), 'dn', al.dn(:, m));
    veh = rf_vehicle(a, d, b, d.cut(c));
    ke = min(kc(c) + round(r.t_err(end)/d.dt), double(d.n));
    for f = flyers
        t0 = tic;
        [F, o] = rf_fly(rf_make(f{1}, b, d, veh), d, d.cut(c), ke, false);
        x = rf_score(o, kc(c), d.dt, r, f{1});
        x.cut = c;
        x.set = r.set;
        x.flyer = f{1};
        x.veh = veh;
        x.law = [NaN NaN NaN];
        if ~isempty(F.post) && ~isempty(F.post.e2_law)
            x.law = [F.post.e2_law.sig, F.post.e2_law.T, F.post.e2_law.q];
        end
        x.o = o;
        x.wall = toc(t0);
        T = [T, x]; %#ok<AGROW>
    end
end
end
