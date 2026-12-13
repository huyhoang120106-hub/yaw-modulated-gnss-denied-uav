function [lib, sg] = p3n_vib_lib(root, n3)
%P3N_VIB_LIB Real-vibration library of stage S5: data/vib_real3.csv (vehicle, ax, ay, az; README_vib.md).
%   [lib, sg] = P3N_VIB_LIB(root, n3): lib{v} is 3 x n (ax, ay, az) of vehicle v; sg(v) its horizontal
%   per-sample sigma sqrt(mean((a_k - a_k-1)^2) / 2) over x, y (as RV1 and env_run.m vib_lib). No persistent.
T = textscan(fileread(fullfile(root, 'data', n3.vib.file)), repmat('%f ', 1, n3.vib.n_cols), ...
    'Delimiter', ',', 'HeaderLines', 1);
iv = T{1};
nv = max(iv);
lib = cell(1, nv);
sg = zeros(1, nv);
for i = 1:nv
    kk = iv == i;
    lib{i} = [T{2}(kk).'; T{3}(kk).'; T{4}(kk).'];
    sg(i) = sqrt(mean(mean(diff(lib{i}(1:2, :), 1, 2).^2, 2)/2));
end
end
