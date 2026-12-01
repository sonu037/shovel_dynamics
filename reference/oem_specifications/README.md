# OEM Specification Documents Ledger
**Project MT-189**: Structural Health Monitoring and Digital Twin for Electric Mining Rope Shovels  
**Department of Mining Engineering, IIT Kharagpur**  
**Grant Reference**: `IIT/SRIC/R/AEH/2026/104` (Coal India Limited / CMPDI)

This repository directory contains the primary OEM engineering design documents, specifications, and assembly procedures utilized for Machine Tier 3 benchmarking, parameter provenance verification, and structural finite element / transfer matrix calibration.

---

## 1. Document Inventory & Cryptographic Integrity

| File Name in Repository | Original Uploaded Name | Size (Bytes) | SHA-256 Checksum | Machine / Document Scope |
| :--- | :--- | :--- | :--- | :--- |
| `PH_4100XPC_Operating_Specification_XS-3923-1.pdf` | `P_u0026H 4100XPC Operating Specification.pdf` | 756,823 | `05B1DA2F102E63062BD40C93FA2EC5D5C89EA5D42090E579F359EA4C14B746D0` | P&H 4100XPC Operating Specifications (Document ID: `XS-3923-1`) |
| `PH_4100XPC_Assembly_Procedure_XS-4222.pdf` | `XS-4222 4100XPC Assembly Procedure (1).pdf` | 1,475,061 | `D044C126E76DA951E262600A6870835EB990876C8D3CB3F846EB29C170AD7BDE` | P&H 4100XPC Erection and Assembly Procedure (Document ID: `XS-4222`) |
| `Bucyrus_495HR_Electric_Mining_Shovel_Manual_10213.pdf` | `Electric Mining Shovel 495HR - Bucyrus.pdf` | 4,731,826 | `18D0030AE1ED5AFCA8015569B2EC4C1889E43C7DC72DCC39DED920303A58DE18` | Bucyrus 495HR Electric Mining Shovel Technical Manual (Document ID: `Manual 10213`) |
| `Caterpillar_7495_Rope_Crowd_Specification_AEHQ6517.pdf` | `7495-with-Rope-Crowd.pdf` | 1,265,626 | `CAFD399FA6002A36964DE90B57957B700F20B52D09D67413237C6023E2272104` | Caterpillar 7495 with Rope Crowd Technical Specifications (Document ID: `AEHQ6517`) |

---

## 2. Usage & Citations in Project Codebase

1. **`PH_4100XPC_Operating_Specification_XS-3923-1.pdf` [XS-3923-1]**:
   - Machine dimensions: Boom length $20.726\,\mathrm{m}$ ($68'\text{--}0''$), Boom angle $45.0^\circ$, Handle length $12.471\,\mathrm{m}$ ($40'\text{--}11''$).
   - Ratings: Continuous hoist $3,774\,\mathrm{kW}$, Peak hoist $5,540\,\mathrm{kW}$, Stall bail pull $2,600\,\mathrm{kN}$, Crowd push $1,100\,\mathrm{kN}$.
   - Rope diameters: Hoist twin $70\,\mathrm{mm}$ ($2.75''$), Suspension strands $102\,\mathrm{mm}$ ($4.0''$).
   - Implemented in: `structural/machine_c_4100xpc/00_design/params_machine_c_4100xpc.m`.

2. **`PH_4100XPC_Assembly_Procedure_XS-4222.pdf` [XS-4222]**:
   - Subassembly erection masses: Bare boom $66,226\,\mathrm{kg}$ ($146,000\,\mathrm{lb}$), Fully dressed boom $112,266\,\mathrm{kg}$ ($247,500\,\mathrm{lb}$), Shipper shaft $7,530\,\mathrm{kg}$, Bull gear $3,447\,\mathrm{kg}$, Crowd pinions $2,091\,\mathrm{kg}$, Twin saddle blocks $10,432\,\mathrm{kg}$, Boom point sheaves $6,124\,\mathrm{kg}$, Boom foot pins $1,010\,\mathrm{kg}$.
   - Dipper assembly mass: $79,380\,\mathrm{kg}$ ($76\,\mathrm{yd}^3$ bail type), Bare dipper handle $44,226\,\mathrm{kg}$.
   - Implemented in: `structural/machine_c_4100xpc/00_design/params_machine_c_4100xpc.m`.

3. **`Bucyrus_495HR_Electric_Mining_Shovel_Manual_10213.pdf` & `Caterpillar_7495_Rope_Crowd_Specification_AEHQ6517.pdf`**:
   - Machine Tier 3 cross-OEM benchmarking: Tubular handle vs twin box-girder handle comparisons, crowd mechanism architecture (rope crowd vs rack-and-pinion), front-end weight distribution, and payload ratios.
   - Cited in: `reports/oem_structural_transformation_analysis.md`, `structural/claims_reference_machines.md`.

---

## 3. Strict Integrity Rule
In compliance with Audit Rule V28 (Zero-Borrowing Rule) and Project MT-189 protocols:
- Parameters extracted from these documents serve exclusively for Machine Tier 3 reference and cross-validation.
- **NO parameters from these documents are ever copied, borrowed, or scaled into Machine B (TZ WK-20) or Machine A (P&H 2100BL)**.
