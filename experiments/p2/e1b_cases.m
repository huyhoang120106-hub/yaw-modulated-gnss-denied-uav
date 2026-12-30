function C = e1b_cases()
%E1B_CASES Stage E1b (analysis/staged/err/E1b_criteria.md) cases: the R0 corner (base) and single
%   changes from it. Each entry: name, c (E1_RUN condition without the seed).
b = struct('speed', 5, 'sigma', 0, 'model', 'dryden', 'form', 'steady', 'dT', 2, 'drag_u', NaN, ...
    'share', 0, 'cal', true, 'L_scale', 1, 'ramp', [], 'ramp_dw', [], 'dgust', [], 'u', []);
mk = @(name, c) struct('name', name, 'c', c);
C = mk('base', b);
c = b; c.sigma = 0.05; C(end + 1) = mk('sig05', c);
c = b; c.sigma = 0.10; C(end + 1) = mk('sig10', c);
c = b; c.sigma = 0.20; C(end + 1) = mk('sig20', c);
c = b; c.sigma = 0.10; c.model = 'vonkarman'; C(end + 1) = mk('vk10', c);
c = b; c.cal = false; C(end + 1) = mk('caloff', c);
c = b; c.share = 0.5; C(end + 1) = mk('sh05', c);
c = b; c.share = 0.8; C(end + 1) = mk('sh08', c);
c = b; c.drag_u = 2; C(end + 1) = mk('up30', c);      % filter D2 = truth x (1 + 0.15 u) = 1.3
c = b; c.drag_u = -2; C(end + 1) = mk('um30', c);     % 0.7
c = b; c.form = 'ramp'; c.ramp = [30 60]; c.ramp_dw = [1, pi/2]; C(end + 1) = mk('ramp', c);   % crosswind
c = b; c.form = 'gust'; c.dgust = [2 75 30 pi/2]; C(end + 1) = mk('gust', c);
end
