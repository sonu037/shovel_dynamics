"""
generate_drawings.py - 2D Dimensioned Engineering Drawings for Bucyrus 495HR (Machine C1)
IIT Kharagpur Research Project
Generates:
  1. drawings/c1_handle_drawing.pdf / .svg
  2. drawings/c1_shovel_elevation.pdf / .svg
"""

import json
import math
import os
import matplotlib.pyplot as plt
import matplotlib.patches as patches
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
WORKSPACE_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
PARAMS_FILE = os.path.join(WORKSPACE_ROOT, "params", "shovel_c1_params.json")

with open(PARAMS_FILE, "r") as f:
    params = json.load(f)

drawings_dir = os.path.join(WORKSPACE_ROOT, "drawings")
os.makedirs(drawings_dir, exist_ok=True)

# ==============================================================================
# DRAWING 1: DIPPER HANDLE (C1-HDL-001)
# ==============================================================================
print("Generating Drawing 1: Dipper Handle (c1_handle_drawing)...")

fig = plt.figure(figsize=(18, 11), dpi=300)
# Outer drawing border and title block
ax = fig.add_axes([0.05, 0.05, 0.90, 0.90])
ax.set_xlim(-1.5, 16.5)
ax.set_ylim(-4.0, 7.0)
ax.set_aspect('equal')
ax.axis('off')

# Border lines
ax.plot([-1.2, 16.2, 16.2, -1.2, -1.2], [-3.7, -3.7, 6.7, 6.7, -3.7], 'k-', lw=2.5)
ax.plot([-1.1, 16.1, 16.1, -1.1, -1.1], [-3.6, -3.6, 6.6, 6.6, -3.6], 'k-', lw=1.0)

# Title Block at lower right: X in [10.5, 16.1], Y in [-3.6, -1.2]
ax.plot([10.5, 16.1, 16.1, 10.5, 10.5], [-3.6, -3.6, -1.2, -1.2, -3.6], 'k-', lw=1.5)
ax.plot([10.5, 16.1], [-2.0, -2.0], 'k-', lw=1.0)
ax.plot([10.5, 16.1], [-2.8, -2.8], 'k-', lw=1.0)
ax.plot([13.3, 13.3], [-3.6, -1.2], 'k-', lw=1.0)

ax.text(13.3, -1.6, "IIT KHARAGPUR - MINING & MECH ENG", fontsize=11, fontweight='bold', ha='center', va='center')
ax.text(13.3, -2.4, "BUCYRUS 495HR (MACHINE C1) - DIPPER HANDLE", fontsize=10, fontweight='bold', ha='center', va='center')
ax.text(11.9, -3.2, "DWG NO: C1-HDL-001\nREV: 3 (2026-11-25)", fontsize=8, ha='center', va='center')
ax.text(14.7, -3.2, "SCALE: 1:50 / 1:20\nSTATUS: VERIFIED [V]", fontsize=8, ha='center', va='center')

# General Notes Block at lower left:
ax.text(-0.8, -1.5, "GENERAL ENGINEERING NOTES:\n"
                    "1. STRICT MACHINE C1 ISOLATION (BUCYRUS 495HR ONLY).\n"
                    "2. MATERIAL: HIGH-STRENGTH STRUCTURAL STEEL WELDMENT (ρ = 7850 kg/m³).\n"
                    "3. BASE TUBE: OD 863.6 mm (34 in), WALL 76.2 mm (3 in), ID 711.2 mm (28 in) [V, B1 1-40].\n"
                    "4. TOTAL LENGTH L_tot = 14,300 mm, EFFECTIVE LENGTH L_eff = 10,900 mm [V, B1 1-41].\n"
                    "5. MASS: BASE TUBE 21,160 kg (-0.56% vs OEM WELDMENT 21,278 kg) [V/D].\n"
                    "6. SECTION: A = 0.18850 m², I = 0.014745 m⁴, Z = 0.034148 m³, J = 0.029490 m⁴ [D].\n"
                    "7. FRONT PIN BORE: Ø 220 mm FOR DUAL DIPPER CONNECTION [EST].\n"
                    "8. REAR COLLAR: Ø 1100 mm STOP / ROPE ANCHOR COLLAR [EST].",
        fontsize=8.5, fontfamily='monospace', va='top')

# Elevation View of Handle: Y centered at Y = 3.0
y_elev = 3.0
L_tot_m = 14.3
D_m = 0.8636
d_m = 0.7112
L_eff_m = 10.9
x_saddle_m = L_tot_m - L_eff_m # 3.4 m

# Outer tube
ax.plot([0, L_tot_m, L_tot_m, 0, 0], [y_elev - D_m/2, y_elev - D_m/2, y_elev + D_m/2, y_elev + D_m/2, y_elev - D_m/2], 'k-', lw=2)
# Inner bore (hidden lines)
ax.plot([0, L_tot_m], [y_elev - d_m/2, y_elev - d_m/2], 'k--', lw=1)
ax.plot([0, L_tot_m], [y_elev + d_m/2, y_elev + d_m/2], 'k--', lw=1)
# Centerline
ax.plot([-0.5, L_tot_m + 0.8], [y_elev, y_elev], 'k-.', lw=0.8)

# Rear Collar: X in [0, 0.6], OD 1.1 m
collar_OD_m = 1.100
ax.plot([0, 0.6, 0.6, 0, 0], [y_elev - collar_OD_m/2, y_elev - collar_OD_m/2, y_elev + collar_OD_m/2, y_elev + collar_OD_m/2, y_elev - collar_OD_m/2], 'k-', lw=1.8)

# Front Clevis Lugs: X in [L_tot_m - 0.2, L_tot_m + 0.4]
ax.plot([L_tot_m - 0.2, L_tot_m + 0.4, L_tot_m + 0.4, L_tot_m - 0.2, L_tot_m - 0.2],
        [y_elev - 0.4, y_elev - 0.4, y_elev + 0.4, y_elev + 0.4, y_elev - 0.4], 'k-', lw=1.8)
# Clevis pin circle at x = L_tot_m
theta_pin = np.linspace(0, 2*np.pi, 50)
ax.plot(L_tot_m + 0.11*np.cos(theta_pin), y_elev + 0.11*np.sin(theta_pin), 'k-', lw=1.5)

# Dimension Lines:
def draw_dim_h(x1, x2, y_line, text):
    ax.annotate('', xy=(x1, y_line), xytext=(x2, y_line), arrowprops=dict(arrowstyle='<->', color='k', lw=1))
    ax.plot([x1, x1], [y_elev, y_line + (0.2 if y_line > y_elev else -0.2)], 'k:', lw=0.7)
    ax.plot([x2, x2], [y_elev, y_line + (0.2 if y_line > y_elev else -0.2)], 'k:', lw=0.7)
    ax.text((x1 + x2)/2, y_line + 0.15, text, ha='center', va='bottom', fontsize=9, fontweight='bold')

def draw_dim_v(x_line, y1, y2, text):
    ax.annotate('', xy=(x_line, y1), xytext=(x_line, y2), arrowprops=dict(arrowstyle='<->', color='k', lw=1))
    ax.plot([0, x_line - 0.2], [y1, y1], 'k:', lw=0.7)
    ax.plot([0, x_line - 0.2], [y2, y2], 'k:', lw=0.7)
    ax.text(x_line - 0.15, (y1 + y2)/2, text, ha='right', va='center', fontsize=9, fontweight='bold', rotation=90)

# Total length 14,300 mm
draw_dim_h(0, L_tot_m, y_elev + 1.8, "OVERALL LENGTH L_tot = 14,300 mm [V]")
# Effective length 10,900 mm
draw_dim_h(x_saddle_m, L_tot_m, y_elev + 1.0, "EFFECTIVE LENGTH L_eff = 10,900 mm [V]")
# Rear overhang 3,400 mm
draw_dim_h(0, x_saddle_m, y_elev + 1.0, "3,400 mm [D]")
# Collar length 600 mm
draw_dim_h(0, 0.6, y_elev - 1.2, "600 mm")

# Diameters
draw_dim_v(-0.6, y_elev - D_m/2, y_elev + D_m/2, "OD Ø 863.6 mm [V]")
draw_dim_v(-1.0, y_elev - collar_OD_m/2, y_elev + collar_OD_m/2, "COLLAR Ø 1100 mm [EST]")

# Shipper shaft station marker:
ax.plot([x_saddle_m, x_saddle_m], [y_elev - 1.5, y_elev + 1.5], 'r--', lw=1.2)
ax.text(x_saddle_m, y_elev - 1.7, "SHIPPER SHAFT AXIS\n(CROWD MID-STROKE)", ha='center', va='top', color='darkred', fontsize=8, fontweight='bold')

# Detail Section A-A: Placed at X = 7.0, Y = -1.2
x_sec = 6.5
y_sec = -1.5
r_out = D_m / 2.0 * 2.0 # Scaled for visibility
r_in = d_m / 2.0 * 2.0

theta = np.linspace(0, 2*np.pi, 200)
ax.plot(x_sec + r_out*np.cos(theta), y_sec + r_out*np.sin(theta), 'k-', lw=2)
ax.plot(x_sec + r_in*np.cos(theta), y_sec + r_in*np.sin(theta), 'k-', lw=1.5)

# Hatching between inner and outer
patch = patches.Wedge((x_sec, y_sec), r_out, 0, 360, width=(r_out - r_in), facecolor='lightgray', hatch='///', edgecolor='k', lw=1)
ax.add_patch(patch)

# Section Centerlines
ax.plot([x_sec - r_out - 0.3, x_sec + r_out + 0.3], [y_sec, y_sec], 'k-.', lw=0.8)
ax.plot([x_sec, x_sec], [y_sec - r_out - 0.3, y_sec + r_out + 0.3], 'k-.', lw=0.8)

ax.text(x_sec, y_sec - r_out - 0.5, "SECTION A-A (SCALE 1:20)", ha='center', va='top', fontsize=10, fontweight='bold')
ax.text(x_sec + r_out + 0.4, y_sec + 0.4, f"OD = 863.6 mm (34 in) [V]\nWALL t = 76.2 mm (3 in) [V]\nID = 711.2 mm (28 in) [D]", fontsize=8.5)

handle_dwg_pdf = os.path.join(drawings_dir, "c1_handle_drawing.pdf")
handle_dwg_svg = os.path.join(drawings_dir, "c1_handle_drawing.svg")
plt.savefig(handle_dwg_pdf, format='pdf')
plt.savefig(handle_dwg_svg, format='svg')
plt.close()
print(f"Saved: {handle_dwg_pdf}")
print(f"Saved: {handle_dwg_svg}")

# ==============================================================================
# DRAWING 2: SHOVEL GENERAL ELEVATION & WORKING RANGES (C1-GA-001)
# ==============================================================================
print("\nGenerating Drawing 2: Shovel Elevation & Working Ranges (c1_shovel_elevation)...")

fig2 = plt.figure(figsize=(20, 14), dpi=300)
ax2 = fig2.add_axes([0.05, 0.05, 0.90, 0.90])
ax2.set_xlim(-14.0, 27.0)
ax2.set_ylim(-5.0, 26.0)
ax2.set_aspect('equal')
ax2.axis('off')

# Outer borders
ax2.plot([-13.5, 26.5, 26.5, -13.5, -13.5], [-4.5, -4.5, 25.5, 25.5, -4.5], 'k-', lw=2.5)
ax2.plot([-13.3, 26.3, 26.3, -13.3, -13.3], [-4.3, -4.3, 25.3, 25.3, -4.3], 'k-', lw=1.0)

# Title Block at lower right:
ax2.plot([17.5, 26.3, 26.3, 17.5, 17.5], [-4.3, -4.3, -1.0, -1.0, -4.3], 'k-', lw=1.5)
ax2.plot([17.5, 26.3], [-2.0, -2.0], 'k-', lw=1.0)
ax2.plot([17.5, 26.3], [-3.1, -3.1], 'k-', lw=1.0)
ax2.plot([21.9, 21.9], [-4.3, -1.0], 'k-', lw=1.0)

ax2.text(21.9, -1.5, "IIT KHARAGPUR - MECHANICAL & MINING", fontsize=11, fontweight='bold', ha='center', va='center')
ax2.text(21.9, -2.5, "BUCYRUS 495HR (MACHINE C1) - GENERAL ELEVATION", fontsize=10, fontweight='bold', ha='center', va='center')
ax2.text(19.7, -3.7, "DWG NO: C1-GA-001\nREV: 3 (2026-11-25)", fontsize=8.5, ha='center', va='center')
ax2.text(24.1, -3.7, "SCALE: 1:100\nSOURCE: [B1] p. 1-41", fontsize=8.5, ha='center', va='center')

# Authoritative Verified Working Ranges Table [B1 1-41]:
ranges_text = (
    "AUTHORITATIVE WORKING RANGES [V, B1 1-41]:\n"
    "----------------------------------------------------\n"
    "A   Dumping height:                    10.60 m\n"
    "A1  Dumping height @ max radius:        8.61 m\n"
    "B   Max dumping radius:                20.34 m\n"
    "C   Max cutting height:                18.10 m\n"
    "D   Max cutting radius:                23.83 m\n"
    "E   Radius of level floor:             17.10 m\n"
    "F   Max depth below ground:             3.20 m\n"
    "G   Clearance height @ boom sheaves:   20.90 m\n"
    "H   Clearance radius @ boom sheaves:   19.02 m\n"
    "I   Revolving frame clearance radius:   9.02 m\n"
    "J   Revolving frame ground clearance:   3.30 m\n"
    "K   Height of A-frame:                 13.51 m\n"
    "N   Operator's eye level:               8.84 m\n"
    "----------------------------------------------------\n"
    "WORKING WEIGHT W/ DIPPER:           1,219,300 kg\n"
    "BALLAST (COUNTERWEIGHT):              318,200 kg\n"
    "BOOM LENGTH @ 45°:                     20.40 m"
)
ax2.text(-12.8, 24.5, ranges_text, fontsize=8.5, fontfamily='monospace', va='top')

# Ground Plane and Swing Axis
ax2.plot([-13.0, 26.0], [0, 0], color='brown', lw=3)
ax2.text(25.5, -0.4, "GROUND LEVEL (Z = 0)", ha='right', fontsize=9, fontweight='bold', color='brown')
ax2.plot([0, 0], [-4.0, 24.0], 'k--', lw=1.2)
ax2.text(0.2, 23.5, "SWING AXIS (X = 0)", fontsize=9, fontweight='bold', color='gray')

# Machine Profile Components:
# Crawler Track
ax2.fill([-5.75, 5.75, 5.75, -5.75], [0, 0, 2.4, 2.4], color='dimgray', alpha=0.9, edgecolor='black', lw=1.5)
ax2.fill([-2.5, 2.5, 2.5, -2.5], [2.4, 2.4, 3.3, 3.3], color='gray', edgecolor='black', lw=1.2)

# Revolving frame deck (J = 3.30 m)
J_val = 3.30
I_val = 9.02
ax2.fill([-I_val, 5.5, 5.5, -I_val], [J_val, J_val, J_val + 1.0, J_val + 1.0], color='steelblue', edgecolor='black', lw=1.5)
# Tail ballast
ax2.fill([-I_val, -I_val + 2.6, -I_val + 2.6, -I_val], [J_val + 1.0, J_val + 1.0, J_val + 4.2, J_val + 4.2], color='darkslategray', edgecolor='black', lw=1.5)
ax2.text(-I_val + 1.3, J_val + 2.6, "BALLAST\n318.2 t", color='white', ha='center', va='center', fontsize=8, fontweight='bold')

# Machinery house
ax2.fill([-I_val + 2.6, 3.5, 3.5, -I_val + 2.6], [J_val + 1.0, J_val + 1.0, J_val + 5.5, J_val + 5.5], color='lightsteelblue', edgecolor='black', lw=1.2)

# Operator cab (Eye level N = 8.84 m)
N_val = 8.84
ax2.fill([2.2, 4.4, 4.4, 2.2], [6.5, 6.5, 9.8, 9.8], color='lightblue', edgecolor='black', lw=1.2)
ax2.plot([2.5, 4.1], [N_val, N_val], 'r:', lw=1.5)
ax2.plot([3.3], [N_val], 'ro', markersize=6)
ax2.text(4.6, N_val, f"N = {N_val} m\n(Eye Level)", fontsize=8, color='darkred', va='center')

# A-Frame Gantry (K = 13.51 m)
K_val = 13.51
ax2.plot([2.5, 0.5], [J_val + 1.0, K_val], 'navy', lw=3.5)
ax2.plot([-4.5, 0.5], [J_val + 1.0, K_val], 'navy', lw=3.5)
ax2.plot([0.5], [K_val], 'ko', markersize=7)

# Boom (Length 20.4 m, Angle 45 deg, Foot at (3.38, 5.26))
X_bf_m = 3.38
Z_bf_m = 5.26
L_boom_m = 20.40
rad_45 = math.radians(45.0)
X_bp_m = X_bf_m + L_boom_m * math.cos(rad_45) # 17.805 m
Z_bp_m = Z_bf_m + L_boom_m * math.sin(rad_45) # 19.685 m

# Boom girder lines
ax2.plot([X_bf_m, X_bp_m], [Z_bf_m, Z_bp_m], 'darkorange', lw=6)
ax2.plot([X_bf_m], [Z_bf_m], 'ko', markersize=8)

# Boom point sheaves (Diameter 2.4384 m, Radius 1.2192 m)
R_bp_m = 1.2192
theta_c = np.linspace(0, 2*np.pi, 100)
ax2.plot(X_bp_m + R_bp_m*np.cos(theta_c), Z_bp_m + R_bp_m*np.sin(theta_c), 'crimson', lw=2.5)

# Suspension strands
ax2.plot([0.5, X_bp_m], [K_val, Z_bp_m], 'k--', lw=1.5)

# Shipper shaft (at 10.2 m along boom)
s_ss_m = 10.20
X_ss_m = X_bf_m + s_ss_m * math.cos(rad_45) # 10.59 m
Z_ss_m = Z_bf_m + s_ss_m * math.sin(rad_45) # 12.47 m
ax2.plot([X_ss_m], [Z_ss_m], 'go', markersize=8)

# Handle & Dipper at nominal pose
X_dip_pin = X_ss_m + 7.5 # 18.09 m
Z_dip_pin = Z_ss_m       # 12.47 m
ax2.plot([X_dip_pin - 14.3, X_dip_pin], [Z_dip_pin, Z_dip_pin], 'crimson', lw=4.5)

# Dipper Bucket
ax2.fill([X_dip_pin, X_dip_pin + 3.6, X_dip_pin + 4.0, X_dip_pin + 3.6, X_dip_pin],
         [Z_dip_pin, Z_dip_pin, Z_dip_pin - 3.6, Z_dip_pin - 3.8, Z_dip_pin - 3.8],
         color='darkgreen', alpha=0.8, edgecolor='black', lw=1.8)

# Hoist Ropes
ax2.plot([X_bp_m, X_dip_pin], [Z_bp_m, Z_dip_pin + 0.5], 'purple', lw=2)

# Working Range Envelope Arcs / Curves:
# Max Cutting Radius D = 23.83 m, Max Cutting Height C = 18.10 m
D_val = 23.83
C_val = 18.10
A_val = 10.60
B_val = 20.34
F_val = 3.20
E_val = 17.10

# Plot cutting trajectory envelope
dig_theta = np.linspace(-0.2, 0.9, 100)
x_dig = D_val * np.cos(dig_theta)
z_dig = C_val * np.sin(dig_theta)
ax2.plot(x_dig, z_dig, 'g:', lw=2, label='Max Digging / Cutting Envelope')

# Dimension Callout Lines:
# G: Clearance Height at Boom-Point Sheaves = 20.90 m
G_val = Z_bp_m + R_bp_m # 20.904 m
ax2.plot([X_bp_m + R_bp_m, 22.0], [G_val, G_val], 'm:', lw=1.2)
ax2.annotate('', xy=(21.5, 0), xytext=(21.5, G_val), arrowprops=dict(arrowstyle='<->', color='m', lw=1.5))
ax2.text(21.8, G_val / 2.0, f"G = {G_val:.2f} m\n(Boom Clearance Ht)", color='darkmagenta', fontsize=9, fontweight='bold', va='center')

# H: Clearance Radius at Boom-Point Sheaves = 19.02 m
H_val = X_bp_m + R_bp_m # 19.024 m
ax2.plot([H_val, H_val], [0, G_val], 'm:', lw=1.2)
ax2.annotate('', xy=(0, -2.5), xytext=(H_val, -2.5), arrowprops=dict(arrowstyle='<->', color='m', lw=1.5))
ax2.text(H_val / 2.0, -2.9, f"H = {H_val:.2f} m (Clearance Radius)", color='darkmagenta', fontsize=9, fontweight='bold', ha='center')

# I: Tail Radius = 9.02 m
ax2.annotate('', xy=(-I_val, -1.8), xytext=(0, -1.8), arrowprops=dict(arrowstyle='<->', color='navy', lw=1.5))
ax2.text(-I_val / 2.0, -2.2, f"I = {I_val:.2f} m (Tail Radius)", color='navy', fontsize=9, fontweight='bold', ha='center')

# J: Revolving Frame Ground Clearance = 3.30 m
ax2.annotate('', xy=(-9.5, 0), xytext=(-9.5, J_val), arrowprops=dict(arrowstyle='<->', color='navy', lw=1.5))
ax2.text(-9.8, J_val / 2.0, f"J = {J_val:.2f} m", color='navy', fontsize=9, fontweight='bold', ha='right', va='center')

# K: Height of A-Frame = 13.51 m
ax2.plot([0.5, 7.5], [K_val, K_val], 'b:', lw=1.0)
ax2.annotate('', xy=(7.0, 0), xytext=(7.0, K_val), arrowprops=dict(arrowstyle='<->', color='navy', lw=1.2))
ax2.text(7.2, K_val / 2.0, f"K = {K_val:.2f} m\n(A-Frame)", color='navy', fontsize=8.5, fontweight='bold', va='center')

# Max Digging Depth F = 3.20 m
ax2.plot([0, E_val], [-F_val, -F_val], 'brown', linestyle='--', lw=1.2)
ax2.annotate('', xy=(5.0, 0), xytext=(5.0, -F_val), arrowprops=dict(arrowstyle='<->', color='brown', lw=1.2))
ax2.text(5.2, -F_val / 2.0, f"F = {F_val:.2f} m (Max Depth)", color='brown', fontsize=8.5, fontweight='bold', va='center')

# Max Dumping Height A = 10.60 m & Radius B = 20.34 m
ax2.plot([B_val], [A_val], 'mo', markersize=8)
ax2.text(B_val + 0.3, A_val + 0.3, f"A = {A_val:.2f} m (Dump Ht)\nB = {B_val:.2f} m (Dump Rad)", fontsize=8.5, color='darkmagenta')

shovel_dwg_pdf = os.path.join(drawings_dir, "c1_shovel_elevation.pdf")
shovel_dwg_svg = os.path.join(drawings_dir, "c1_shovel_elevation.svg")
plt.savefig(shovel_dwg_pdf, format='pdf')
plt.savefig(shovel_dwg_svg, format='svg')
plt.close()
print(f"Saved: {shovel_dwg_pdf}")
print(f"Saved: {shovel_dwg_svg}")

print("=== PHASE 6 DRAWINGS GENERATED SUCCESSFULLY ===")
