# The October recordings, looked at only (plan, section 3): do the level of the current and the highest frequency fit the model? No force is read.
#   python look_at_october_recordings.py
# The recorded values are typed from the report on the Raspberry Pi recordings: hoist motor, 9 October 2026, 11:37 to 11:43, 294 s, one cable of one
# phase, amperes as stored (a factor of about 1.23 is missing; it cancels in the shares below). "Lowest" is the 5 % point of each 5 Hz step.
import numpy as np
HZ, LOWEST = np.arange(7.5, 35, 5), np.array([153, 155, 148, 145, 115, 67.]); HEAVY, TOP, RATED = 400.0, 38.5, 25.4      # A stored in heavy pulls; Hz under heavy pull; nameplate
level = LOWEST[:4].mean(); print(f'Level: the lowest current below {RATED} Hz is {level:.0f} A, {level/HEAVY:.2f} of the current in heavy pulls ({HEAVY:.0f} A). The model draws 0.30 to 0.50 of the rated current.')
print('Lowest current as a share of its level at slow turning')
for f, i in zip(HZ, LOWEST):
    print(f'  {f - 2.5:4.0f} to {f + 2.5:2.0f} Hz   recorded {i/level:.2f}   model {min(1, RATED/f):.2f}')
print(f'Highest frequency in heavy pulls: {TOP} Hz, {TOP/RATED:.2f} of the rated one. Largest hoist speed: random shovels 1.58, the four Simulink runs 0.96 of the rated one.')
