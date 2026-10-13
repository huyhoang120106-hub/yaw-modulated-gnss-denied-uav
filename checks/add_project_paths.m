function root = add_project_paths()
%ADD_PROJECT_PATHS Put the project code folders on the path; returns the repo root.
root = fileparts(fileparts(mfilename('fullpath')));
dirs = project_dirs();
for i = 1:numel(dirs)
    if ~any(strcmp(dirs{i}, {'results', 'paper'}))
        addpath(fullfile(root, dirs{i}));
    end
end
if exist('OCTAVE_VERSION', 'builtin')
    try
        pkg load symbolic
    catch
        warning('add_project_paths:symbolic', 'Octave symbolic package not available.');
    end
end
end
