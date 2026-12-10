function rns_export()
%RNS_EXPORT Stage RN sweep: one AP_EXPORT table per drag-noise value (distances from the final entry), for
%   experiments/ml/rn_sweep_eval.py: results/env/lh_features_rn<100 x value>.csv.
for v = rns_values()
    pfx = sprintf('rn%03d', round(100*v));   % the table's name (read by rn_sweep_eval.py)
    ap_export([], fullfile('results', 'env', sprintf('lh_features_%s.csv', pfx)), [20 50 100 200], 'entry', ...
              strrep(pfx, 'rn', 'r4'));      % RN revision 8: the flights' file prefix r4*
end
end
