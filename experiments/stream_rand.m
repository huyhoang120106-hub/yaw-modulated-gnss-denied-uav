function u = stream_rand(rs, m, n)
%STREAM_RAND Uniform samples in (0, 1) from a RAND_STREAM.
if isstruct(rs)
    u = rand(m, n);
else
    u = rand(rs, m, n);
end
end
