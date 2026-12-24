# Independent recheck of the spd ratios: own code, numpy only; does not import spd_eval.py. Half = days alternating over the sorted day list is NOT assumed: the split is read from the evaluator's text below.
import sys,numpy as np,pandas as pd
T,root=sys.argv[1:3]; g=pd.read_csv(root+'/analysis/staged/env/V5_dev_segments.csv').set_index('seed')
def load(n,W):
    d=pd.read_csv(f'{T}/{n}'); D={}
    for fl,x in d.groupby('flyer'):
        x=x.set_index('seed').reindex(g.index); s=x[[f'ds{W}_{j}' for j in range(1,41)]].to_numpy(float); l=x[[f'dg{W}_{j}' for j in range(1,41)]].to_numpy(float); m=~np.isfinite(l)|(l>0); s=np.where(m,0,np.nan_to_num(s)); D[fl]=(s,m)
    return D
if __name__=='__main__':
    pl=pd.read_csv(T+'/spd_plan.csv')
    for W in (20,50):
        D=load('spd_corr.csv',W)
        for j in (9,): print(W,{k:(round(v[0][:,j].mean(),1),int(v[1][:,j].sum())) for k,v in D.items() if k.startswith(('e2','vb5_q05','iaer1005_q10','e0cm'))})
        # simple in-sample equal safety: largest mean S among scales losing at most 5 % of all 139 (no cross-fit): a cruder but independent reading
        o={}
        for k,(s,m) in D.items():
            q=np.where(m.mean(0)<=.05)[0]
            if len(q): b=q[np.argmax(s[:,q].mean(0))]; o[k]=(s[:,b].mean(),int(m[:,b].sum()),(b+1)/10)
        for r in ('e2cm5_v05','e2cm5_v14','iaer1005_q10_v14','vb5_q05_v14','e0p_def_hd_v14','e0p_def_cm_v14','e0cm5_pool_v14'):
            if r in o: print(f'  W{W} e2cm5_va / {r}: {o["e2cm5_va"][0]/o[r][0]:.3f}   S {o["e2cm5_va"][0]:.0f} / {o[r][0]:.0f}  lost {o["e2cm5_va"][1]} / {o[r][1]}  scale {o["e2cm5_va"][2]} / {o[r][2]}')
            else: print('  ',r,'no scale at 5 %')
