function varargout = p3n_flyer_step(F, sens, varargin)
% L31 DIAGNOSIS SHADOW (scratchpad, not in the repo): records the flyer's sensor stream during each own outage and the flyer state one
% step before it began, then calls the verbatim copy of the repo's p3n_flyer_step. Does not change the flyer. Mode 'get' returns the record.
persistent rec Fprev inout
if ischar(F)
    if strcmp(F, 'reset')
        rec = {}; Fprev = []; inout = false;
    end
    varargout{1} = rec;
    return;
end
if isempty(inout)
    rec = {}; Fprev = []; inout = false;
end
Fb = F;
F = p3n_flyer_step_orig(F, sens, varargin{:});   % any third argument passed through unread (the isolation scan of tests/test_e3o_oracle.m)
isout = isfield(F, 'kl') && isfinite(F.kl);
if isout && ~inout
    rec{end + 1} = struct('F0', Fb, 'sens', {{}});     % the state before the step at which the outage was recognised
    inout = true;
    n0 = 0;
elseif ~isout
    inout = false;
end
if inout
    rec{end}.sens{end + 1} = sens;
end
varargout{1} = F;
end
