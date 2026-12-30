# what a bias-free 3-axis magnetometer observes that a heading does not: posterior tilt sigma after 10 s, attitude error only, prior 0.5 deg per axis
import numpy as np
d=np.pi/180; B=50*np.array([np.cos(30*d),0,np.sin(30*d)]); sk=lambda a: np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]])
P0=np.linalg.inv(np.diag([(.5*d)**2]*3)); n=2000
H=sk(B); r=0.05*100    # PX4: R = (0.05 gauss = 5 uT)^2 per axis, as the filter weighs it
for nm,I in (('nothing',0),('heading 1 deg',n*np.outer([0,0,1],[0,0,1])/(1*d)**2),('3-axis field, PX4 weight 5 uT',n*H.T@H/r**2),('3-axis field, true noise 0.3 uT',n*H.T@H/.3**2)):
    print(f'{nm:32s} sigma of rotation about N, E, D [deg]:',np.round(np.sqrt(np.diag(np.linalg.inv(P0+I)))/d,3),' -> velocity error after 10 s from tilt: East (about N) %.2f, North (about E) %.2f m/s'%tuple(9.81*10*np.sqrt(np.diag(np.linalg.inv(P0+I)))[:2]))
