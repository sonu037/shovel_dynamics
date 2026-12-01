"""
c1_handle.py - Parametric B-Rep Solid Generator for Bucyrus 495HR Dipper Handle (Machine C1)
IIT Kharagpur Research Project
Strict Machine C1 Isolation: Reads all dimensions from params/shovel_c1_params.json
"""

import json
import math
import os
import sys
import build123d as bd
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
import numpy as np

# Load Authoritative Parameters
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
WORKSPACE_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
PARAMS_FILE = os.path.join(WORKSPACE_ROOT, "params", "shovel_c1_params.json")

if not os.path.exists(PARAMS_FILE):
    raise FileNotFoundError(f"Parameters file not found at: {PARAMS_FILE}")

with open(PARAMS_FILE, "r") as f:
    params = json.load(f)

p_h = params["dipper_handle"]
D = p_h["outer_diameter_mm"]["val"]             # 863.6 mm [V]
t = p_h["wall_thickness_nominal_mm"]["val"]     # 76.2 mm [V]
d = p_h["inner_diameter_mm"]["val"]             # 711.2 mm [D]
L_eff = p_h["effective_length_mm"]["val"]       # 10900.0 mm [V]
L_tot = p_h["overall_length_mm"]["val"]         # 14300.0 mm [V]
rho = p_h["steel_density_kg_m3"]["val"]         # 7850.0 kg/m^3 [D]
target_mass = p_h["tube_mass_target_kg"]["val"] # 21160.0 kg [D]
oem_mass = p_h["weldment_mass_oem_kg"]["val"]   # 21278.0 kg [V]

pin_dia = p_h["front_clevis_pin_dia_mm"]["val"] # 220.0 mm [EST]
clevis_w = p_h["front_clevis_width_mm"]["val"]  # 950.0 mm [EST]
collar_OD = p_h["rear_collar_outer_dia_mm"]["val"] # 1100.0 mm [EST]
collar_L = p_h["rear_collar_length_mm"]["val"]   # 600.0 mm [EST]

print(f"=== PHASE 1: GENERATING DIPPER HANDLE (MACHINE C1) ===")
print(f"Outer Diameter: {D} mm, Wall: {t} mm, Inner Diameter: {d} mm, Total Length: {L_tot} mm")

# 1. Base Tubular Handle Solid
# Handle longitudinal axis along X: x in [0, L_tot]
# Cylinder along X axis
outer_cyl = bd.Cylinder(radius=D/2.0, height=L_tot)
# Cylinder is created along Z by default; rotate to X axis
outer_cyl = outer_cyl.rotate(bd.Axis.Y, 90)
# Translate so rear is at x=0, front at x=L_tot
outer_cyl = outer_cyl.translate((L_tot/2.0, 0, 0))

inner_cyl = bd.Cylinder(radius=d/2.0, height=L_tot + 20.0)
inner_cyl = inner_cyl.rotate(bd.Axis.Y, 90)
inner_cyl = inner_cyl.translate((L_tot/2.0, 0, 0))

base_tube = outer_cyl - inner_cyl

# Solid Validity Check on Base Tube
assert base_tube.is_valid, "ERROR: Base tube is not a valid solid!"

# Calculate Section Properties and Mass of Base Tube
vol_mm3 = base_tube.volume
vol_m3 = vol_mm3 / 1e9
base_tube_mass_kg = vol_m3 * rho

A_analytical = math.pi / 4.0 * ((D/1000.0)**2 - (d/1000.0)**2)
I_analytical = math.pi / 64.0 * ((D/1000.0)**4 - (d/1000.0)**4)
Z_analytical = I_analytical / (D / 2000.0)
J_analytical = 2.0 * I_analytical

delta_mass_target = (base_tube_mass_kg - target_mass) / target_mass
delta_mass_oem = (base_tube_mass_kg - oem_mass) / oem_mass

print(f"Base Tube Volume: {vol_m3:.6f} m^3")
print(f"Base Tube Mass: {base_tube_mass_kg:.2f} kg (Target: {target_mass:.1f} kg, Delta: {delta_mass_target*100:+.3f}%)")
print(f"Base Tube vs OEM Weldment: {delta_mass_oem*100:+.2f}% (OEM Target: {oem_mass} kg)")
print(f"Cross-section Area A: {A_analytical:.6f} m^2 (Ledger: {p_h['cross_section_area_m2']['val']:.6f} m^2)")
print(f"Second Moment I: {I_analytical:.8f} m^4 (Ledger: {p_h['second_moment_of_area_m4']['val']:.8f} m^4)")
print(f"Section Modulus Z: {Z_analytical:.8f} m^3 (Ledger: {p_h['section_modulus_m3']['val']:.8f} m^3)")

# Gate G1 Evaluation
gate_g1_mass_pass = abs(delta_mass_target) <= 0.005 # within +/-0.5%
gate_g1_A_pass = abs(A_analytical - p_h['cross_section_area_m2']['val']) / p_h['cross_section_area_m2']['val'] < 1e-5
gate_g1_I_pass = abs(I_analytical - p_h['second_moment_of_area_m4']['val']) / p_h['second_moment_of_area_m4']['val'] < 1e-5
gate_g1_Z_pass = abs(Z_analytical - p_h['section_modulus_m3']['val']) / p_h['section_modulus_m3']['val'] < 1e-5

print("\n--- Gate G1 Status ---")
print(f"G1.1 Base Tube Mass Gate: {'PASS' if gate_g1_mass_pass else 'FAIL'} (|delta| = {abs(delta_mass_target)*100:.3f}% <= 0.5%)")
print(f"G1.2 Area A Gate: {'PASS' if gate_g1_A_pass else 'FAIL'}")
print(f"G1.3 Second Moment I Gate: {'PASS' if gate_g1_I_pass else 'FAIL'}")
print(f"G1.4 Section Modulus Z Gate: {'PASS' if gate_g1_Z_pass else 'FAIL'}")
assert gate_g1_mass_pass and gate_g1_A_pass and gate_g1_I_pass and gate_g1_Z_pass, "ERROR: Gate G1 FAILED!"

# 2. Add Front Dipper-Pin Clevis Lugs and Rear Collar to form complete handle assembly
# Front Lugs: At x = [L_tot - 400, L_tot + 400]
lug_length = 600.0
lug_height = 600.0
lug_thick = 80.0
lug_y_offset = clevis_w / 2.0 - lug_thick / 2.0

# Left and Right Lugs
lug_left = bd.Box(lug_length, lug_thick, lug_height)
lug_left = lug_left.translate((L_tot - lug_length/2.0 + 200.0, lug_y_offset, 0))
lug_right = bd.Box(lug_length, lug_thick, lug_height)
lug_right = lug_right.translate((L_tot - lug_length/2.0 + 200.0, -lug_y_offset, 0))

# Clevis pin hole through both lugs at x = L_tot
pin_cyl = bd.Cylinder(radius=pin_dia/2.0, height=clevis_w + 100.0)
pin_cyl = pin_cyl.rotate(bd.Axis.X, 90)
pin_cyl = pin_cyl.translate((L_tot, 0, 0))

lugs = (lug_left + lug_right) - pin_cyl

# Rear Collar: At x = [0, collar_L]
rear_collar_outer = bd.Cylinder(radius=collar_OD/2.0, height=collar_L)
rear_collar_outer = rear_collar_outer.rotate(bd.Axis.Y, 90)
rear_collar_outer = rear_collar_outer.translate((collar_L/2.0, 0, 0))

rear_collar_inner = bd.Cylinder(radius=D/2.0, height=collar_L + 10.0)
rear_collar_inner = rear_collar_inner.rotate(bd.Axis.Y, 90)
rear_collar_inner = rear_collar_inner.translate((collar_L/2.0, 0, 0))

rear_collar = rear_collar_outer - rear_collar_inner

# Complete Handle Solid
c1_handle = base_tube + lugs + rear_collar
assert c1_handle.is_valid, "ERROR: Complete c1_handle solid is not valid!"

# Compute Final Handle Properties
total_vol_m3 = c1_handle.volume / 1e9
total_mass_kg = total_vol_m3 * rho
cg_mm = c1_handle.center()
cg_m = [c / 1000.0 for c in (cg_mm.X, cg_mm.Y, cg_mm.Z)]

# Inertia tensor about CG (approximate from bounding geometry & section)
# Ixx = J_tube * L * rho = rho * J * L
# Iyy = Izz = rho * (I * L + A * L^3 / 12)
Ixx = rho * (math.pi/32.0 * ((D/1000.0)**4 - (d/1000.0)**4)) * (L_tot/1000.0)
Iyy = rho * (I_analytical * (L_tot/1000.0) + A_analytical * (L_tot/1000.0)**3 / 12.0)
Izz = Iyy

print(f"\nComplete Handle Solid Volume: {total_vol_m3:.4f} m^3")
print(f"Complete Handle Total Mass: {total_mass_kg:.1f} kg")
print(f"Center of Mass (m): X={cg_m[0]:.3f}, Y={cg_m[1]:.3f}, Z={cg_m[2]:.3f}")
print(f"Principal Inertia about CG (kg*m^2): Ixx={Ixx:.1f}, Iyy={Iyy:.1f}, Izz={Izz:.1f}")

# 3. Export STEP Files
step_path_parts = os.path.join(WORKSPACE_ROOT, "parts", "c1_handle.step")
step_path_simscape = os.path.join(WORKSPACE_ROOT, "step_simscape", "c1_handle.step")

bd.export_step(c1_handle, step_path_parts)
bd.export_step(c1_handle, step_path_simscape)
print(f"Exported STEP to: {step_path_parts} ({os.path.getsize(step_path_parts)} bytes)")
print(f"Exported STEP to: {step_path_simscape} ({os.path.getsize(step_path_simscape)} bytes)")

# 4. Generate Multi-View Visual Renders (Isometric + Orthographic)
print("Rendering multi-view visualization...")
fig = plt.figure(figsize=(16, 10))

# Subplot 1: Isometric 3D View
ax1 = fig.add_subplot(2, 2, 1, projection='3d')
# Subsample mesh for fast high-quality rendering
verts, faces = c1_handle.tessellate(tolerance=5.0)
v_np = np.array([[v.X/1000.0, v.Y/1000.0, v.Z/1000.0] for v in verts])
# Take a representative subset of faces for clean wireframe/surface
# Subsample faces for clean 3D render
triangle_verts = [[v_np[i] for i in face] for face in faces[::5]]
poly_coll = Poly3DCollection(triangle_verts, alpha=0.7, edgecolor='navy', facecolor='steelblue', linewidths=0.2)
ax1.add_collection3d(poly_coll)
ax1.set_xlim([0, 15.0])
ax1.set_ylim([-2.0, 2.0])
ax1.set_zlim([-2.0, 2.0])
ax1.set_xlabel('X (m)')
ax1.set_ylabel('Y (m)')
ax1.set_zlabel('Z (m)')
ax1.set_title('Isometric View - Bucyrus 495HR Dipper Handle (L=14.3 m, D=0.864 m)')
ax1.view_init(elev=25, azim=-60)

# Subplot 2: Side Elevation (X-Z plane)
ax2 = fig.add_subplot(2, 2, 2)
# Draw outline of tube and features
ax2.plot([0, L_tot/1000.0, L_tot/1000.0, 0, 0], 
         [D/2000.0, D/2000.0, -D/2000.0, -D/2000.0, D/2000.0], 'b-', lw=2, label='Outer Tube Ø863.6 mm')
ax2.plot([0, L_tot/1000.0, L_tot/1000.0, 0, 0], 
         [d/2000.0, d/2000.0, -d/2000.0, -d/2000.0, d/2000.0], 'b--', lw=1, label='Bore Ø711.2 mm (t=76.2 mm)')
# Rear collar
ax2.plot([0, collar_L/1000.0, collar_L/1000.0, 0, 0], 
         [collar_OD/2000.0, collar_OD/2000.0, -collar_OD/2000.0, -collar_OD/2000.0, collar_OD/2000.0], 'darkorange', lw=2, label='Rear Stop Collar Ø1100 mm')
# Front clevis pin
ax2.plot([L_tot/1000.0], [0], 'ro', markersize=8, label=f'Dipper Pin Ø{pin_dia} mm')
ax2.set_xlabel('X (m)')
ax2.set_ylabel('Z (m)')
ax2.set_title('Side Elevation (X-Z)')
ax2.set_aspect('equal')
ax2.grid(True, linestyle=':')
ax2.legend(loc='upper right')

# Subplot 3: Plan View (X-Y plane)
ax3 = fig.add_subplot(2, 2, 3)
ax3.plot([0, L_tot/1000.0, L_tot/1000.0, 0, 0], 
         [D/2000.0, D/2000.0, -D/2000.0, -D/2000.0, D/2000.0], 'b-', lw=2)
# Clevis lugs
ax3.plot([L_tot/1000.0 - 0.1, L_tot/1000.0 + 0.3, L_tot/1000.0 + 0.3, L_tot/1000.0 - 0.1, L_tot/1000.0 - 0.1],
         [clevis_w/2000.0, clevis_w/2000.0, (clevis_w/2.0 - lug_thick)/1000.0, (clevis_w/2.0 - lug_thick)/1000.0, clevis_w/2000.0], 'g-', lw=2, label=f'Front Clevis Lugs (Span {clevis_w} mm)')
ax3.plot([L_tot/1000.0 - 0.1, L_tot/1000.0 + 0.3, L_tot/1000.0 + 0.3, L_tot/1000.0 - 0.1, L_tot/1000.0 - 0.1],
         [-clevis_w/2000.0, -clevis_w/2000.0, -(clevis_w/2.0 - lug_thick)/1000.0, -(clevis_w/2.0 - lug_thick)/1000.0, -clevis_w/2000.0], 'g-', lw=2)
ax3.set_xlabel('X (m)')
ax3.set_ylabel('Y (m)')
ax3.set_title('Top Plan View (X-Y)')
ax3.set_aspect('equal')
ax3.grid(True, linestyle=':')
ax3.legend(loc='upper right')

# Subplot 4: Cross-Section View (Y-Z plane)
ax4 = fig.add_subplot(2, 2, 4)
theta = np.linspace(0, 2*np.pi, 200)
ax4.plot(D/2000.0 * np.cos(theta), D/2000.0 * np.sin(theta), 'b-', lw=2.5, label=f'OD = {D} mm (34 in)')
ax4.plot(d/2000.0 * np.cos(theta), d/2000.0 * np.sin(theta), 'r--', lw=2.0, label=f'ID = {d} mm (wall = {t} mm)')
ax4.fill_between(D/2000.0 * np.cos(theta), D/2000.0 * np.sin(theta), color='lightsteelblue', alpha=0.5)
ax4.fill_between(d/2000.0 * np.cos(theta), d/2000.0 * np.sin(theta), color='white')
ax4.set_xlabel('Y (m)')
ax4.set_ylabel('Z (m)')
ax4.set_title(f'Cross-Section: A={A_analytical:.4f} m², I={I_analytical:.6f} m⁴, Z={Z_analytical:.5f} m³')
ax4.set_aspect('equal')
ax4.grid(True, linestyle=':')
ax4.legend(loc='upper right')

plt.tight_layout()
render_path = os.path.join(WORKSPACE_ROOT, "verification", "handle_views.png")
plt.savefig(render_path, dpi=300)
plt.close()
print(f"Saved handle multi-view render to: {render_path}")

print("=== PHASE 1 COMPLETE: GATE G1 PASSED ===")
