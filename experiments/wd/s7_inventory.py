# S7/S8 inventory from the day lists only (data/*_days.csv); opens no wind samples (analysis/staged/env/S7_inventory.md).
import csv,math,collections
import os
D=os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'data') + os.sep
SEC={'motus':None,'wfip2':900,'asit':1200}
NC={'wfip2':'n_15min','asit':'n_20min'}
rows=[]
for s in ('motus','wfip2','asit'):
    for r in csv.DictReader(open(D+s+'_days.csv')):
        if r['class']=='short': continue
        sp='test' if r['split'].startswith('test') else 'cal'
        if r['split'].startswith('unused'): continue
        if s=='motus': n=54
        else: n=math.floor(int(r[NC[s]])*SEC[s]/1600)
        fr=[float(r['frac_'+c]) for c in ('light','moderate','strong')]
        rows.append((s,sp,r['class'],r['split'],n,fr,r['day']))
C=('light','moderate','strong')
print('--- per source x split x dayclass: days, ub segs (floor), est segs by class (sum n*frac)')
agg=collections.defaultdict(lambda:[0,0,[0,0,0]])
for s,sp,dc,spl,n,fr,d in rows:
    a=agg[(s,sp,dc)];a[0]+=1;a[1]+=n
    for i in range(3):a[2][i]+=n*fr[i]
for k in sorted(agg):a=agg[k];print(k,a[0],a[1],[round(x,1) for x in a[2]])
print('--- per source x split: est by segment class (all days)')
tot=collections.defaultdict(lambda:[0,0,[0,0,0]])
for s,sp,dc,spl,n,fr,d in rows:
    a=tot[(s,sp)];a[0]+=1;a[1]+=n
    for i in range(3):a[2][i]+=n*fr[i]
for k in sorted(tot):a=tot[k];print(k,a[0],a[1],[round(x) for x in a[2]])
print('--- pooled over sources, days needed for 200/class (best case, top-yield days first)')
for sp in ('cal','test'):
    for i,c in enumerate(C):
        y=sorted([n*fr[i] for s,spp,dc,spl,n,fr,d in rows if spp==sp],reverse=True)
        cum=0;k=0
        for v in y:
            cum+=v;k+=1
            if cum>=200:break
        ds=[n*fr[i] for s,spp,dc,spl,n,fr,d in rows if spp==sp and dc==c]
        print(sp,c,'total est',round(sum(y)),'best-case days',k if cum>=200 else 'unreachable','mean yield/day among dayclass days',round(sum(ds)/max(1,len(ds)),1),'n days',len(ds), 'days@mean', math.ceil(200/(sum(ds)/len(ds))) if ds and sum(ds)>0 else None)
print('--- days with est >=10 segments of class (pooled; per source)')
for sp in ('cal','test'):
    for i,c in enumerate(C):
        out=[]
        for s in ('motus','wfip2','asit'):
            y=[n*fr[i] for s2,spp,dc,spl,n,fr,d in rows if spp==sp and s2==s]
            out.append((s,sum(v>=10 for v in y),sum(v>=1 for v in y)))
        print(sp,c,out)
