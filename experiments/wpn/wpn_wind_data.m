function W = wpn_wind_data(files)
%WPN_WIND_DATA Measured horizontal wind series for the WP-N real-wind test.
%   W = WPN_WIND_DATA(files), files a cell array of CSV files from WPN_MOTUS_CONVERT.PY
%   (MoTUS, EPFL, Zenodo doi:10.5281/zenodo.1033386, CC BY 4.0; 20 Hz Gill WindMaster,
%   columns n_toward, e_toward, valid). W.fs = 20 Hz, W.w{i} (2 x N_i, N-E, m/s, the
%   velocity the air moves with), W.valid{i}, W.files. A .mat cache next to each CSV is
%   used when present.
W.fs = 20;
W.files = files;
for i = 1:numel(files)
    cache = regexprep(files{i}, '\.csv$', '.mat');
    if exist(cache, 'file')
        L = load(cache);
        A = L.A;
    else
        A = dlmread(files{i}, ',');
        save(cache, 'A', '-v7');
    end
    W.w{i} = A(:, 1:2).';
    W.valid{i} = A(:, 3).' > 0;
end
end
