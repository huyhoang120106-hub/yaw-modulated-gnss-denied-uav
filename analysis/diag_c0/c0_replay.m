root='/home/user/yaw-modulated-gnss-denied-uav'; addpath([root '/checks']); add_project_paths(); for d={'wpr','wpn','p3d','p2'} addpath(fullfile(root,'experiments',d{1})); end
sd=getenv('SD'); load(['rec_' sd '.mat']); ix=REC.F0.em.ix; sh=1; T=[1 5 10 15 19]*200; n=numel(REC.sens);
nx=@(e) e+1;                                   % error index -> nominal index for the states after the quaternion
grp=struct('bias',[ix.ba ix.bg],'wind',[ix.wbar ix.wg],'kd',ix.kd,'pv',[ix.p ix.v],'att',ix.th);
vs={'E2','base','P_E2','keep_bias','keep_wind','keep_drag','keep_att','keep_pv','no_drag_meas','E2_no_drag_meas','bias_const','windQx10'};
for iv=1:numel(vs)
  v=vs{iv}; F0=REC.F0; F=F0; o=REC.orc0;
  if strcmp(v,'bias_const') ie_f=[0;0;0]; end
  if strcmp(v,'bias_const')                     % mean of the implied biases over the outage (what a constant can best be)
    M=cell2mat(REC.tr); o.ba=mean(M(14:16,:),2); o.bg=mean(M(17:19,:),2);
  end
  if ~any(strcmp(v,{'E2','E2_no_drag_meas'})) F=e3o_write_state(F0,o); end
  if strcmp(v,'P_E2') F.P=F0.P; end
  if strncmp(v,'keep_',5)
    g=v(6:end); if strcmp(g,'drag') g='kd'; F.em.dm=F0.em.dm; F.em.D2=F0.em.D2; end
    e=grp.(g);
    if strcmp(g,'att') F.x(ix.nq)=F0.x(ix.nq);
    elseif strcmp(g,'pv') F.x([ix.np ix.nv])=F0.x([ix.np ix.nv]);
    else F.x(e+sh)=F0.x(e+sh); if strcmp(g,'wind') F.x(ix.nwz)=F0.x(ix.nwz); e=[e ix.wz]; end, end
    F.P(e,:)=0; F.P(:,e)=0; F.P(e,e)=F0.P(e,e);
  end
  if any(strcmp(v,{'no_drag_meas','E2_no_drag_meas'})) F.em.R_acc=F.em.R_acc*0+1e6; F.post=[]; end
  if strcmp(v,'windQx10') F.em.sig_h=F.em.sig_h*3; F.em.q_wbar=F.em.q_wbar*3; F.post=[]; end
  out=''; se=0; E=zeros(1,n); ds=NaN;
  for k=1:n
    F=p3n_flyer_step(F,REC.sens{k});
    tr=REC.tr{k};
    if any(k==T) out=[out sprintf(' %6.2f(%.2f)',norm(F.x(1:2)-tr(1:2)),sqrt(trace(F.P(1:2,1:2))/2))]; end
  end
  printf('%s %-16s%s\n',sd,v,out);
end
a=REC.F0.em; printf('%s sig_h %.3g tau %.3g qw %.3g | kdP %s ba err E2 %s att %.4f\n',sd,a.sig_h,a.tau_h,a.q_wbar,mat2str(diag(REC.F0.P)(ix.kd).',2),mat2str(REC.F0.x(ix.ba+sh).'-REC.orc0.ba.',2),2*acos(min(1,abs(REC.F0.x(ix.nq).'*REC.orc0.q(:)))));
