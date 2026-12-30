function rf_run(dirmat, out, flyers, sets)
%RF_RUN All converted logs of a folder through the filters (stages A and B): one CSV row per outage and filter, the table of rf_eval.py plus the vehicle layer.
%   RF_RUN(dirmat, out, flyers, sets): sets = start settings (RF_criteria.md Section 10; [] = the one in force); dirmat/<log_id>.mat from RF_FETCH.PY, out = CSV, flyers [] = RF_PARAMS. A log that fails stops the run: nothing is left out in silence.
if nargin < 3
    flyers = [];
end
if nargin < 4 || isempty(sets)
    r = rf_params(0);
    sets = r.set0;
end
f = dir(fullfile(dirmat, '*.mat'));
fid = fopen(out, 'w');
fprintf(fid, ['log_id,cut,set,flyer,gnss_after,pre95,e20,e40,e60,nees40,logdet40,stop20,lost20,stop50,lost50,' ...
    'delay,known_imu,form,k5x,k5y,sigx,sigy,offx,offy,bax,bay,law_sig,law_T,law_q,wall,mag_sd,tout20,tout50,g20,g50\n']);
for i = 1:numel(f)
    d = rf_load(fullfile(dirmat, f(i).name));
    [~, id] = fileparts(f(i).name);
    T = [];
    for q = sets
        T = [T, rf_replay(d, flyers, [], q)]; %#ok<AGROW>
    end
    r = rf_params(d.acc_id);
    for x = T
        c = x.veh.cal;
        k5 = [NaN NaN];
        if c.ok
            q = c.c;
            switch c.form
                case 'L', k5 = q(:, 1).';
                case 'Q', k5 = 5*q(:, 1).';
                otherwise, k5 = (q(:, 1) + 5*q(:, 2)).';
            end
        end
        fm = c.form;
        if isempty(fm)
            fm = '-';
        end
        fprintf(fid, '%s,%d,%d,%s,%d,%.3f,%.3f,%.3f,%.3f,%.4f,%.4f,%.1f,%d,%.1f,%d,', id, x.cut, x.set, x.flyer, x.gnss_after, x.pre95, x.err, x.nees40, x.logdet40, x.stop(1), x.lost(1), x.stop(2), x.lost(2));
        fprintf(fid, '%.3f,%d,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.5f,%.0f,', d.delay, r.known, fm, k5, c.sig_rel, x.veh.off, x.veh.ba, x.law, x.wall);
        g = round(x.stop_c/(40*d.dt));                      % stop times in GNSS epochs (0.2 s), one per scale of r.cgrid
        fprintf(fid, '%.2f,%.1f,%.1f,%s,%s\n', d.mag_sd(x.cut), x.t_out, strtrim(sprintf('%d ', g(1, :))), strtrim(sprintf('%d ', g(2, :))));
    end
    fprintf('%s: %d rows, %.0f s of flight\n', id, numel(T), d.n*d.dt);
end
fclose(fid);
end
