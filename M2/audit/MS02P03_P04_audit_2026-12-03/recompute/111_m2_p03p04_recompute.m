% 111  READ-ONLY independent recompute for the MS02P03 + MS02P04 audit (2026-12-03).
% No simulation, nothing saved into the repository. Prints only.
% Checks: (1) trajectory frequency and crowd stroke actually realised in each file
% (the per-case files do not store omega_traj or the stroke); (2) the P04 summary
% files D04/D04n against a recompute from the raw signals (the code that wrote
% them was never committed); (3) whether the P03/P04 q3 recovery error is the
% saddle damping rounding found in MS02P01 rev2.
E = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013\M2\experiments';
db = 66.322512 - 3800*pi/180;      % N m/(deg/s), MS02P01 rev2
tau = 0.05;  G = @(w) 1./(1+(w*tau).^2);   % second-order motion-input filter gain (log 2026-09-07)
opts = optimset('TolX',1e-10);

fprintf('==== A. P03 amplitude sweep: damping-rounding test\n');
fprintf('%6s %13s %13s %11s %13s %13s %13s\n','kN','maxErr','max|db*qd|','corr','max|rem|','mean(db*qd)','intercept');
for L = [10 50 100 200 500 1000]
    S = load(fullfile(E,'03_amplitude_sweep',sprintf('M2_03_%dkN.mat',L))); R = S.R; x = R.sig; i = R.trimIdx;
    err = x.e_tau3(i) - x.ref3(i);
    dmp = db*rad2deg(x.q3d(i));
    rem = err - dmp;
    fprintf('%6d %13.6e %13.6e %11.8f %13.6e %13.6e %13.6e\n', L, max(abs(err)), max(abs(dmp)), corr(err,dmp), max(abs(rem)), mean(dmp), R.q3.intercept);
end

fprintf('\n==== B. P04 per-case: realised trajectory frequency, strokes, damping test\n');
fams = {'M2_04_w','WIDE',2,8.75; 'M2_04n_w','NARROW',0.27,9.77};
wv = {'0.314','0.500','0.700','1.000','1.360'};
REC = struct();
for f = 1:2
    fprintf('-- %s\n', fams{f,2});
    fprintf('%6s %10s %10s %10s %10s %10s %10s %11s %12s %12s\n','file','w_fit','A_q3 deg','A_q3/G','A_d4 m','A_d4/G','B_d4','corr(dmp)','maxErr','max|rem|');
    for j = 1:5
        S = load(fullfile(E,'04_frequency_sweep',[fams{f,1} wv{j} '.mat'])); R = S.R; x = R.sig; i = R.trimIdx; t = R.t(i);
        q = rad2deg(x.q3(i));
        cost = @(w) norm(q - [ones(size(t)) sin(w*t) cos(w*t)]*([ones(size(t)) sin(w*t) cos(w*t)]\q));
        w = fminbnd(cost, 0.25, 1.5, opts);
        B = [ones(size(t)) sin(w*t) cos(w*t)]\q;  Aq = hypot(B(2),B(3));
        d = x.d4(i); Bd = [ones(size(t)) sin(w*t) cos(w*t)]\d; Ad = hypot(Bd(2),Bd(3));
        err = x.e_tau3(i) - x.ref3(i); dmp = db*rad2deg(x.q3d(i)); rem = err - dmp;
        fprintf('%6s %10.6f %10.5f %10.5f %10.6f %10.6f %10.6f %11.8f %12.5e %12.5e\n', wv{j}, w, Aq, Aq/G(w), Ad, Ad/G(w), Bd(1), corr(err,dmp), max(abs(err)), max(abs(rem)));
        % sensitivity columns (sensitivity_diagnostic.m lines 40-49)
        g = R.params.g; c = R.params.c;
        q3 = x.q3(i); q3d = x.q3d(i); q3dd = x.q3dd(i); d4 = x.d4(i); d4d = x.d4d(i); r = d4 + c;
        sl = (d4+1.5).*cos(q3); sg = g*r.*cos(q3); si = r.^2.*q3dd; sc = 2*r.*d4d.*q3d; sd = si+sc; sf = sg+sd;
        REC.(fams{f,2}).omega(j) = w;
        REC.(fams{f,2}).d4dot_max_trim(j) = max(abs(d4d));  REC.(fams{f,2}).d4dot_max_all(j) = max(abs(x.d4d));
        REC.(fams{f,2}).d4ddot_trim(j) = max(abs(x.d4dd(i)));
        REC.(fams{f,2}).R_dyn(j) = rms(sd)/rms(sg);
        REC.(fams{f,2}).r_L_grav(j) = corr(sl,sg); REC.(fams{f,2}).r_L_inert(j) = corr(sl,si);
        REC.(fams{f,2}).r_L_cor(j) = corr(sl,sc); REC.(fams{f,2}).r_L_full(j) = corr(sl,sf);
        REC.(fams{f,2}).in_over_co(j) = rms(si)/rms(sc);
        REC.(fams{f,2}).co_over_grav(j) = rms(sc)/rms(sg); REC.(fams{f,2}).in_over_grav(j) = rms(si)/rms(sg);
        REC.(fams{f,2}).slope(j) = R.q3.slope; REC.(fams{f,2}).omr2(j) = R.q3.oneMinusR2;
    end
end

fprintf('\n==== C. Stored summaries vs recompute from raw signals\n');
pairs = {'M2_04_sweep_wide.mat','D04','WIDE'; 'M2_04_sweep_narrow.mat','D04n','NARROW'};
for p = 1:2
    S = load(fullfile(E,'04_frequency_sweep',pairs{p,1})); D = S.(pairs{p,2}); Rc = REC.(pairs{p,3});
    fprintf('-- %s  (stored date %s)\n', pairs{p,3}, D.date);
    fl = {'R_dyn','R_dyn'; 'r_L_grav','r_L_grav'; 'r_L_inert','r_L_inert'; 'r_L_cor','r_L_cor'; 'r_L_full','r_L_full'; 'oneMinusR2','omr2'; 'd4dot_max','d4dot_max_trim'; 'd4dot_max','d4dot_max_all'; 'd4ddot_ss','d4ddot_trim'};
    for k = 1:size(fl,1)
        a = D.(fl{k,1}); b = Rc.(fl{k,2});
        fprintf('  %-10s vs %-15s max|diff| %.3e   stored %s\n', fl{k,1}, fl{k,2}, max(abs(a(:)-b(:))), mat2str(a,7));
    end
    fprintf('  1-r_full (stored)    %s\n', mat2str(1-D.r_L_full,4));
    fprintf('  1-r_full (recomputed)%s\n', mat2str(1-Rc.r_L_full,4));
    fprintf('  rms(s_in)/rms(s_co)  %s\n', mat2str(Rc.in_over_co,4));
    fprintf('  s_co/s_grav %%        %s\n', mat2str(100*Rc.co_over_grav,4));
    fprintf('  s_in/s_grav %%        %s\n', mat2str(100*Rc.in_over_grav,4));
    fprintf('  omega fitted         %s  (stored %s)\n', mat2str(Rc.omega,7), mat2str(D.omega,7));
    fprintf('  R_dyn(1.36)/R_dyn(0.314) = %.4f ; (w ratio)^2 = %.4f ; filter-corrected = %.4f\n', ...
        Rc.R_dyn(5)/Rc.R_dyn(1), (Rc.omega(5)/Rc.omega(1))^2, (Rc.omega(5)/Rc.omega(1))^2*G(Rc.omega(5))/G(Rc.omega(1)));
    fprintf('  d4ddot ratio = %.4f\n', Rc.d4ddot_trim(5)/Rc.d4ddot_trim(1));
end

fprintf('\n==== D. Is the wide w0.314 file the P02 baseline?\n');
A = load(fullfile(E,'04_frequency_sweep','M2_04_w0.314.mat')); B = load(fullfile(E,'02_known_load','M2_100kN_0p1111Hz_sp1p50.mat'));
P = load(fullfile(E,'04_frequency_sweep','M2_04_pilot_baseline.mat'));
fprintf('  max|tau3 diff| w0.314 vs P02 %.3e ; pilot vs P02 %.3e ; same length %d\n', max(abs(A.R.sig.tau3_meas-B.R.sig.tau3_meas)), max(abs(P.R.sig.tau3_meas-B.R.sig.tau3_meas)), numel(A.R.t)==numel(B.R.t));
fprintf('DONE 111\n');
