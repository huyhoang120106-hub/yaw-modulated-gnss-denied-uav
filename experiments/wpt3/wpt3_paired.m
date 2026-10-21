function o = wpt3_paired(ea, eb, c3)
%WPT3_PAIRED Medians of two paired error samples and 1 - med(a)/med(b), with bootstrap CIs.
%   o = WPT3_PAIRED(ea, eb, c3), ea, eb (N x numel(tau)) errors of the same seeds;
%   c3 = WPC3_PARAMS (boot_n, boot_seed). Percentile intervals over c3.boot_n resamples
%   of the seeds (RAND_STREAM(c3.boot_seed)), as WPT2_SUMMARY:
%     o.med_a, o.med_b, o.med_a_ci, o.med_b_ci, o.red = 1 - med_a./med_b, o.red_ci.
n = size(ea, 1);
rs = rand_stream(c3.boot_seed);
B = ceil(n*stream_rand(rs, n, c3.boot_n));
lo = max(1, round(0.025*c3.boot_n));
hi = round(0.975*c3.boot_n);
nt = size(ea, 2);
o.med_a = median(ea, 1);
o.med_b = median(eb, 1);
o.red = 1 - o.med_a./o.med_b;
[o.med_a_ci, o.med_b_ci, o.red_ci] = deal(zeros(2, nt));
for k = 1:nt
    a = ea(:, k);
    b = eb(:, k);
    ma = median(a(B), 1);
    mb = median(b(B), 1);
    v = sort(ma);
    o.med_a_ci(:, k) = [v(lo); v(hi)];
    v = sort(mb);
    o.med_b_ci(:, k) = [v(lo); v(hi)];
    v = sort(1 - ma./mb);
    o.red_ci(:, k) = [v(lo); v(hi)];
end
end
