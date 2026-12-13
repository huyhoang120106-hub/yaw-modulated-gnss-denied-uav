function pr = p3n_pairs(seeds, flyers, part, nparts, split)
%P3N_PAIRS The (seed, flyer) flights of one job of a p3n run (S5_criteria.md Section 5 item 5; used by P3N_RUN).
%   pr = P3N_PAIRS(seeds, flyers, part, nparts, split): pr.seed (1 x n), pr.flyer (1 x n cell), the flights of job PART of
%   NPARTS. split 'pair' (default 'seed' = the seed split of the first driver): the list of every pair, seed-major (a seed's
%   flyers in the order of FLYERS), pairs(part:nparts:end), so 24 pairs over 24 jobs is one flight per job and 120 over 40 is
%   three. split 'seed': seeds(part:nparts:end), each with every flyer. Every pair is flown by exactly one job.
if nargin < 5 || isempty(split)
    split = 'seed';
end
seeds = seeds(:).';
nf = numel(flyers);
switch split
    case 'pair'
        s = repmat(seeds, nf, 1);
        s = s(:).';
        k = repmat(1:nf, 1, numel(seeds));
        j = part:nparts:numel(s);
        pr.seed = s(j);
        pr.flyer = flyers(k(j));
    case 'seed'
        s = seeds(part:nparts:end);
        s = repmat(s, nf, 1);
        pr.seed = s(:).';
        k = repmat(1:nf, 1, numel(pr.seed)/max(nf, 1));
        pr.flyer = flyers(k);
    otherwise
        error('p3n_pairs:split', 'unknown split "%s" (pair | seed)', split);
end
pr.flyer = reshape(pr.flyer, 1, []);
end
