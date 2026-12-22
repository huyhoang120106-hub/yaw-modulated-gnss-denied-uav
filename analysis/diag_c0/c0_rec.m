root='/home/user/yaw-modulated-gnss-denied-uav'; addpath([root '/checks']); add_project_paths();
for d = {'wpr','wpn','p3d','p2'} addpath(fullfile(root,'experiments',d{1})); end
addpath([root '/tests']);
p=params_default(); c=sk8_px4_params(p); pw=wpn_sk8px4(p,wpr_params(p),c,'WORST'); p3=p3_sk8px4(p3_params(pw),c); mp=p3_mission_params(pw,p3); n3=p3n_params(pw,p3); dt=1/pw.imu.rate;
addpath('<scratch>/sh2');
global REC
cfg = struct('mode','flyer','c',c,'T_draw',140,'wind',struct('mean',[-2;1;0],'sigma_u',0.5),'wind_nom',struct('mean',[-2;1;0],'sigma',0.5),'t_loss',14.013,'cal_sweep',0,'pre_fig8',false,'traj',struct('t_start',2,'t_stop',6),'mis',struct('Tfwd',5,'loops',[1 1],'horizon',20,'back',10,'cal_tail',2,'f8_amp',2));
seed=str2double(getenv('SD')); R=p3n_mission(struct('p',pw,'p3',p3,'mp',mp,'n3',n3,'seg',[],'cfg',cfg),seed,'e2oi5');
save('-v7',sprintf('rec_%d.mat',seed),'REC'); printf('rec %d %d steps\n',seed,numel(REC.sens));
