import sys, json; sys.dont_write_bytecode=True
root,S=sys.argv[1:3]; sys.path.insert(0,root+'/experiments/ml')
import numpy as np, s78_eval as E
ft=E.load_features([S+'/s7v5c/s7v5c_features.csv']); seg=E.load_segments(root+'/data/s7/s7_segments.csv')
cal=json.load(open(root+'/analysis/staged/env/S7_calib_v5c.json')); old=json.load(open(root+'/analysis/staged/env/S7_calib_v5b.json'))
print('16 old entries identical:', all(cal['flyers'][f]==old['flyers'][f] for f in old['flyers']), 'regime', cal['regime']==old['regime'], 'margin', cal['margin']==old['margin'], cal['x_max'])
print('chosen',cal['chosen'],'| W50',cal['chosen_w50'],'| twin',cal['chosen_twin'],'| S8 flyers',E.s8_flyers(cal))
codes=E.day_codes(seg); import pandas as pd; cls=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed').loc[seg.seed].iloc[:,:]; cls=cls[[c for c in cls.columns if c in ('cls','class','wind_class')][0]].to_numpy()
F=list(cal['flyers']); fds={f:E.FlyerData(ft,seg,f) for f in F}
def Sg(f,W):
    i=cal['flyers'][f][f'W{W}']['idx']; d=fds[f]; l=d.lost[W][:,i]; return np.where(l,0,np.nan_to_num(d.DS[W][:,i])), l
for W in (20,50):
    o,lo=Sg('e2cm5',W); print(f'--- W {W}: e2cm5 S {o.mean():.1f} m lost {lo.sum()}')
    for f in F[1:]:
        s,l=Sg(f,W); r,a,b=E.day_boot(o,s,codes)
        print(f'{f:14s} S {s.mean():6.1f} lost {l.sum():3d}  R {r:.3f} [{a:.3f}, {b:.3f}]  '+' '.join(f'{c} {o[cls==c].mean()/s[cls==c].mean():.2f}' for c in ('light','moderate','strong')))
for W in (20,50):
    q=E.equal_distance(fds,codes,'e2cm5',cal['flyers']['e2cm5'][f'W{W}']['idx'],[f for f in E.s8_flyers(cal) if f!='e2cm5'],W)
    print(f"S9 W {W}: D {q['D']:.1f} m, e2cm5 {100*q['ours']:.1f} %")
    for f,r in q['rivals'].items(): print(f"  {f:14s} {100*r['share']:.1f} %  +{100*r['diff']:.1f} [{100*r['diff_ci'][0]:.1f}, {100*r['diff_ci'][1]:.1f}]  x{r['ratio']:.1f} [{r['ratio_ci'][0]:.1f}, {r['ratio_ci'][1]:.1f}] {r['reached']}")
