function [current, torque] = motor_current_and_torque(field, values)
% Induction motor in the frame of the standing coils. field: [stator 1; stator 2; rotor 1; rotor 2].
% current: stator current, share of the rated peak; its first part is the current of cable 1. torque: share of the rated torque.
Ls = values(1); Lm = values(2); rated_torque = values(4);
current = (Ls*field(1:2) - Lm*field(3:4))/(Ls^2 - Lm^2);
torque  = Lm/Ls*(field(3)*current(2) - field(4)*current(1))/rated_torque;
end
