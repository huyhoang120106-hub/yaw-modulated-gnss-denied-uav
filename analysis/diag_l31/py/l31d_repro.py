# L31d part 1: compares the re-flown MATLAB flights (diag_l31d_repro.m output) with the S7 tables of the same seeds and flyers.
# env: L31D_CHK (csv of diag_l31d_repro.m), L31_FEATURES_DIR (s7_features.csv and s7_flights.csv). Prints the differences (t_loss, t_entry, L20, L50, r95, nees60, frac_sat).
import os
import pandas as pd
a = pd.read_csv(os.environ['L31D_CHK'])
d = os.environ['L31_FEATURES_DIR']
f = pd.read_csv(os.path.join(d, 's7_flights.csv'))[['seed', 'flyer', 't_loss', 't_entry']]
ft = pd.read_csv(os.path.join(d, 's7_features.csv'))[['seed', 'flyer', 'L20', 'L50', 'r95_0', 'nees60', 'frac_sat']]
m = a.merge(f, on=['seed', 'flyer'], suffixes=('', '_s7')).merge(ft, on=['seed', 'flyer'], suffixes=('', '_s7'))
for c in ['t_loss', 't_entry', 'L20', 'L50', 'nees60', 'frac_sat']:
    m['d_' + c] = m[c] - m[c + '_s7']
m['d_r95'] = m['r95'] - m['r95_0']
pd.set_option('display.width', 250)
print(m[['seed', 'flyer', 'L20', 'L20_s7', 'd_t_loss', 'd_t_entry', 'd_L20', 'd_L50', 'd_r95', 'd_nees60', 'd_frac_sat']].sort_values(['flyer', 'seed']).round(5).to_string(index=False))
print(m.groupby('flyer')[['d_t_loss', 'd_t_entry', 'd_L20', 'd_L50', 'd_nees60', 'd_frac_sat']].agg(lambda x: x.abs().max()).round(5))
