root='/home/user/yaw-modulated-gnss-denied-uav'; addpath(fullfile(root,'checks')); add_project_paths();
for q={'wpr','wpn','p3d','p2','rp'}, addpath(fullfile(root,'experiments',q{1})); end
warning('off','all'); S=getenv('SS'); L=dir([S '/rfdev/all/*.mat']); r=str2double(getenv('RK'));
for i=r:4:numel(L)
  d=rf_load([S '/rfdev/all/' L(i).name]); b=rf_build(d); M=struct();
  for f={'e2cm5','e0cm5_pool'}
    F=rf_make(f{1},b,d,[]); e=F.em; z=struct('x',F.x,'P',F.P,'D1',e.dm.D1,'D2',e.dm.D2,'d0',e.dm.d0,'m',e.m,'g',e.g,'dt',e.dt,'tau_h',e.tau_h,'tau_v',e.tau_v,'sig_h',e.sig_h,'sig_v',e.sig_v,'beta_tau',e.beta_tau,'beta_sig',e.beta_sig(:).*ones(3,1),'q_v',e.q_v,'gyro_nd',e.gyro_nd(:),'q_ba',e.q_ba(:),'q_bg',e.q_bg(:),'q_wbar',e.q_wbar,'q_wz',e.q_wz,'acc_nd',e.acc_nd,'R_acc0',e.R_acc0(:),'Rh',F.rf.R,'big',F.rf.big,'R_baro',e.R_baro,'R_gnss',e.R_gnss,'R_vel',e.R_vel(:),'jf',e.jac_floor,'consider',e.ix.consider,'a_n',F.post.g.a_n,'s_nom2',F.post.g.s_nom2,'kd_meas',e.kd_meas,'sig_floor',F.post.g.sig_floor,'qfloor',F.post.g.e2_qfloor,'tilt',b.r.sig_tilt);
    M.(f{1})=z; end
  M.decl=atan2(d.B(2),d.B(1)); save('-v7',[S '/gap/em/' L(i).name],'M');
end
