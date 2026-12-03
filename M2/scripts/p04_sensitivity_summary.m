function S = p04_sensitivity_summary(R, omega_traj, window)
%P04_SENSITIVITY_SUMMARY  Load-vs-mass sensitivity statistics for one M2 case.
%
%   S = P04_SENSITIVITY_SUMMARY(R, OMEGA_TRAJ, WINDOW) takes a recover_load
%   result struct R, the trajectory angular frequency OMEGA_TRAJ [rad/s] and
%   WINDOW, either
%     'legacy'   the recover_load trim window, t >= TrimStart (25 s of a 30 s
%                run). This is the window of the 2026-09-04 MS02P04 summaries
%                M2_04_sweep_wide.mat / M2_04_sweep_narrow.mat, whose generator
%                was never committed; this function reproduces them exactly
%                (audit 2026-12-03, job 111 C).
%     'periods'  the last n WHOLE trajectory periods 2*pi/omega_traj that fit
%                after TrimStart. RMS and correlation over a non-integer number
%                of periods depend on where the window cuts the cycle (audit
%                2026-12-03, P04-3).
%
%   Columns (sensitivity_diagnostic.m, M2_nomenclature.md), r = d4 + c:
%     s_load = (d4 + 1.5) cos q3            [m]       external load at the bail
%     s_grav = g r cos q3                   [m^2/s^2] mass error, gravity part
%     s_in   = r^2 q3ddot                   [m^2/s^2] mass error, inertia part
%     s_co   = 2 r d4dot q3dot              [m^2/s^2] mass error, Coriolis part
%     s_full = s_grav + s_in + s_co
%   Horizontal and combined load (saddle row of J'F per unit force, added
%   2026-12-03 when the horizontal force entered M2, MS02P02 rev2):
%     s_loadx  = -(d4 + 1.5) sin q3               [m]  Fx at the bail
%     s_loadxy =  (d4 + 1.5)(cos q3 - sin q3)     [m]  Fx = Fy, same time shape
%   For these the sign of r depends on the direction convention, so the
%   distinguishable fraction is reported as 1 - |r|.
%   Correlations are mean-removed Pearson (the estimator fits an intercept).
%
%   Repository: M2/scripts/p04_sensitivity_summary.m

arguments
    R (1,1) struct
    omega_traj (1,1) double {mustBePositive}
    window (1,:) char {mustBeMember(window, {'legacy','periods'})}
end

t = R.t;
switch window
    case 'legacy'
        i = R.trimIdx;
        nPer = (t(end) - R.opt.TrimStart) * omega_traj / (2*pi);
    case 'periods'
        T = 2*pi / omega_traj;
        nPer = floor((t(end) - R.opt.TrimStart) / T + 1e-9);
        if nPer < 1, error('p04_sensitivity_summary:short', 'Less than one period after trim.'); end
        i = t >= t(end) - nPer*T - 1e-9;
end

x = R.sig; g = R.params.g; c = R.params.c;
q3 = x.q3(i); q3d = x.q3d(i); q3dd = x.q3dd(i); d4 = x.d4(i); d4d = x.d4d(i);
r = d4 + c;
s_load = (d4 + 1.5).*cos(q3);
s_grav = g*r.*cos(q3);
s_in   = r.^2.*q3dd;
s_co   = 2*r.*d4d.*q3d;
s_dyn  = s_in + s_co;
s_full = s_grav + s_dyn;

S = struct();
S.window     = window;
S.nPeriods   = nPer;
S.tStart     = t(find(i,1));
S.nSamples   = nnz(i);
S.d4dot_max  = max(abs(d4d));
S.d4ddot_max = max(abs(x.d4dd(i)));
S.q3dot_max  = max(abs(q3d));
S.q3ddot_max = max(abs(q3dd));
S.R_dyn      = rms(s_dyn)/rms(s_grav);
S.r_L_grav   = corr(s_load, s_grav);
S.r_L_inert  = corr(s_load, s_in);
S.r_L_cor    = corr(s_load, s_co);
S.r_L_full   = corr(s_load, s_full);
S.one_minus_r_full = 1 - S.r_L_full;
S.in_over_co   = rms(s_in)/rms(s_co);
S.in_over_grav = rms(s_in)/rms(s_grav);
S.co_over_grav = rms(s_co)/rms(s_grav);

s_loadx  = -(d4 + 1.5).*sin(q3);
s_loadxy =  (d4 + 1.5).*(cos(q3) - sin(q3));
S.rx_grav  = corr(s_loadx, s_grav);   S.rx_inert = corr(s_loadx, s_in);
S.rx_cor   = corr(s_loadx, s_co);     S.rx_full  = corr(s_loadx, s_full);
S.one_minus_abs_rx_full = 1 - abs(S.rx_full);
S.rxy_grav = corr(s_loadxy, s_grav);  S.rxy_full = corr(s_loadxy, s_full);
S.one_minus_abs_rxy_full = 1 - abs(S.rxy_full);
end
