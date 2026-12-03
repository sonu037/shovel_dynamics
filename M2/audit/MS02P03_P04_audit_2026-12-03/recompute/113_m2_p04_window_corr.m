% 113  READ-ONLY (2026-12-03). Are the P04 correlations (and the narrow
% non-monotonic 1-r) a property of the trajectory, or of the 25 s window holding
% a non-integer number of periods? Recompute over the last n WHOLE periods.
E = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013\M2\experiments';
fams = {'M2_04_w','WIDE'; 'M2_04n_w','NARROW'};
wv = {'0.314','0.500','0.700','1.000','1.360'}; W = [pi/10 0.5 0.7 1 1.36];
for f = 1:2
    fprintf('-- %s\n%6s | %11s %11s %11s %11s | %11s %11s %11s %11s | %9s %9s\n', fams{f,2}, 'w', ...
        'r_grav25','r_in25','r_full25','1-r25', 'r_grav_int','r_in_int','r_full_int','1-r_int', 'in/co25','in/co_int');
    for j = 1:5
        S = load(fullfile(E,'04_frequency_sweep',[fams{f,1} wv{j} '.mat'])); R = S.R; x = R.sig;
        g = R.params.g; c = R.params.c; r = x.d4 + c;
        sl = (x.d4+1.5).*cos(x.q3); sg = g*r.*cos(x.q3); si = r.^2.*x.q3dd; sc = 2*r.*x.d4d.*x.q3d; sf = sg+si+sc;
        a = R.trimIdx; T = 2*pi/W(j); n = floor((R.t(end)-5)/T); b = R.t >= R.t(end) - n*T;
        fprintf('%6s | %11.7f %11.7f %11.8f %11.4e | %11.7f %11.7f %11.8f %11.4e | %9.3f %9.3f\n', wv{j}, ...
            corr(sl(a),sg(a)), corr(sl(a),si(a)), corr(sl(a),sf(a)), 1-corr(sl(a),sf(a)), ...
            corr(sl(b),sg(b)), corr(sl(b),si(b)), corr(sl(b),sf(b)), 1-corr(sl(b),sf(b)), ...
            rms(si(a))/rms(sc(a)), rms(si(b))/rms(sc(b)));
    end
end
fprintf('DONE 113\n');
