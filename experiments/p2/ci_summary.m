function ci_summary(d, out)
%CI_SUMMARY Table of a GitHub Actions run's flight files (CI_RUN): seed, flyer, wall time, whether the final pass
%   entered the denied zone (flown mission r.mis.mr, leg 'nm'). Writes a Markdown table to OUT. Octave and MATLAB.
f = dir(fullfile(d, '*.mat'));
fid = fopen(out, 'w');
fprintf(fid, '| file | seed | wall s | entered |\n|---|---|---|---|\n');
w = NaN(numel(f), 1);
for i = 1:numel(f)
    Z = load(fullfile(d, f(i).name));
    en = NaN;
    if isfield(Z.r, 'mis') && isfield(Z.r.mis, 'mr')
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if ~isempty(o)
            en = double(o.entered);
        end
    end
    w(i) = Z.r.wall;
    fprintf(fid, '| %s | %d | %.0f | %d |\n', f(i).name, Z.r.seed, w(i), en);
end
fprintf(fid, '\n%d file(s); wall time per flight: median %.0f s, max %.0f s\n', numel(f), median(w), max(w));
fclose(fid);
fprintf('%d file(s), median wall %.0f s\n', numel(f), median(w));
end
