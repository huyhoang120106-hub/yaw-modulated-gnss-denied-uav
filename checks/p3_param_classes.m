function [bad, n_values] = p3_param_classes(file)
%P3_PARAM_CLASSES Values of a Phase 3D parameter file without an allowed class tag.
%   [bad, n_values] = P3_PARAM_CLASSES(file) (default config/p3_params.m): CLAUDE.md,
%   no unsourced single value. Every assignment of the main function whose right-hand
%   side is not a plain variable name must carry exactly one of the tags 'SOURCE:',
%   'STATE:', 'RANGE:', 'NUMERIC:', 'CHECK' in its comment, and none may say
%   'ASSUMPTION' or 'NO_SOURCE'. bad lists 'line N: code' strings; n_values counts
%   the assignments checked. Uses the line splitter of PARAM_SOURCE_TAGS by reading
%   comments after the first '%' outside strings (simple form: no '%' in strings).
if nargin < 1 || isempty(file)
    file = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'config', 'p3_params.m');
end
lines = regexp(fileread(file), '\r?\n', 'split');
tags = {'SOURCE:', 'STATE:', 'RANGE:', 'NUMERIC:', 'CHECK'};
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
    nt = sum(cellfun(@(t) ~isempty(strfind(cm, t)), tags));
    if nt ~= 1 || ~isempty(strfind(cm, 'ASSUMPTION')) || ~isempty(strfind(cm, 'NO_SOURCE'))
        bad{end + 1} = sprintf('line %d: %s', i, strtrim(code)); %#ok<AGROW>
    end
end
end
