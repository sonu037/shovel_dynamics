function [change, voltage, torque_value] = drive_control(memory, wanted, current, torque, values)
% Field-oriented drive with a speed sensor. It does not know the true resistances of the motor, only its own values.
% memory: [current control 1; current control 2; assumed rotor field; torque correction; angle of the assumed field].
% wanted: [torque the shovel needs; rotor speed]. torque_value: the torque the drive believes it gives.
Ls = values(1); Lm = values(2); leak = values(3); rated_torque = values(4); im = values(5);
stator_resistance = values(8); rotor_resistance = values(9); rated = 2*pi*25.4; width = 2*pi*50;
need = wanted(1); speed = wanted(2); field = memory(3); c = cos(memory(5)); s = sin(memory(5));
along  =  c*current(1) + s*current(2);                          % current along and across the assumed field
across = -s*current(1) + c*current(2);
full = Lm*im*min(1, 1/max(abs(speed), 1e-9));                   % weaker field above rated speed
want_along  = min(max(full/Lm + 2*(full - field)/Lm, 0.02), 1.2);
want_across = min(max((need + memory(4))*rated_torque/(Lm/Ls*field), -2.5), 2.5);
error_ = [want_along - along; want_across - across];
frequency = speed + rotor_resistance/Ls*Lm*across/field;        % rotor speed plus slip
v = width*leak/rated*error_ + memory(1:2) + frequency*[-leak*across; leak*along + Lm/Ls*field];
voltage = [c*v(1) - s*v(2); s*v(1) + c*v(2)];
torque_value = Lm/Ls*field*across/rated_torque;
change = [width*(stator_resistance + rotor_resistance*(Lm/Ls)^2)*error_; ...
          rated*rotor_resistance/Ls*(Lm*along - field); ...
          5*(need - torque); ...                                % the speed control raises the current until the torque is right
          rated*frequency];
end
