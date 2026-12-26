function varargout = p3n_flyer_step(F, sens, varargin)
%P3N_FLYER_STEP RECORDING SHADOW of the diagnosis run rec5 (analysis/staged/env/REC5_criteria.md): keeps the flyer's state every 10 s (the last 14 before the current outage),
%   then calls the verbatim copy of the repo's P3N_FLYER_STEP (p3n_flyer_step_orig, written by DIAG_REC5 into a temporary folder). It does not change the flyer.
%   P3N_FLYER_STEP('reset') clears the record, snaps = P3N_FLYER_STEP('get') returns {k, F}: F is the state BEFORE the step with sample k. On the path only inside DIAG_REC5.
persistent snaps was_out
if ischar(F)
    if strcmp(F, 'reset')
        snaps = {};
        was_out = false;
    end
    varargout{1} = snaps;
    return;
end
isout = isfield(F, 'kl') && isfinite(F.kl);     % the flyer's own outage flag
if was_out && ~isout
    snaps = {};                                 % GNSS is back: only the time since the last outage counts
end
if ~isout && mod(sens.k, 2000) == 0             % NUMERIC: 10 s of 200 Hz steps
    snaps{end + 1} = {sens.k, F};
    snaps = snaps(max(1, end - 13):end);        % NUMERIC: 14 states: the oldest is 130-140 s before the outage, after the calibration window (it ends 145 s before the entry)
end
was_out = isout;
varargout{1} = p3n_flyer_step_orig(F, sens, varargin{:});
end
