function [Fx, Fy, Mz, ahead, above] = load_with_sudden_changes(t, q3, settings)
%LOAD_WITH_SUDDEN_CHANGES  The load of the audited model with six sudden changes added (test_plan.md, section 4).
%   Copy of M2/scripts/rope_rack_shovel/load_at_contact_point.m. New are only the lines marked NEW.
%   settings.sudden_change_size [N] acts in -x and in -y. With 0 the load is the one of the audited model.
%   run_sudden_changes.m puts this text into the block 'Load at contact point' in memory. The model file stays unchanged.
    S = settings;                         % numbers of this run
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
    starts = [26 34 42 50 58 66];         % NEW: start of each change [s]
    edges  = [0.05 0.5 0.05 0.5 0.05 0.5];% NEW: rise and fall time [s]
    hold_time = 2;                        % NEW: time at full size [s]
    share = 0;                            % NEW
    for k = 1:6                           % NEW: half cosine up, hold, half cosine down
        up   = min(max((t - starts(k))/edges(k), 0), 1);
        down = min(max((t - starts(k) - edges(k) - hold_time)/edges(k), 0), 1);
        share = share + 0.5*(1 - cos(pi*up)) - 0.5*(1 - cos(pi*down));
    end
    Fx = Fx - S.sudden_change_size*share; % NEW
    Fy = Fy - S.sudden_change_size*share; % NEW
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
