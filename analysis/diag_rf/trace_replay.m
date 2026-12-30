root='/home/user/yaw-modulated-gnss-denied-uav'; addpath(fullfile(root,'checks')); add_project_paths();
for q={'wpr','wpn','p3d','p2','rp'}, addpath(fullfile(root,'experiments',q{1})); end
warning('off','all'); d=rf_load(getenv('RFM')); b=rf_build(d,str2double(getenv('ST'))); c=1; kc=d.kg(find(d.t_last<=d.cut(c),1,'last'));
F=rf_make('e0cm5_pool',b,d,[]); F.em.R_acc0(:)=b.r.no_weight; [~,al]=rf_fly(F,d,d.cut(c),kc+40,true); veh=rf_vehicle(al,d,b,d.cut(c)); ke=min(kc+12000,double(d.n));
[F,o]=rf_fly(rf_make(getenv('RFF'),b,d,veh),d,d.cut(c),ke,true); save('-v7',getenv('OUT'),'al','veh','kc','o');
