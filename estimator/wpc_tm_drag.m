function [f1, f2] = wpc_tm_drag(vr1, vr2, k1, k2, dm)
%WPC_TM_DRAG Drag f = -(d0 + D1 vr + |vr| D2 diag(kd) vr) for columns, complex-safe.
sp = sqrt(vr1.^2 + vr2.^2);
u1 = k1.*vr1;
u2 = k2.*vr2;
f1 = -(dm.d0(1) + dm.D1(1, 1)*vr1 + dm.D1(1, 2)*vr2 + sp.*(dm.D2(1, 1)*u1 + dm.D2(1, 2)*u2));
f2 = -(dm.d0(2) + dm.D1(2, 1)*vr1 + dm.D1(2, 2)*vr2 + sp.*(dm.D2(2, 1)*u1 + dm.D2(2, 2)*u2));
end
