"""
FreeCAD Master Assembly Script for Bucyrus 495HR (Machine C1)
Reconstructs complete assembly in FreeCAD 1.1 / FreeCAD App
"""
import FreeCAD as App
import Part
import os

doc = App.newDocument("c1_495hr_master_assembly")
base_dir = os.path.dirname(os.path.abspath(__file__))
parts_dir = os.path.abspath(os.path.join(base_dir, "..", "parts"))

parts_to_load = [
    ("Crawler_Undercarriage", "c1_crawler_undercarriage.step", App.Placement()),
    ("Revolving_Frame_AFrame", "c1_revolving_frame_and_aframe.step", App.Placement()),
    ("Boom", "c1_boom.step", App.Placement(App.Vector(3380.0, 0, 5260.0), App.Rotation(App.Vector(0, 1, 0), -45.0))),
    ("Boom_Point_Sheaves", "c1_boom_point_sheaves.step", App.Placement(App.Vector(17804.978336205568, 0, 19684.978336205568), App.Rotation())),
    ("Sheaves_and_Saddle", "c1_sheaves_and_saddle.step", App.Placement(App.Vector(10592.489168102784, 0, 12472.489168102784), App.Rotation())),
    ("Dipper_Handle", "c1_handle.step", App.Placement(App.Vector(3792.489168102784, 0, 12472.489168102784), App.Rotation())),
    ("Dipper_and_Bail", "c1_dipper_and_bail.step", App.Placement(App.Vector(18092.489168102784, 0, 12472.489168102784), App.Rotation())),
    ("Ropes_Reference", "c1_ropes_reference.step", App.Placement())
]

for name, fname, pl in parts_to_load:
    fpath = os.path.join(parts_dir, fname)
    if os.path.exists(fpath):
        shape = Part.Shape()
        shape.read(fpath)
        obj = doc.addObject("Part::Feature", name)
        obj.Shape = shape
        obj.Placement = pl

doc.recompute()
print("FreeCAD Master Assembly created successfully.")
