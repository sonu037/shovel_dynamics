function [tangent_length, sheave_angle, ex, ey, travel_per_q3, travel_per_d4] = rope_geometry(q3, d4, S)
%ROPE_GEOMETRY  Where the hoist rope leaves the boom-point sheave, by hand formula.
%   q3  handle angle from horizontal, anticlockwise [rad];  d4  crowd position [m]
%   S   settings struct of rope_rack_case_settings.m
%   tangent_length  free rope from the bail to the sheave [m]
%   sheave_angle    angle of the tangent point on the sheave [rad]
%   ex, ey          unit vector from the bail to the tangent point (direction of the rope pull)
%   travel_per_q3, travel_per_d4   rope wound in per rad of q3 and per m of d4 (rope that does not stretch)
%   Rope wound in, up to a constant: sheave_radius*sheave_angle - tangent_length.
%   Same formulas as rope() in M2/experiments/09_rope_rack_plant/design/rope_rack_shovel_model.py.
    s  = d4 + S.bail_along;
    bx = s.*cos(q3) - S.bail_height*sin(q3);
    by = s.*sin(q3) + S.bail_height*cos(q3);
    cx = bx - S.sheave_x;
    cy = by - S.sheave_y;
    tangent_length = sqrt(cx.^2 + cy.^2 - S.sheave_radius^2);
    sheave_angle   = atan2(cy, cx) + atan2(tangent_length, S.sheave_radius);
    ex = -sin(sheave_angle);
    ey =  cos(sheave_angle);
    e_along  =  ex.*cos(q3) + ey.*sin(q3);
    e_normal = -ex.*sin(q3) + ey.*cos(q3);
    travel_per_q3 = s.*e_normal - S.bail_height*e_along;
    travel_per_d4 = e_along;
end
