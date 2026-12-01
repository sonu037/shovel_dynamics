"""
FreeCAD CalculiX FEM Study for Bucyrus 495HR Dipper Handle (SS-01 Benchmark)
Executable via FreeCAD GUI / freecad-mcp
"""
import FreeCAD as App
import ObjectsFem
import Part

doc = App.newDocument("c1_handle_fea")
step_path = r"c:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\c1_495hr_build\parts\c1_handle.step"

# Import STEP handle geometry
shape = Part.Shape()
shape.read(step_path)
handle_obj = doc.addObject("Part::Feature", "DipperHandle")
handle_obj.Shape = shape

# Create FEM Analysis Container
analysis = ObjectsFem.makeAnalysis(doc, "Analysis")

# Add Structural Steel Material
material = ObjectsFem.makeMaterialSolid(doc, "MechanicalMaterial")
mat = material.Material
mat["Name"] = "Structural-Steel"
mat["YoungsModulus"] = "210000 MPa"
mat["PoissonRatio"] = "0.30"
mat["Density"] = "7850 kg/m^3"
material.Material = mat
analysis.addObject(material)

# Constraints: Fixed / Pinned Support at Saddle
fixed_constraint = ObjectsFem.makeConstraintFixed(doc, "SaddleSupport")
fixed_constraint.References = [(handle_obj, "Edge1")]
analysis.addObject(fixed_constraint)

# Applied Force: Static Rated Load (1.595 MN) at Bail Pin
force_constraint = ObjectsFem.makeConstraintForce(doc, "RatedLoad")
force_constraint.References = [(handle_obj, "Edge2")]
force_constraint.Force = 1594561.3
force_constraint.Direction = (handle_obj, ["Vertex1", "Vertex2"])
analysis.addObject(force_constraint)

doc.recompute()
print("FreeCAD CalculiX FEA setup complete.")
