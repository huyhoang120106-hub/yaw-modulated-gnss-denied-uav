function rs = rand_stream(seed)
%RAND_STREAM Random number stream of one run (CLAUDE.md rule 4).
%   rs = RAND_STREAM(seed) is RandStream('mt19937ar', 'Seed', seed) in MATLAB.
%   GNU Octave has no RandStream: rs is then a struct holding the seed and the
%   global Mersenne-Twister generators of rand and randn are seeded, so every
%   draw of the run (STREAM_RAND, STREAM_RANDN) must follow directly, before
%   any other use of rand or randn. The two platforms give different numbers.
if exist('OCTAVE_VERSION', 'builtin')
    rand('twister', seed); %#ok<RAND>
    randn('twister', seed); %#ok<RAND>
    rs = struct('seed', seed);
else
    rs = RandStream('mt19937ar', 'Seed', seed);
end
end
