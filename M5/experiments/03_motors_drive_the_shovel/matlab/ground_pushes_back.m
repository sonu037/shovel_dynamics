function [Fx, Fy, Mz, ahead, above] = ground_pushes_back(t, motion, settings)
%GROUND_PUSHES_BACK  Force of the ground on the tooth: against the motion of the tooth, and nearly independent of its speed.
%   motion   handle angle [rad], its rate, crowd position [m], its rate
%   Fx, Fy   force in the world frame [N];  ahead, above   tooth relative to the bail [m]
%   Mz       moment about the bail that makes (force at the bail + Mz) equal to the force at the tooth [N m]
%   settings.ground_strength   strength of the ground over 48 s [N], evenly spaced, straight lines between the points
%   settings.yield_speed       speed of the tooth at which the ground gives 71 % of its strength [m/s]
%   Same formulas as in rate() of ../design/motor_driven_shovel.py. The run script puts this text into the load block, in memory only.
    S = settings;                         % numbers of this run
    x = min(max(t/S.ramp_time, 0), 1);
    a = x^3*(10 - 15*x + 6*x^2);
    n = numel(S.ground_strength);
    p = mod(t*S.base_speed/(2*pi), 1)*n;  % place in the table, 0 to n
    i = min(floor(p), n - 1); u = p - i;
    strength = a*(S.ground_strength(i + 1)*(1 - u) + S.ground_strength(mod(i + 1, n) + 1)*u);
    q3 = motion(1); w = motion(2);
    ahead = S.tip_ahead; above = S.tip_height - S.bail_height;
    along = motion(4) - w*S.tip_height;                         % speed of the tooth along the handle and across it
    across = w*(motion(3) + S.bail_along + S.tip_ahead);
    f = strength/sqrt(along^2 + across^2 + S.yield_speed^2);
    F_along = -f*along; F_perp = -f*across;
    Fx = F_along*cos(q3) - F_perp*sin(q3);
    Fy = F_along*sin(q3) + F_perp*cos(q3);
    Mz = ahead*F_perp - above*F_along;
end
