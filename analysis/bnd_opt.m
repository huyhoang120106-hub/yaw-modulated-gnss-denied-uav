function opt = bnd_opt(b, varargin)
%BND_OPT Options of BND_PCRB and BND_GRAMIAN: the baseline of decision_criterion.md.
%   opt = BND_OPT(b) is the baseline (decision wind rate b.dwdt_decision,
%   tau_wd = b.tau_wd, barometer off, magnetometer heading accuracy b.mag_acc
%   not calibrated in flight, wd and b_m reset at t_loss, no uplink, no prior).
%   uplink_extra_var [m^2/s^2] is added to the per-sample uplink noise (WP1b
%   range model, WP1B_UPLINK_RANGE); 0 in WP1.
%   opt = BND_OPT(b, name, value, ...) changes fields.
opt.dwdt = b.dwdt_decision;
opt.tau_wd = b.tau_wd;
opt.baro = false;
opt.mag_acc = b.mag_acc;
opt.mag_cal = false;
opt.keep_wd = false;
opt.uplink = [];
opt.uplink_extra_var = 0;
opt.wd_prior = [];
opt.closed_loop = false;
for i = 1:2:numel(varargin)
    if ~isfield(opt, varargin{i})
        error('bnd_opt:field', 'Unknown option ''%s''.', varargin{i});
    end
    opt.(varargin{i}) = varargin{i + 1};
end
end
