# TYHI WK-20 Piece-by-Piece Bill of Materials (BOM) Summary

- **Total Leaf Items:** `92` across all 8 canonical subsystems (`M01`–`M08`)
- **1,321 mm Shoe Baseline Mass:** `778,988.39 kg` (`-0.0015%` vs. `779,000 kg` OEM)
- **1,778 mm Wide-Shoe Mass:** `791,984.08 kg` (`-0.0020%` vs. `792,000 kg` OEM)
- **Empty Machine CG (`{0}`, `q1=0, q3=0, d4=6.5 m`):** `(-457.3, 22.7, 3951.3) mm`

## Subsystem Mass & CG Rollup

| Subsystem Group | Items | Mass @ 1321 mm (kg) | Share (%) | Group CG `(X, Y, Z)` (mm) |
|---|---:|---:|---:|---|
| `M01_undercarriage_crawlers` | 16 | 224,515.91 | 28.82% | `(-332.4, 0.0, 1123.7)` |
| `M02_revolving_frame_house` | 18 | 343,036.44 | 44.04% | `(-4782.7, 47.7, 3439.1)` |
| `M03_gantry` | 5 | 21,859.31 | 2.81% | `(367.5, 0.0, 7863.2)` |
| `M04_boom` | 8 | 44,111.58 | 5.66% | `(9163.9, 0.0, 9723.5)` |
| `M05_dipper_handle` | 9 | 26,443.60 | 3.39% | `(9139.7, 0.0, 8844.1)` |
| `M06_dipper_bucket` | 14 | 37,633.00 | 4.83% | `(16107.8, 0.0, 8234.3)` |
| `M07_machinery_drives` | 14 | 68,391.60 | 8.78% | `(-1146.9, 18.6, 4783.8)` |
| `M08_sheaves_ropes` | 8 | 12,996.95 | 1.67% | `(13643.7, 1.7, 13405.9)` |
| **TOTAL (`1,321 mm`)** | **92** | **778,988.39** | **100.00%** | **`(-457.3, 22.7, 3951.3)`** |

## Coordinate & Inertia Conventions
- `(cg_x_mm, cg_y_mm, cg_z_mm)` are expressed in Global Frame `{0}` at nominal home pose (`q1=0 deg, q3=0 deg, d4=6500 mm`).
- `(ixx_kgm2, iyy_kgm2, izz_kgm2, ixy_kgm2, ixz_kgm2, iyz_kgm2)` represent the **per-unit `{0}`-aligned 3x3 symmetric positive-definite (SPD) inertia tensor** about each part's own CG using the standard mechanics sign convention $I_{ij} = -\int x_i x_j\,dm$ ($i \neq j$).
- For axis-aligned symmetric parts, `ixy_kgm2 = ixz_kgm2 = iyz_kgm2 = 0.0`.
- For parts inclined in the `X-Z` plane (`M03-01` @ `97.35 deg`, `M03-02` @ `41.37 deg`, `M04-01,02,03,08` @ `45.00 deg` boom elevation, `M08-05` @ `-16.95 deg` from `+Z`, `M08-06` @ `14.90 deg`, `M08-08` @ `17.07 deg`), the tensor is computed via orthogonal similarity transformation $\mathbf{I}_{\{0\}} = R_y(\theta)\,\mathbf{I}_{\text{local}}\,R_y(\theta)^T$, preserving exact principal eigenvalues (`np.linalg.eigvalsh > 0` for all 92 parts).
- Symmetric multi-quantity items (`qty >= 2`) record the symmetric centroid in `wk20_bom.csv`; lateral offsets (`Y = ±3696 mm` crawlers, `Y = ±1100 mm` boom foot lugs, `Y = ±1050 mm` handle arms, `Y = ±1800 mm` swing pinions) are documented in `provenance_detail` and `wk20_master_spec.json` for `M2`/`M3`.
