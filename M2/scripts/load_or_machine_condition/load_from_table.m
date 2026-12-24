function [Fx, Fy, Mz, ahead, above] = load_from_table(t, q3, settings)
%LOAD_FROM_TABLE  Force on the dipper read from a table over one period of 48 s, and the moment that moves it to the bail.
%   Fx, Fy   force in the world frame [N];  ahead, above   contact point relative to the bail [m]
%   Mz       moment about the bail that makes (force at the bail + Mz) equal to the force at the contact [N m]
%   settings.load_kind     0 none, 3 table;  settings.contact_kind  0 bail, 1 tooth tip
%   settings.load_table    two columns, Fx and Fy [N], evenly spaced over one period, first row at t = 0
%   Between the points a smooth curve is used (cubic, Catmull-Rom), as in from_table() of
%   M2/experiments/11_load_or_machine_condition/design/condition_model.py. The smooth start and the moment are those of
%   the audited function load_at_contact_point.m. The run script puts this text into the load block, in memory only.
    S = settings;                         % numbers of this run
    x = min(max(t/S.ramp_time, 0), 1);
    a = x^3*(10 - 15*x + 6*x^2);
    Fx = 0; Fy = 0;
    if S.load_kind == 3
        n = size(S.load_table, 1);
        p = mod(t*S.base_speed/(2*pi), 1)*n;     % place in the table, 0 to n
        i = floor(p); u = p - i;
        k = mod([i-1 i i+1 i+2], n) + 1;
        w = [-u + 2*u^2 - u^3, 2 - 5*u^2 + 3*u^3, u + 4*u^2 - 3*u^3, -u^2 + u^3]/2;
        Fx = a*(w(1)*S.load_table(k(1),1) + w(2)*S.load_table(k(2),1) + w(3)*S.load_table(k(3),1) + w(4)*S.load_table(k(4),1));
        Fy = a*(w(1)*S.load_table(k(1),2) + w(2)*S.load_table(k(2),2) + w(3)*S.load_table(k(3),2) + w(4)*S.load_table(k(4),2));
    end
    ahead = 0; above = 0;
    if S.contact_kind == 1
        ahead = S.tip_ahead;
        above = S.tip_height - S.bail_height;
    end
    F_along =  Fx*cos(q3) + Fy*sin(q3);
    F_perp  = -Fx*sin(q3) + Fy*cos(q3);
    Mz = ahead*F_perp - above*F_along;
end
