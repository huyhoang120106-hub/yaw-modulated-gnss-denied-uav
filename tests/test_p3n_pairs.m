% TEST_P3N_PAIRS Stage S5, run path on GitHub (S5_criteria.md Section 5 item 5): P3N_PAIRS splits the (seed, flyer) pairs of a
% p3n run over the jobs. No flight. Every %% section runs alone (the shared setup is in this preamble, bug L14).
root = add_project_paths();
for d = {'p2', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
fl5f = {'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e0p_def'};
sd5f = [92651 92701 92751];
sd5g = rn_pre_seeds();

%% 1 5f sizes: 24 pairs over 24 jobs, one flight per job, all different
seen = {};
for part = 1:24
    pr = p3n_pairs(sd5f, fl5f, part, 24, 'pair');
    assert(numel(pr.seed) == 1 && numel(pr.flyer) == 1, 'part %d: want one flight', part);
    seen{end + 1} = sprintf('%d_%s', pr.seed(1), pr.flyer{1}); %#ok<AGROW>
end
assert(numel(unique(seen)) == 24, 'the 24 flights must be distinct');
assert(all(ismember(sd5f, cellfun(@(s) str2double(strtok(s, '_')), seen))));

%% 2 5g sizes: 120 pairs over 40 jobs, 3 flights per job, each pair exactly once
cnt = zeros(numel(sd5g), numel(fl5f));
for part = 1:40
    pr = p3n_pairs(sd5g, fl5f, part, 40, 'pair');
    assert(numel(pr.seed) == 3, 'part %d: want 3 flights', part);
    for i = 1:numel(pr.seed)
        a = find(sd5g == pr.seed(i));
        b = find(strcmp(fl5f, pr.flyer{i}));
        cnt(a, b) = cnt(a, b) + 1;
    end
end
assert(all(cnt(:) == 1), 'every (seed, flyer) pair exactly once');

%% 3 uneven split: 7 pairs over 3 jobs, nothing lost or doubled, a job past the end gets none
tot = 0;
for part = 1:3
    pr = p3n_pairs([1 2 3 4 5 6 7], {'a'}, part, 3, 'pair');
    tot = tot + numel(pr.seed);
end
assert(tot == 7);
pr = p3n_pairs([1 2], {'a'}, 5, 6, 'pair');
assert(isempty(pr.seed) && isempty(pr.flyer));

%% 4 the default split is the seed split of the old driver (a job gets every flyer of its seeds)
pr = p3n_pairs([1 2 3 4], {'a', 'b'}, 2, 2, 'seed');
assert(isequal(pr.seed, [2 2 4 4]) && isequal(pr.flyer, {'a', 'b', 'a', 'b'}));
pr = p3n_pairs([1 2 3 4], {'a', 'b'}, 1, 2);
assert(isequal(pr.seed, [1 1 3 3]));

%% 5 an unknown split is an error
ok = false;
try
    p3n_pairs([1 2], {'a'}, 1, 1, 'nonsense');
catch err
    ok = strcmp(err.identifier, 'p3n_pairs:split');
end
assert(ok);

%% 6 the command of sim.yml mode p3n, up to the first flight: struct('flyers', {{...}}) is ONE struct, a job with no pair flies nothing,
% an unknown seed stops before any flight
od = fullfile(tempname(), 'env');
cfgr = struct('flyers', {fl5f}, 'outdir', od, 'split', 'pair');
assert(isequal(size(cfgr), [1 1]) && numel(cfgr.flyers) == 8, 'the workflow''s struct(''flyers'', {{...}}) must be one struct');
p3n_run(2, 2, 'zz', 92651, struct('flyers', {{'e2cm'}}, 'outdir', od, 'split', 'pair'));    % job 2 of 2, one pair: nothing to fly
assert(isempty(dir(fullfile(od, '*.mat'))));
ok = false;
try
    p3n_run(1, 1, 'zz', 90001, struct('flyers', {{'e2cm'}}, 'outdir', od, 'split', 'pair'));    % no such segment: stops before flying
catch err
    ok = strcmp(err.identifier, 'p3n_run:seed');
end
assert(ok && isempty(dir(fullfile(od, '*.mat'))));
disp('test_p3n_pairs: pass');
