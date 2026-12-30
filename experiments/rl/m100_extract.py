"""Extract IMU, navigation and anemometer topics of one split's flights from raw_files.zip (doi 10.1184/R1/12683453) into DIR/npz/<flight>.npz.
Only the flights of the asked split are opened. Usage: python -I m100_extract.py DIR dev|test   (DIR/dl/raw_files.zip; needs the package rosbags 0.11.11)"""
import zipfile, sys, pandas as pd, numpy as np, pathlib
from rosbags.rosbag1 import Reader
from rosbags.typesys import get_typestore, get_types_from_msg, Stores
B=pathlib.Path(sys.argv[1]); want=sys.argv[2]
fl=pd.read_csv(pathlib.Path(__file__).resolve().parents[2]/'data/m100_flights.csv'); fl=fl[fl.split==want]
z=zipfile.ZipFile(B/'dl/raw_files.zip'); names=set(z.namelist()); first=True
ts0=get_typestore(Stores.ROS1_NOETIC)
for f in fl.flight:
    n=f'raw/{f}/raw.bag'
    if n not in names: print('missing',f); continue
    (B/'npz').mkdir(exist_ok=True); p=B/f'tmp_{f}.bag'; p.write_bytes(z.read(n))
    try:
        with Reader(p) as r:
            ts=get_typestore(Stores.ROS1_NOETIC)
            for c in r.connections:
                if c.msgtype.startswith('anemometer'): ts.register(get_types_from_msg(c.msgdef.data if hasattr(c.msgdef,'data') else c.msgdef, c.msgtype))
            if first: print([(c.topic,c.msgtype,c.msgcount) for c in r.connections]); print([ (c.msgdef.data if hasattr(c.msgdef,'data') else c.msgdef) for c in r.connections if 'anemo' in c.msgtype])
            O={'imu':[],'odom':[],'an':[]}
            for c,t,raw in r.messages():
                if 'battery' in c.topic: continue
                m=ts.deserialize_ros1(raw,c.msgtype); t=t*1e-9
                h=m.header.stamp.sec+m.header.stamp.nanosec*1e-9 if hasattr(m,'header') else np.nan
                if 'Imu' in c.msgtype:
                    a,w,q=m.linear_acceleration,m.angular_velocity,m.orientation; O['imu'].append([t,h,a.x,a.y,a.z,w.x,w.y,w.z,q.w,q.x,q.y,q.z])
                elif 'Odom' in c.msgtype:
                    a,v,q,w=m.pose.pose.position,m.twist.twist.linear,m.pose.pose.orientation,m.twist.twist.angular; O['odom'].append([t,h,a.x,a.y,a.z,v.x,v.y,v.z,q.w,q.x,q.y,q.z,w.x,w.y,w.z,m.pose.covariance[0],m.twist.covariance[0]])
                    if first and len(O['odom'])==50: print(m.header.frame_id,m.child_frame_id)
                elif 'nemo' in c.msgtype:
                    d=[getattr(m,k) for k in ('speed','angle')]; O['an'].append([t,h]+[float(x) for x in d])
            first=False
            np.savez_compressed(B/'npz'/f'{f}.npz',**{k:np.array(v,float) for k,v in O.items()})
    except Exception as e: print('ERR',f,repr(e)[:200])
    p.unlink()
print('done',len(list((B/'npz').glob('*.npz'))))
