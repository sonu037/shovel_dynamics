function [Fx, Fy, Mz, ahead, above] = load_at_contact_point(t, q3, settings)
%LOAD_AT_CONTACT_POINT  External force on the dipper, and the moment that moves it to the bail.
%   Fx, Fy   force in the world frame [N]
%   ahead, above   contact point relative to the bail, along the handle and normal to it [m]
%   Mz       moment about the bail that makes (force at the bail + Mz) equal to the force at the contact [N m]
%   S.load_kind     0 none, 1 known weight at the bail, 2 test load in both directions
%   S.contact_kind  0 bail, 1 tooth tip, 2 slides from the tooth tip 1 m back along the handle, every 12 s
%   The builder copies this function into the model.
    S = settings;                         % numbers of this run, from rope_rack_case_settings.m
    x = min(max(t/S.ramp_time, 0), 1);
    a = x^3*(10 - 15*x + 6*x^2);
    w = S.base_speed;
    Fx = 0; Fy = 0;
    if S.load_kind == 1
        Fy = -a*S.known_load_weight;
    elseif S.load_kind == 2
        Fx = a*S.test_load*sin(7*w*t + pi/2);
        Fy = a*S.test_load*sin(5*w*t);
    end
    ahead = 0; above = 0;
    if S.contact_kind >= 1
        ahead = S.tip_ahead;
        above = S.tip_height - S.bail_height;
    end
    if S.contact_kind == 2
        ahead = ahead - S.contact_slide*0.5*(1 - cos(4*w*t));
    end
    F_along =  Fx*cos(q3) + Fy*sin(q3);
    F_perp  = -Fx*sin(q3) + Fy*cos(q3);
    Mz = ahead*F_perp - above*F_along;
end
