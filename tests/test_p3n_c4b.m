% TEST_P3N_C4B S5_criteria.md check C4b: the estimator never receives the full n3 (static plus the built structs).
%   1  the only n3 reads that reach a flyer: in P3N_SETUP the fields of fc come from a fixed list, and the only assignments from n3 are
%      fc.n3e = n3.e3x and fc.n3p = n3.e3p; the call of P3N_FLYER_MAKE holds no n3
%   2  no file under estimator/ names n3 fields (code outside comments), truth_drag or p3n_params
%   3  the fieldnames of fc as built by P3N_FLYERS (and the ones P3N_SETUP adds) are the fixed whitelist
%   4  n3.e3x and n3.e3p hold no field (at any depth) named truth*, vib*, seg*, mis, D
% Each detector is run on a planted violation as well and must find it. No random draw, no flight. Every %% section runs alone (bug L14).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
wl = {'kind', 'path', 'em', 'post', 'akf_mem', 'n3p_over', 'name', 'n3e', 'n3p', 'u_drag', 'u_gust', 'wbar_nom', 'sigma_nom', 't_straight'};
rd = @(f) regexp(fileread(f), '\r?\n', 'split');
cstrip = @(l) l(1:min([numel(l), strfind([l '%'], '%') - 1]));

%% 1 what P3N_SETUP hands to a flyer
real_txt = fileread(fullfile(root, 'experiments', 'p3d', 'p3n_setup.m'));
planted = sprintf('fc.n3e = n3.e3x;\nfc.n3p = n3.e3p;\nfc.truth = n3.truth_drag;\nfc.mis = n3.mis;\nS.F = p3n_flyer_make(fname, p, p3, cfg.c, fc, sens0, n3);\n');
nbad = [0 0];
for ps = 1:2
    if ps == 1
        lines = regexp(real_txt, '\r?\n', 'split');
    else
        lines = regexp(planted, '\r?\n', 'split');
    end
    for j = 1:numel(lines)
        code = cstrip(lines{j});
        tk = regexp(code, '^\s*fc\.(\w+)\s*=(.*)$', 'tokens', 'once');
        if ~isempty(tk)
            if ~ismember(tk{1}, wl)
                nbad(ps) = nbad(ps) + 1;                           % a field outside the whitelist
            elseif ~isempty(regexp(tk{2}, '\<n3\>', 'once')) && ~any(strcmp(strtrim(code), {'fc.n3e = n3.e3x;', 'fc.n3p = n3.e3p;'}))
                nbad(ps) = nbad(ps) + 1;                           % an n3 read other than the two allowed
            end
        end
        if ~isempty(regexp(code, 'p3n_flyer_make\s*\(', 'once')) && ~isempty(regexp(code, '\<n3\>', 'once'))
            nbad(ps) = nbad(ps) + 1;                               % n3 handed to the flyer constructor
        end
    end
end
assert(nbad(1) == 0, 'P3N_SETUP hands more than the whitelist to a flyer');
assert(nbad(2) == 3, 'the detector must find the 3 planted violations (truth field, mis field via n3, n3 in the make call), found %d', nbad(2));
assert(~isempty(regexp(real_txt, 'fc\.n3e = n3\.e3x;', 'once')) && ~isempty(regexp(real_txt, 'fc\.n3p = n3\.e3p;', 'once')), 'the two allowed reads exist');

%% 2 no n3 field, truth_drag or p3n_params in an estimator file (code outside comments)
fe = dir(fullfile(root, 'estimator', '*.m'));
assert(numel(fe) >= 40);
files = cellfun(@(f) fullfile(root, 'estimator', f), {fe.name}, 'UniformOutput', false);
tdir = tempname();
mkdir(tdir);
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(n3)\ny = n3.truth_drag.range + p3n_params(1, 2); %% n3.mis in a comment is ignored\nend\n');
fclose(fid);
nh = [0 0];
for ps = 1:2
    if ps == 1
        fl = files;
    else
        fl = {pf};
    end
    for i = 1:numel(fl)
        lines = rd(fl{i});
        for j = 1:numel(lines)
            code = cstrip(lines{j});
            nh(ps) = nh(ps) + numel(regexp(code, '\<n3\.')) + ~isempty(strfind(code, 'truth_drag')) + ~isempty(strfind(code, 'p3n_params'));
        end
    end
end
delete(pf);
rmdir(tdir);
fprintf('test_p3n_c4b 2: %d estimator files, %d hits; the detector finds %d on the planted file\n', numel(files), nh(1), nh(2));
assert(nh(1) == 0);
assert(nh(2) == 3, 'the planted file has 3 hits (n3., truth_drag, p3n_params)');

%% 3 the fieldnames of fc as built by P3N_FLYERS are inside the whitelist
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
names = {'e3x0', 'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e0p_def'};
for i = 1:numel(names)
    fc = p3n_flyers(names{i}, pw, p3);
    fn = fieldnames(fc);
    assert(all(ismember(fn, wl)), '%s: fc has a field outside the whitelist: %s', names{i}, strjoin(fn(~ismember(fn, wl)).', ' '));
    assert(all(ismember({'kind', 'path', 'name'}, fn)));
end
fc.truth_drag = 1;                           % planted: the whitelist test sees a foreign field
assert(~all(ismember(fieldnames(fc), wl)));

%% 4 n3.e3x and n3.e3p hold no truth-side field
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
pat = '^(truth.*|vib.*|seg.*|mis|D)$';
for nm = {'e3x', 'e3p'}
    st = {n3.(nm{1})};
    nfound = 0;
    while ~isempty(st)
        s = st{end};
        st(end) = [];
        fn = fieldnames(s);
        for j = 1:numel(fn)
            if ~isempty(regexp(fn{j}, pat, 'once'))
                nfound = nfound + 1;
            end
            if isstruct(s.(fn{j}))
                st{end + 1} = s.(fn{j}); %#ok<AGROW>
            end
        end
    end
    assert(nfound == 0, 'n3.%s holds a truth-side field name', nm{1});
end
planted_n3 = struct('a', 1, 'inner', struct('truth_drag', 2, 'vib_x', 3));
found = 0;
st = {planted_n3};
while ~isempty(st)
    s = st{end};
    st(end) = [];
    fn = fieldnames(s);
    for j = 1:numel(fn)
        found = found + ~isempty(regexp(fn{j}, pat, 'once'));
        if isstruct(s.(fn{j}))
            st{end + 1} = s.(fn{j}); %#ok<AGROW>
        end
    end
end
assert(found == 2, 'the detector must find the two planted names');
disp('test_p3n_c4b: pass');
