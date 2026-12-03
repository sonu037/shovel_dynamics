% 112  READ-ONLY follow-up to job 111 (2026-12-03). Nothing saved.
% (1) Fit the trajectory frequency by a GRID search (job 111 used fminbnd, which
%     fell into a local minimum at 0.675 rad/s for the 0.314 files).
% (2) Test whether the 2 % gap between R_dyn scaling (18.27x / 18.33x) and the
%     filter-corrected omega^2 scaling (18.68x) comes from the trim window holding
%     a non-integer number of trajectory periods (25 s = 1.25 periods at pi/10).
E = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013\M2\experiments';
tau = 0.05;  G = @(w) 1./(1+(w*tau).^2);
fams = {'M2_04_w','WIDE'; 'M2_04n_w','NARROW'};
wv = {'0.314','0.500','0.700','1.000','1.360'};
for f = 1:2
    fprintf('-- %s\n', fams{f,2});
    fprintf('%6s %10s %9s %9s %9s %9s | %10s %10s %8s\n','file','w_fit','A_q3','A_q3/G','A_d4','A_d4/G','R_dyn(25s)','R_dyn(int)','periods');
    Rw = zeros(2,5); W = zeros(1,5);
    for j = 1:5
        S = load(fullfile(E,'04_frequency_sweep',[fams{f,1} wv{j} '.mat'])); R = S.R; x = R.sig; i = R.trimIdx; t = R.t(i);
        q = rad2deg(x.q3(i));
        wg = 0.20:0.0005:1.60; c = zeros(size(wg));
        for k = 1:numel(wg), X = [ones(size(t)) sin(wg(k)*t) cos(wg(k)*t)]; c(k) = norm(q - X*(X\q)); end
        [~,kb] = min(c); w = fminbnd(@(w) norm(q - [ones(size(t)) sin(w*t) cos(w*t)]*([ones(size(t)) sin(w*t) cos(w*t)]\q)), wg(max(kb-2,1)), wg(min(kb+2,end)));
        X = [ones(size(t)) sin(w*t) cos(w*t)]; B = X\q; Aq = hypot(B(2),B(3));
        Bd = X\x.d4(i); Ad = hypot(Bd(2),Bd(3));
        g = R.params.g; cc = R.params.c;
        q3 = x.q3; q3d = x.q3d; q3dd = x.q3dd; d4 = x.d4; d4d = x.d4d; r = d4 + cc;
        sg = g*r.*cos(q3); sd = r.^2.*q3dd + 2*r.*d4d.*q3d;
        Rw(1,j) = rms(sd(i))/rms(sg(i));
        T = 2*pi/w; n = floor((R.t(end)-5)/T); ii = R.t >= R.t(end) - n*T;    % last n whole periods
        Rw(2,j) = rms(sd(ii))/rms(sg(ii)); W(j) = w;
        fprintf('%6s %10.6f %9.5f %9.5f %9.6f %9.6f | %10.6f %10.6f %8d\n', wv{j}, w, Aq, Aq/G(w), Ad, Ad/G(w), Rw(1,j), Rw(2,j), n);
    end
    fprintf('  ratio 1.36/0.314: R_dyn 25 s window %.4f ; whole periods %.4f ; (w ratio)^2 x filter %.4f\n', ...
        Rw(1,5)/Rw(1,1), Rw(2,5)/Rw(2,1), (W(5)/W(1))^2 * (G(W(5))/G(W(1))));
end
fprintf('DONE 112\n');
