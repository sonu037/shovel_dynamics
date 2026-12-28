function [rates, force, report] = motor_and_drive(asked, felt, x, N, loss)
%MOTOR_AND_DRIVE  One drive of the shovel: speed control with a torque limit, the motor with its magnetic field, and the losses of the gear.
%   asked   travel and speed that the operator wants [m, m/s];  felt   travel and speed of the drive [m, m/s]
%   x       states: sum of the speed control [N]; true rotor field (two parts); field that the drive believes in (as currents, share of the rated one)
%   N       numbers of this drive: rated force [N], rated speed [m/s], field current, torque current, rate of the rotor field [1/s], true rotor resistance / the
%           one the drive uses, torque limit / rated torque, share of the straight part of the field curve, force at the start [N], mass that is moved [kg],
%           largest speed that is asked for [m/s]
%   loss    share of the force that the gear loses
%   rates   of the states;  force   after the losses [N]
%   report  force of the motor [N], force after losses [N], torque aimed at (share of the rated one), the states, both parts of the current, slip
%   Same formulas as control() and motor() in ../design/motor_driven_shovel.py, written again for MATLAB. Used by the model and by check_functions.m.
    control = 6; follow = 1; base = 2*pi*25.4;               % speed control [rad/s], correction of a lag [1/s], rated frequency [rad/s]
    FN = N(1); vN = N(2); im = N(3); iq0 = N(4); a = N(5); hot = N(6); limit = N(7); share = N(8); start = N(9); mass = N(10); fastest = N(11);
    v = felt(2);
    want = min(max(asked(2) + follow*(asked(1) - felt(1)), -fastest), fastest);

    % speed control: the torque has a limit, and above the rated speed the power has it; the sum is held back at the limit
    u0 = (start + mass*control*(want - v) + x(1))/FN;
    top = limit*min(1, vN/max(abs(v), 1e-9));
    u = min(max(u0, -top), top);
    sum_rate = mass*control^2/4*(want - v) - 4*(u0 - u)*FN;

    % motor: the drive sets both parts of the current with the field F that it believes in; the true field follows with the true resistance
    rr = x(2); ri = x(3); F = x(4); w = v/vN;
    wish = im*min(1, 1/max(abs(w), 1e-9));
    id = min(max(im*iron(wish/im, share) + 2*(wish - F), 0.02), 1.2);
    iq = u*im*iq0/F;
    slip = iq/F;
    size_ = sqrt(rr^2 + ri^2);
    k = iron(size_/im, share)*im/max(size_, 1e-9);
    rr_rate = a*(hot*(id - rr*k) + slip*ri);
    ri_rate = a*(hot*(iq - ri*k) - slip*rr);
    F_rate = a*(id - im*iron(F/im, share));
    motor_force = (rr*iq - ri*id)/(im*iq0)*FN;

    force = motor_force - loss*abs(motor_force)*tanh(v/1e-3);
    rates = [sum_rate; rr_rate; ri_rate; F_rate];
    report = [motor_force; force; u; x(1); rr; ri; F; id; iq; a/base*slip];
end

function y = iron(f, share)
% Current that is needed for a field f (share of the rated field). share = 1: a straight line.
    y = f*(share + (1 - share)*f^3);
end
