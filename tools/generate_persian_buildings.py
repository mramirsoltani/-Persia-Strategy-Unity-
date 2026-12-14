#!/usr/bin/env python3
"""Original stylized Persian low-poly building asset generator for Godot (GLB)."""
import os, math
import numpy as np
import trimesh
from trimesh.visual.material import PBRMaterial

OUT=os.path.join(os.path.dirname(__file__),"..","Godot","assets","models")
os.makedirs(OUT,exist_ok=True)
C={
"sand":(164,139,102,255),"cream":(190,177,150,255),"stone":(112,111,105,255),"light":(164,160,148,255),
"dark":(43,40,36,255),"turq":(29,100,103,255),"turq2":(49,128,126,255),"gold":(169,128,56,255),
"wood":(90,58,39,255),"wood2":(135,91,54,255),"roof":(111,57,43,255),"red":(132,58,46,255),
"water":(42,128,154,255),"crop":(174,158,76,255),"green":(119,143,62,255),"iron":(79,87,89,255),"silver":(177,190,197,255)}
scene=None
def add(m,n,c):
 m.visual=trimesh.visual.TextureVisuals(material=PBRMaterial(name=c,baseColorFactor=C[c],metallicFactor=.12 if c in ("gold","iron","silver") else .02,roughnessFactor=.42 if c in ("gold","silver") else .74))
 scene.add_geometry(m,node_name=n,geom_name=n)
def box(n,p,s,c):
 m=trimesh.creation.box(extents=s);m.apply_translation(p);add(m,n,c)
def cyl(n,p,r,h,c,k=16):
 m=trimesh.creation.cylinder(radius=r,height=h,sections=k);m.apply_translation(p);add(m,n,c)
def cone(n,p,r,h,c,k=12):
 m=trimesh.creation.cone(radius=r,height=h,sections=k);m.apply_translation(p);add(m,n,c)
def ball(n,p,s,c):
 m=trimesh.creation.icosphere(subdivisions=2);m.apply_scale(s);m.apply_translation(p);add(m,n,c)
def roof(n,x,y,z,w,d,h,c):
 v=np.array([[x-w/2,y,z-d/2],[x+w/2,y,z-d/2],[x+w/2,y,z+d/2],[x-w/2,y,z+d/2],[x,y+h,z]])
 f=np.array([[0,1,4],[1,2,4],[2,3,4],[3,0,4],[0,3,2],[0,2,1]])
 add(trimesh.Trimesh(vertices=v,faces=f),n,c)
def gable(n,x,y,z,w,d,h,c):
 v=np.array([[x-w/2,y,z-d/2],[x+w/2,y,z-d/2],[x,y+h,z-d/2],[x-w/2,y,z+d/2],[x+w/2,y,z+d/2],[x,y+h,z+d/2]])
 f=np.array([[0,1,2],[3,5,4],[0,2,5],[0,5,3],[1,4,5],[1,5,2],[0,3,4],[0,4,1]])
 add(trimesh.Trimesh(vertices=v,faces=f),n,c)
def arch(n,x,y,z,w,h,d,c):
 r=w/2; spring=y+h*.52
 box(n+"_jambL",(x-r+.07,y+h*.25,z),(.14,h*.5,d),c);box(n+"_jambR",(x+r-.07,y+h*.25,z),(.14,h*.5,d),c)
 for i in range(9):
  a=math.pi*i/8;m=trimesh.creation.box(extents=(.17,.17,d));m.apply_transform(trimesh.transformations.rotation_matrix(-a,[0,0,1]));m.apply_translation([x+math.cos(a)*r,spring+math.sin(a)*h*.48,z]);add(m,n+"_stone"+str(i),c)
def foundation(n):
 box(n+"_foot",(0,.16,0),(5.5,.32,5),"dark");box(n+"_plinth",(0,.39,0),(5.15,.16,4.7),"cream")

def surface_detail(kind):
 """Add original geometry-rich Persian craftsmanship details to the generated meshes."""
 # Repeated carved stone courses and corner quoins make facades read as masonry.
 if kind in ("citadel","barracks","farm","lumber"):
  for y in (.58,.78,1.02):
   box(kind+"_masonry_course",(0,y,1.79 if kind=="citadel" else 1.31),(3.25,.055,.075),"light")
  for x in (-1.62,1.62):
   box(kind+"_corner_quoin",(x,1.28,1.36),(.19,1.65,.18),"cream")
  # Deep-set windows with a shadow reveal, sill and lintel.
  for x in (-1.12,1.12):
   box(kind+"_window_shadow",(x,1.72,1.38),(.48,.72,.10),"dark")
   box(kind+"_window_inner",(x,1.72,1.445),(.28,.49,.045),"turq")
   box(kind+"_window_sill",(x,1.34,1.48),(.62,.11,.18),"light")
   box(kind+"_window_lintel",(x,2.10,1.48),(.62,.12,.18),"gold")
 # Individually modeled roof tiles add rhythm and real edge thickness.
 if kind in ("citadel","lumber","farm","barracks"):
  roof_z = 0.0
  roof_y = 2.92 if kind=="citadel" else 2.46
  width = 3.55 if kind=="citadel" else 3.72
  for row in range(5):
   z=-1.28+row*.58
   for col in range(7):
    x=-1.5+col*.5
    tile=box(kind+"_roof_tile_%d_%d"%(row,col),(x,roof_y-row*.045,z),(.46,.10,.53),"roof")
    tile.apply_translation([0,0,0])
  box(kind+"_roof_ridge",(0,roof_y+.12,0),(.24,.18,3.2),"turq")
 # Carved column capitals and bases, repeated on the main public facade.
 if kind in ("citadel","barracks"):
  for x in (-1.48,-.5,.5,1.48):
   cyl(kind+"_column_base",(x,.58,1.62),.23,.18,"gold",12)
   cyl(kind+"_engaged_column",(x,1.38,1.62),.13,1.42,"cream",12)
   cyl(kind+"_column_cap",(x,2.13,1.62),.25,.18,"turq",12)
 # Mining structures receive a readable timber portal, rails and mineral clusters.
 if kind.endswith("_mine"):
  for x in (-.88,.88):
   box(kind+"_portal_post",(x,.92,1.22),(.19,1.95,.22),"wood")
   box(kind+"_post_iron_band",(x,.5,1.34),(.24,.12,.26),"iron")
  box(kind+"_portal_lintel",(0,1.88,1.22),(2.0,.22,.24),"wood2")
  for i in range(5):
   box(kind+"_rail",(0,.22+i*.015,1.8+i*.32),(1.85,.08,.09),"iron")
  for i in range(7):
   x=-1.35+(i%4)*.82
   z=1.5+(i//4)*.58
   ball(kind+"_ore_cluster_"+str(i),(x,.62,z),(.22,.24,.2),"gold" if kind=="gold_mine" else ("silver" if kind=="silver_mine" else "iron"))
 # Small craft props add scale and story to production buildings.
 if kind=="lumber":
  for x in (-1.25,1.25):
   box("mill_brace_"+str(x),(x,1.22,1.38),(.12,.95,.12),"wood2")
  cyl("mill_drive_wheel",(1.95,1.05,-.2),.72,.16,"wood2",20)
  cyl("mill_drive_hub",(1.95,1.05,-.2),.2,.2,"gold",16)
 if kind=="farm":
  for row in range(4):
   z=-2.18+row*.82
   for col in range(9):
    x=-1.95+col*.48
    box("furrow_edge_%d_%d"%(row,col),(x,.34,z),(.045,.12,.56),"wood")
 if kind=="citadel":
  # Recessed turquoise tile panels, gold rosettes and crenellated parapets.
  for x in (-1.25,-.65,0,.65,1.25):
   box("muqarnas_panel_shadow",(x,2.55,1.94),(.42,.48,.08),"dark")
   box("muqarnas_panel_tile",(x,2.55,2.00),(.28,.32,.045),"turq2")
  for x in (-1.8,1.8):
   for z in (-1.4,1.4):
    for n in range(6):
     box("tower_merlon_detail",(x,4.35,z-0.7+n*.28),(.26,.35,.24),"light")

def build(kind):
 global scene
 scene=trimesh.Scene();foundation(kind)
 if kind=="citadel":
  box("keep",(0,1.55,0),(3.75,2.25,3.55),"sand");box("keep_cornice",(0,2.72,0),(4.05,.22,3.85),"light")
  box("upper_keep",(0,3.55,-.05),(2.65,1.55,2.65),"stone");box("upper_cornice",(0,4.38,-.05),(2.95,.18,2.95),"cream")
  for x in (-1.85,1.85):
   for z in (-1.75,1.75):
    cyl("tower",(x,2.75,z),.63,2.45,"stone",10);cyl("tower_band",(x,4,z),.69,.18,"gold",10);cone("tower_cap",(x,4.65,z),.73,1.15,"turq",10);ball("finial",(x,5.25,z),(.13,.18,.13),"gold")
  box("gatehouse",(0,1.25,2.02),(1.85,2.25,.65),"stone");box("gate_dark",(0,.95,2.38),(1.05,1.65,.12),"dark");arch("gate_arch",0,.35,2.48,1.5,2,.22,"cream")
  for i in range(4):box("stair"+str(i),(0,.2+i*.07,2.9+i*.22),(2.3-i*.18,.16,.35),"light")
  for x in (-1,1):
   box("window",(x,3.5,1.29),(.38,.65,.08),"turq");box("lintel",(x,3.88,1.34),(.55,.12,.12),"gold")
  box("tile_band",(0,2.85,1.82),(3.6,.18,.08),"turq")
  for x in (-1.25,-.65,0,.65,1.25):ball("tile_rosette",(x,2.86,1.9),(.1,.1,.06),"gold")
  cyl("dome_drum",(0,4.62,-.05),.95,.42,"light");ball("dome",(0,5.12,-.05),(1.02,.78,1.02),"turq");cone("dome_spire",(0,5.98,-.05),.19,.48,"gold")
  # Layered Persian fortress detailing: machicolation ring, battlements, pilasters and recessed windows.
  for x in (-1.35,-.68,0,.68,1.35):
   box("front_masonry_course",(x,.78,1.805),(.58,.12,.08),"light")
   box("front_stone_joint",(x,1.22,1.805),(.035,.72,.045),"dark")
  for x in (-1.45,1.45):
   box("facade_pilaster",(x,1.72,1.84),(.22,2.15,.22),"light")
   box("pilaster_cap",(x,2.82,1.86),(.38,.18,.3),"gold")
   box("deep_window_recess",(x,2.05,1.81),(.42,.72,.08),"dark")
   box("window_inner_tile",(x,2.05,1.86),(.25,.5,.035),"turq")
  for x in (-1.85,1.85):
   for z in (-1.75,1.75):
    cyl("tower_battlement_band",(x,4.05,z),.72,.16,"cream",12)
    for i in range(8):
     a=math.tau*i/8
     box("tower_merlon",(x+math.cos(a)*.61,4.22,z+math.sin(a)*.61),(.22,.28,.22),"light")
    box("tower_arrow_slit",(x,3.05,z+(.64 if z>0 else -.64)),(.12,.52,.06),"dark")
  # Tall iwan entrance is emphasized with layered arch archivolts and a stair landing.
  for depth, width, height, material in ((2.54,1.82,2.28,"light"),(2.61,1.55,2.02,"turq"),(2.68,1.28,1.78,"cream")):
   arch("layered_iwan",0,.28,depth,width,height,.12,material)
  box("iwan_spandrel",(0,2.28,2.57),(2.15,.22,.12),"turq")
  for x in (-.9,-.45,0,.45,.9):
   ball("iwan_tile_rosette",(x,2.3,2.65),(.07,.07,.045),"gold")
  for i in range(6):
   box("wide_entry_step",(0,.12+i*.045,2.85+i*.25),(2.5-i*.13,.12,.38),"light")
  # Side reception wings and a raised ceremonial terrace make the keep read as a
  # connected fortress complex rather than a small isolated house.
  for x in (-2.25,2.25):
   box("side_wing",(x,1.42,-.15),(1.35,1.75,2.85),"sand")
   box("side_wing_plinth",(x,.58,-.15),(1.52,.22,3.02),"stone")
   gable("side_wing_roof",x,2.3,-.15,1.72,3.18,.92,"red")
   for z in (-.92,.55):
    box("side_wing_window",(x,1.55,z+1.0),(.36,.52,.08),"turq")
    box("side_wing_lintel",(x,1.86,z+1.0),(.52,.12,.12),"gold")
  box("ceremonial_terrace",(0,.48,3.2),(5.15,.22,1.75),"light")
  for i in range(5):
   box("terrace_step",(0,.14+i*.07,3.95+i*.22),(4.9-i*.28,.14,.42),"stone")
  for y in (1.05,1.55,2.05):
   box("front_carved_course",(0,y,1.88),(3.55,.055,.07),"light")
  for x in (-1.25,-.65,0,.65,1.25):
   box("front_recessed_panel",(x,2.48,1.9),(.34,.38,.07),"dark")
   box("front_panel_tile",(x,2.48,1.95),(.19,.23,.035),"turq")
  for x in (-1.8,1.8):
   for z in (-1.4,1.4):
    box("corner_quoin",(x,1.45,z),(.24,2.15,.24),"light")
  # Remove all banners/flags; the identity comes from architecture, not flags.
 elif kind=="lumber":
  box("mill_body",(0,1,0),(3.45,1.35,2.55),"wood");box("front_beam",(0,1.62,1.32),(3.65,.18,.18),"wood2")
  for x in (-1.45,1.45):box("support",(x,1,1.18),(.18,1.7,.18),"wood2")
  gable("roof",0,1.78,0,4,3.15,1.18,"roof")
  for z in (-1.2,-.6,0,.6,1.2):box("roof_tile",(0,2.32,z),(4.08,.1,.13),"red")
  for row in range(3):
   for j in range(4):
    x=-1.1+j*.72;y=.48+row*.32;cyl("log",(x,y,-1.72),.18,.88,"wood2",12);cyl("log_end",(x,y,-1.26),.145,.035,"cream",12)
  box("saw_table",(1.2,.78,1.75),(1.35,.18,.72),"wood2");cyl("saw_blade",(1.2,1.15,1.7),.48,.08,"silver",24);cyl("saw_hub",(1.2,1.15,1.76),.12,.1,"gold")
 elif kind=="farm":
  box("house",(0,.95,.2),(2.7,1.45,2.3),"sand");box("house_plinth",(0,.42,.2),(2.95,.18,2.55),"stone");arch("porch",0,.35,1.42,1.3,1.65,.18,"cream")
  box("door",(0,.85,1.37),(.68,1,.07),"dark");roof("adobe_roof",0,1.75,.2,3.25,2.85,.95,"red");box("roof_ridge",(0,2.55,.2),(.28,.13,2.4),"turq")
  for x in (-.9,.9):box("window",(x,1,1.37),(.42,.48,.07),"turq");box("window_lintel",(x,1.28,1.43),(.56,.1,.09),"gold")
  for row in range(4):
   z=-2.25+row*.82;box("furrow",(0,.28,z),(4.6,.18,.58),"dark")
   for col in range(9):
    x=-2+col*.5;cone("crop",(x,.58,z),.12,.55,"crop",7);ball("crop_leaf",(x,.82,z),(.14,.12,.13),"green")
  box("water_channel",(2.55,.26,0),(.42,.12,4.8),"water");box("channel_lip",(2.55,.36,0),(.62,.08,4.95),"light")
 elif kind.endswith("_mine"):
  ore=kind.split("_")[0];metal={"iron":"iron","silver":"silver","gold":"gold"}[ore]
  box("rock_left",(-1,1,-.3),(1.65,1.9,2.4),"stone");box("rock_right",(1,1,-.3),(1.65,1.9,2.4),"light");roof("rock_overhang",0,1.72,-.25,3.5,2.8,.95,"dark")
  box("entrance",(0,.83,1),(1.25,1.5,.1),"dark")
  for x in (-.72,.72):box("timber_post",(x,.85,1.08),(.16,1.75,.18),"wood2")
  box("timber_lintel",(0,1.68,1.08),(1.65,.18,.2),"wood2")
  for x,z in [(-1.55,1.4),(-1.1,1.75),(1.35,1.45),(1.7,1.7)]:ball("ore_vein",(x,.55,z),(.42,.32,.38),metal)
  box("ore_cart",(0,.55,2),(1.2,.18,.85),"wood")
  for x in (-.48,.48):cyl("cart_wheel",(x,.35,2),.25,.14,"dark",12)
 elif kind=="barracks":
  box("hall",(0,1.05,0),(3.8,1.55,2.75),"stone");box("stone_course",(0,.52,0),(4,.22,2.95),"light")
  for x in (-1.35,0,1.35):cyl("porch_column",(x,1.15,1.48),.16,1.55,"cream",12);cyl("column_cap",(x,1.93,1.48),.25,.14,"gold",12)
  roof("turquoise_roof",0,1.92,0,4.35,3.25,1.15,"turq");box("finial_base",(0,3.13,0),(.55,.18,.55),"gold");cone("finial",(0,3.48,0),.24,.55,"gold")
  arch("entry",0,.38,1.48,1.25,1.65,.18,"cream");box("entry_dark",(0,.88,1.43),(.65,1,.08),"dark")
  for x in (-2.15,2.15):
   box("rack",(x,.9,.8),(.14,1.5,.14),"wood")
   for j in range(3):box("spear",(x-.18+j*.18,1.65,.8),(.035,1.5,.035),"wood2");cone("spear_tip",(x-.18+j*.18,2.42,.8),.09,.2,"silver",8)
 surface_detail(kind)
 scene.export(os.path.join(OUT,kind+".glb"))
for k in ("citadel","lumber","farm","iron_mine","silver_mine","gold_mine","barracks"):
 build(k);print("generated",k)
