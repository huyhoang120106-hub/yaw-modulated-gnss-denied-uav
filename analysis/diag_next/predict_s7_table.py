# recheck of the table in PREDICT_criteria.md Section 2 through the committed functions (S7 only)
import sys, json, numpy as np, pandas as pd; root, S = sys.argv[1:3]; sys.path.insert(0, root+'/experiments/ml'); import predict_eval as M; E, V = M.E, M.V; env = root+'/analysis/staged/env/'
cal, riv, fz = (json.load(open(env+f)) for f in ('S7_calib_v5d.json', 'S7_rivals.json', 'PREDICT_frozen.json')); seg = E.load_segments(root+'/data/s7/s7_segments.csv'); df = E.load_features([S+'/s7v5d/s7v5d_features.csv']); ws = pd.read_csv(S+'/rival/s7_wstd.csv')
law = df[df.flyer == M.OURS].set_index('seed').reindex(seg.seed)[M.LAW].reset_index(); lk = M.lock(law, fz).set_index('seed').loc[seg.seed]; code = E.day_codes(seg); pl = seg.source.str.split('_').str[0].to_numpy()
for W in (20, 50):
    L, P, D = M.flown(df, seg, W), lk[f'P{W}'].to_numpy(), lk[f'D{W}'].to_numpy(); en = L > 0; r = L[en]/P[en]; a, b = np.abs(np.log(r)), np.abs(np.log(L[en]/fz['one_number'][f'W{W}'])); s, lost = M.safe(L, D)
    print(W, 'median', round(np.median(r), 2), {p: round(np.median((L/P)[en & (pl == p)]), 2) for p in np.unique(pl)}, 'middle half', np.percentile(r, [25, 75]).round(2), 'err', a.mean().round(3), b.mean().round(3), 'lost', lost.sum())
    fd = E.FlyerData(df, seg, M.OURS); print('  own bound', np.round(E.day_boot(s, E.S_at(fd, W, cal['flyers'][M.OURS][f'W{W}']['idx'])[0], code), 3))
    for f in M.RIVALS+M.CONST: print('  ', f, np.round(E.day_boot(s, E.S_at(E.FlyerData(df, seg, f), W, cal['flyers'][f][f'W{W}']['idx'])[0], code), 3))
    z = riv['rules'][f'W{W}']['e2cm5:wstd']; q = V.score('wstd', L, ws[ws.flyer == 'e2cm5'].set_index('seed').s60.reindex(seg.seed).to_numpy(), z['k'], z['p']); print('   simple rule', np.round(E.day_boot(s, q[0], code), 3), 'lost', q[1].sum())
