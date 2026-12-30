# dev half of the real recordings only: is there a kind of flight in which the learned law beats the constant laws? all looked-at cases are printed
import sys,numpy as np,pandas as pd
S=sys.argv[1]; T=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); K=['vehicle','log_id','cut']; T=T[T.mag_sd<=20]; bad=T.assign(b=~(T.pre95<=3)).groupby(K).b.any(); T=T.set_index(K); T=T[~bad.reindex(T.index).to_numpy()].reset_index()
P=lambda c: T.pivot(index=K,columns='flyer',values=c); f=pd.read_csv(S+'/gap/feat.csv').set_index(['log_id','cut']); I=pd.read_csv(S+'/gap/intens.csv').rename(columns={'log':'log_id'}).set_index(['log_id','cut']); ix=P('e40').index; k2=pd.MultiIndex.from_arrays([ix.get_level_values(1),ix.get_level_values(2)]); f=f.reindex(k2); I=I.reindex(k2); veh=ix.get_level_values(0).to_numpy(); rng=np.random.default_rng(8)
E={h:np.log(P(h).clip(1,500).fillna(500)) for h in ('e20','e40','e60')}
def show(n,m):
    m=np.asarray(m); o=[]
    for h in ('e20','e40','e60'):
        for c in ('e0cm5_pool','iaer1005','crc5x_pool'):
            r=(E[h][c]-E[h]['e2cm5'])[m]; s=r.groupby(veh[m]).mean().to_numpy(); b=[s[rng.integers(0,len(s),len(s))].mean() for _ in range(800)]
            o.append(f"{np.exp(s.mean()):.2f}"+(f" [{np.exp(np.percentile(b,5)):.2f},{np.exp(np.percentile(b,95)):.2f}]" if c=='e0cm5_pool' else ''))
    print(f"{n:42s} n {m.sum():3d} veh {len(set(veh[m])):3d} | error of others / E2 | 20 s: no learning {o[0]}, IAE {o[1]}, Crocoll {o[2]} | 40 s: {o[3]}, {o[4]}, {o[5]} | 60 s: {o[6]}, {o[7]}, {o[8]}")
yd,dv,vm=f.yaw_dev.to_numpy(),f.dv.to_numpy(),f.vm.to_numpy(); U=I.U.to_numpy(); sg=I.sig.to_numpy(); hv=(vm<1)
show('all',yd==yd); st=(yd<15)&(dv<1.5); show('straight and steady',st); show('hover (mean speed < 1 m/s)',hv); show('straight cruise (> 4 m/s, dv < 3, yaw < 15)',(yd<15)&(dv<3)&(vm>4)); show('turning and manoeuvring',(yd>90)&(dv>3))
show('mean wind < 2 m/s',U<2); show('mean wind 2-4',(U>=2)&(U<4)); show('mean wind > 4',U>=4); show('steady, wind > 3',st&(U>3)); show('steady, wind < 3',st&(U<=3))
show('gusty (learned sigma > 1.03)',sg>1.03); show('calm (learned sigma < 0.73)',sg<.73)
