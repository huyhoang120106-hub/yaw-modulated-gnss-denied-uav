function varargout = p3n_log(L, S, C, what)
% E2v5 SMOKE RECORDING SHADOW (analysis/staged/env/E2v5_design.md Section 9): at every 1 Hz log sample records the true state and the flyer's full state
% (for the velocity error AFTER the flight), then calls the verbatim copy of the repo's p3n_log (p3n_log_orig, made at run time by E5X_SMOKE in a temp
% folder). Changes nothing the flyer sees (the record is written, never read, by the flight). Modes: p3n_log('reset'), rec = p3n_log('get').
% NUMERIC: truth enters only the record, read after the flight (CLAUDE.md rule 5).
persistent rec meta
if ischar(L)
    if strcmp(L, 'reset')
        rec = {}; meta = [];
    end
    varargout{1} = struct('meta', meta, 's', {rec});
    return;
end
if isempty(rec)
    rec = {};
end
L = p3n_log_orig(L, S, C, what);
switch what
    case 'loss'
        meta = struct('t_loss', C.D.t_loss, 'dt', C.dt, 'k_loss', C.k_loss, 'ix', S.F.em.ix, 'kind', S.F.kind);
    case 'sample'
        s = struct('k', S.k, 'xt', S.x(1:13), 'Fx', S.F.x, 'P6', S.F.P(1:6, 1:6));
        rec{end + 1} = s;
end
varargout{1} = L;
end
