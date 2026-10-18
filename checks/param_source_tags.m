function [untagged, n_values] = param_source_tags(file)
%PARAM_SOURCE_TAGS Values in a parameter file that cite no source.
%   [untagged, n_values] = PARAM_SOURCE_TAGS(file) reads the main function of
%   the m-file (default config/params_default.m) and returns, as 'line N: code'
%   strings, every assignment whose comment holds none of the tags
%   'SOURCE:', 'ASSUMPTION', 'NO_SOURCE'. n_values is the number of
%   assignments checked. A statement spans its continuation lines (...); a tag
%   in any of their comments counts. An assignment whose right-hand side is a
%   plain variable name (struct assembly, e.g. p.analysis = a) needs no tag.
%   Local functions after the main one are not checked.
if nargin < 1 || isempty(file)
    file = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'config', 'params_default.m');
end
lines = regexp(fileread(file), '\r?\n', 'split');
tags = {'SOURCE:', 'ASSUMPTION', 'NO_SOURCE'};
untagged = {};
n_values = 0;
n_functions = 0;
code = '';
comment = '';
first = 0;
for i = 1:numel(lines)
    if ~isempty(regexp(lines{i}, '^\s*function\s', 'once'))
        n_functions = n_functions + 1;
        if n_functions > 1
            break;
        end
        continue;
    end
    [c, m, cont] = split_line(lines{i});
    if isempty(code)
        first = i;
    end
    code = [code ' ' c]; %#ok<AGROW>
    comment = [comment ' ' m]; %#ok<AGROW>
    if cont
        continue;
    end
    tok = regexp(code, '^\s*[A-Za-z_][\w.]*(\([^)]*\))?[\w.]*\s*=(?!=)(.*)$', 'tokens', 'once');
    if ~isempty(tok)
        rhs = strtrim(regexprep(tok{end}, ';\s*$', ''));
        if isempty(regexp(rhs, '^[A-Za-z_]\w*$', 'once'))
            n_values = n_values + 1;
            if ~any(cellfun(@(t) ~isempty(strfind(comment, t)), tags))
                untagged{end+1} = sprintf('line %d: %s', first, strtrim(code)); %#ok<AGROW>
            end
        end
    end
    code = '';
    comment = '';
end
end

function [code, comment, cont] = split_line(s)
% Code and comment parts of one line; cont = the line ends with '...'.
% A quote opens a string unless it follows a name, a closing bracket, a dot
% or another quote (transpose).
in_str = false;
k = 1;
code = s;
comment = '';
cont = false;
while k <= numel(s)
    ch = s(k);
    if in_str
        if ch == ''''
            if k < numel(s) && s(k+1) == ''''
                k = k + 1;
            else
                in_str = false;
            end
        end
    elseif ch == ''''
        prev = strtrim(s(1:k-1));
        if isempty(prev) || isempty(regexp(prev(end), '[\w)\]}.'']', 'once'))
            in_str = true;
        end
    elseif ch == '%'
        code = s(1:k-1);
        comment = s(k:end);
        return;
    elseif k + 2 <= numel(s) && strcmp(s(k:k+2), '...')
        code = s(1:k-1);
        comment = s(k+3:end);
        cont = true;
        return;
    end
    k = k + 1;
end
end
