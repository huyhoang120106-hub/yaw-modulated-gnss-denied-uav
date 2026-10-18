function z = stream_randn(rs, m, n)
%STREAM_RANDN Standard normal samples from a RAND_STREAM.
if isstruct(rs)
    z = randn(m, n);
else
    z = randn(rs, m, n);
end
end
