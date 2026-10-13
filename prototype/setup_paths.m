function root = setup_paths()
%SETUP_PATHS Add the project source folders to the MATLAB/Octave path.
root = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'tests'));
end
