function [bad, n_values] = platform_param_classes(file)
%PLATFORM_PARAM_CLASSES Values of the consolidated platform file without a valid class tag.
%   [bad, n_values] = PLATFORM_PARAM_CLASSES(file) (default config/sk8_px4_params.m), user
%   decision 2026-10-29 (analysis/platform_consolidation.md). Every assignment of the main
%   function whose right-hand side is not a plain variable name carries exactly one of
%   'PLATFORM:', 'SENSOR:', 'DESIGN:', 'NUMERIC:' in its comment, and:
%     PLATFORM cites [CB] (SK8 only);
%     SENSOR cites [ICM], [IST], [UBX] or [MS] (Pixhawk 4 suite datasheets only; MS5611
%       confirmed by the user 2026-10-30);
%     DESIGN gives a rationale of at least four words;
%   none says 'ASSUMPTION' or 'NO_SOURCE'. bad lists 'line N: code' strings; n_values counts
%   the assignments checked. Same line parsing as P3_PARAM_CLASSES.
if nargin < 1 || isempty(file)
    file = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'config', 'sk8_px4_params.m');
end
lines = regexp(fileread(file), '\r?\n', 'split');
tags = {'PLATFORM:', 'SENSOR:', 'DESIGN:', 'NUMERIC:'};
bad = {};
n_values = 0;
nf = 0;
for i = 1:numel(lines)
    L = lines{i};
    if ~isempty(regexp(L, '^\s*function\s', 'once'))
        nf = nf + 1;
        if nf > 1
            break;
        end
        continue;
    end
    k = strfind(L, '%');
    if isempty(k)
        code = L;
        cm = '';
    else
        code = L(1:k(1) - 1);
        cm = L(k(1):end);
    end
    tok = regexp(code, '^\s*[A-Za-z_][\w.]*(\([^)]*\))?\s*=(?!=)(.*)$', 'tokens', 'once');
    if isempty(tok)
        continue;
    end
    rhs = strtrim(regexprep(tok{end}, ';\s*$', ''));
    if ~isempty(regexp(rhs, '^[A-Za-z_]\w*$', 'once'))
        continue;
    end
    n_values = n_values + 1;
    has = cellfun(@(t) ~isempty(strfind(cm, t)), tags);
    ok = sum(has) == 1 && isempty(strfind(cm, 'ASSUMPTION')) && isempty(strfind(cm, 'NO_SOURCE'));
    if ok && has(1)
        ok = ~isempty(strfind(cm, '[CB]'));
    elseif ok && has(2)
        ok = ~isempty(strfind(cm, '[ICM]')) || ~isempty(strfind(cm, '[IST]')) || ~isempty(strfind(cm, '[UBX]')) || ~isempty(strfind(cm, '[MS]'));
    elseif ok && has(3)
        why = strtrim(cm(strfind(cm, 'DESIGN:') + numel('DESIGN:'):end));
        ok = numel(regexp(why, '\S+', 'match')) >= 4;
    end
    if ~ok
        bad{end + 1} = sprintf('line %d: %s', i, strtrim(code)); %#ok<AGROW>
    end
end
end
