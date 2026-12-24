function change = motor_field_change(voltage, speed, current, field, values)
% How fast the magnetic field of the motor changes, per second. speed: rotor speed, share of the rated frequency.
Ls = values(1); Lm = values(2); stator_resistance = values(6); rotor_resistance = values(7); rated = 2*pi*25.4;
rotor_current = (field(3:4) - Lm*current)/Ls;
change = rated*[voltage - stator_resistance*current; ...
                -rotor_resistance*rotor_current + speed*[-field(4); field(3)]];
end
