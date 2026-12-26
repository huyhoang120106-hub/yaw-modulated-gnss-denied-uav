function varargout = p3n_log(L, S, C, what)
% L31b DIAGNOSIS SHADOW (analysis/staged/env/L31b_diag.md): records, at every 1 Hz log sample, the truth state and the flyer's full estimate state
% (for the error budget AFTER the flight), then calls the verbatim copy of the repo's p3n_log (p3n_log_orig, made by make_orig.sh). Changes nothing the
% flyer sees (the record is written, never read, by the flight). Modes: p3n_log('reset'), rec = p3n_log('get').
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
        meta = struct('ie', C.D.ie, 'pl', C.pl, 't_loss', C.D.t_loss, 'dT', C.p.imu.temp.dT, 'out_dur', C.p.outage.duration, ...
            'g', C.p.g, 'dt', C.dt, 'wm', C.wm, 'k_loss', C.k_loss, 'ix', S.F.em.ix, 'em_dm', S.F.em.dm, 'em_m', S.F.em.m, 'kind', S.F.kind);
    case 'sample'
      try
        s = struct('k', S.k, 'x', S.x(1:13), 'f', S.f, 'wtot', S.wtot, 'Fx', S.F.x, 'Fdiag', diag(S.F.P), 'kl', S.F.kl);
        s.P3 = S.F.P(1:6, 1:6);
        s.n_id = NaN; s.n_app = NaN; s.law = NaN(1, 4); s.emsig = NaN(1, 5); s.em_q = NaN;
        if isfield(S.F, 'post') && ~isempty(S.F.post)
            s.n_id = S.F.post.n_id; s.n_app = S.F.post.n_app;
            lw = S.F.post.e2_law;
            if isstruct(lw)
                s.law = [lw.sig, lw.T, lw.q, lw.sn];
            end
        end
        em = S.F.em;
        if isfield(em, 'sig_h'), s.emsig = [em.sig_h em.tau_h em.sig_v em.tau_v 0]; end
        if isfield(em, 'q_wbar'), s.em_q = em.q_wbar; end
        rec{end + 1} = s;
      catch err
        meta.err = err.message;       % a recording fault must never stop a flight
      end
end
varargout{1} = L;
end
