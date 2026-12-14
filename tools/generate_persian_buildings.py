#!/usr/bin/env python3
"""Original stylized Persian low-poly building asset generator for Godot (GLB)."""
import os, math, random
import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFilter
from trimesh.visual.material import PBRMaterial

OUT=os.path.join(os.path.dirname(__file__),"..","Godot","assets","models")
os.makedirs(OUT,exist_ok=True)
C={
"sand":(164,139,102,255),"cream":(190,177,150,255),"stone":(112,111,105,255),"light":(164,160,148,255),
"dark":(43,40,36,255),"turq":(29,100,103,255),"turq2":(49,128,126,255),"gold":(169,128,56,255),
"wood":(90,58,39,255),"wood2":(135,91,54,255),"roof":(111,57,43,255),"red":(132,58,46,255),
"water":(42,128,154,255),"crop":(174,158,76,255),"green":(119,143,62,255),"iron":(79,87,89,255),"silver":(177,190,197,255)}

# Hand-authored procedural PBR texture sheets. These are baked into each GLB,
# rather than relying on flat vertex colors.
TEX={}
def _make_texture(kind, seed):
 rng=random.Random(seed); size=512
 im=Image.new("RGB",(size,size),(130,120,105)); d=ImageDraw.Draw(im)
 if kind=="stone":
  for y in range(-8,size,48):
   offset=0 if (y//48)%2==0 else 34
   for x in range(-offset,size,86):
    c=rng.randint(104,164); fill=(c,int(c*.98),int(c*.91))
    d.rounded_rectangle((x+3,y+3,x+82,y+44),radius=3,fill=fill,outline=(75,72,65),width=3)
    d.line((x+10,y+10,x+70,y+10),fill=(min(220,c+28),)*3,width=2)
 elif kind=="adobe":
  for y in range(0,size,38):
   off=0 if (y//38)%2==0 else 42
   for x in range(-off,size,84):
    c=rng.randint(145,190); d.rectangle((x+2,y+2,x+80,y+35),fill=(c,int(c*.68),int(c*.48)),outline=(110,72,52),width=2)
 elif kind=="roof":
  for y in range(-20,size,42):
   for x in range(-30,size,42):
    c=rng.randint(86,150); d.rounded_rectangle((x+2,y+2,x+38,y+40),radius=9,fill=(c,int(c*.52),int(c*.39)),outline=(65,42,36),width=3)
    d.arc((x+5,y+4,x+35,y+35),180,350,fill=(min(220,c+40),int(c*.68),int(c*.48)),width=3)
 elif kind=="wood":
  for y in range(0,size,32):
   c=rng.randint(75,150); d.rectangle((0,y,size,y+29),fill=(c,int(c*.67),int(c*.43)),outline=(53,37,27),width=2)
   for _ in range(12):
    yy=y+rng.randint(3,26); d.line((rng.randint(0,400),yy,rng.randint(80,512),yy),fill=(min(210,c+25),int(c*.7),int(c*.45)),width=1)
 elif kind=="turq":
  for y in range(0,size,64):
   for x in range(0,size,64):
    c=rng.randint(65,145); d.rectangle((x+3,y+3,x+61,y+61),fill=(30,c,int(c*.98)),outline=(205,177,116),width=4)
    d.polygon([(x+32,y+10),(x+54,y+32),(x+32,y+54),(x+10,y+32)],outline=(220,198,147),width=3)
 elif kind=="sand":
  for _ in range(15000):
   x=rng.randrange(size);y=rng.randrange(size);c=rng.randint(130,205)
   d.point((x,y),fill=(c,int(c*.82),int(c*.63)))
 elif kind=="iron":
  for _ in range(9000):
   x=rng.randrange(size);y=rng.randrange(size);c=rng.randint(55,145)
   d.ellipse((x,y,x+2,y+2),fill=(c,c+min(20,255-c),c+min(28,255-c)))
 im=im.filter(ImageFilter.GaussianBlur(.25))
 return im
for _i,_k in enumerate(("stone","adobe","roof","wood","turq","sand","iron")):
 TEX[_k]=_make_texture(_k,130+_i*19)
MAT_KIND={"stone":"stone","light":"stone","cream":"sand","sand":"sand","dark":"stone",
 "turq":"turq","turq2":"turq","gold":"iron","wood":"wood","wood2":"wood",
 "roof":"roof","red":"roof","water":"turq","crop":"sand","green":"sand",
 "iron":"iron","silver":"iron"}

scene=None
def add(m,n,c):
 # Per-mesh planar UVs let each exported GLB carry a real repeating material.
 ext=np.maximum(np.asarray(m.bounds[1]-m.bounds[0],dtype=float),1e-4)
 axes=np.argsort(ext)[-2:]
 uv=(np.asarray(m.vertices[:,axes])-np.asarray(m.bounds[0])[axes])/ext[axes]
 mk=MAT_KIND.get(c,"stone")
 material=PBRMaterial(name=c,baseColorFactor=C[c],baseColorTexture=TEX[mk],
  metallicFactor=.18 if c in ("gold","iron","silver") else .02,
  roughnessFactor=.38 if c in ("gold","silver") else .78)
 m.visual=trimesh.visual.TextureVisuals(uv=uv,material=material)
 scene.add_geometry(m,node_name=n,geom_name=n)
def box(n,p,s,c):
 m=trimesh.creation.box(extents=s);m.apply_translation(p);add(m,n,c)
def cyl(n,p,r,h,c,k=16):
 # trimesh primitives are Z-up; Godot scenes are Y-up.
 m=trimesh.creation.cylinder(radius=r,height=h,sections=k)
 m.apply_transform(trimesh.transformations.rotation_matrix(-math.pi/2,[1,0,0]))
 m.apply_translation(p);add(m,n,c)
def cyl_z(n,p,r,h,c,k=16):
 m=trimesh.creation.cylinder(radius=r,height=h,sections=k);m.apply_translation(p);add(m,n,c)
def cyl_x(n,p,r,h,c,k=16):
 m=trimesh.creation.cylinder(radius=r,height=h,sections=k)
 m.apply_transform(trimesh.transformations.rotation_matrix(math.pi/2,[0,1,0]))
 m.apply_translation(p);add(m,n,c)
def cone(n,p,r,h,c,k=12):
 m=trimesh.creation.cone(radius=r,height=h,sections=k)
 m.apply_transform(trimesh.transformations.rotation_matrix(-math.pi/2,[1,0,0]))
 m.apply_translation(p);add(m,n,c)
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
    box(kind+"_roof_tile_%d_%d"%(row,col),(x,roof_y-row*.045,z),(.46,.10,.53),"roof")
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


def beam(n,a,b,r,c,sections=10):
 a=np.asarray(a,dtype=float);b=np.asarray(b,dtype=float)
 if np.linalg.norm(b-a)<1e-5:return
 m=trimesh.creation.cylinder(radius=r,segment=np.array([a,b]),sections=sections)
 add(m,n,c)

def persian_dome(n,x,y,z,r,h,base="turq"):
 profile=[(0.00,0.00),(.78,.06),(.96,.22),(1.00,.42),(.91,.67),(.70,.91),(.42,1.12),(.18,1.34),(.08,1.48),(0.0,1.58)]
 vertices=[];faces=[];segments=32
 for rr,yy in profile:
  for i in range(segments):
   a=math.tau*i/segments
   vertices.append([x+math.cos(a)*r*rr,y+h*yy,z+math.sin(a)*r*rr])
 for j in range(len(profile)-1):
  for i in range(segments):
   a=j*segments+i;b=j*segments+(i+1)%segments
   c=(j+1)*segments+(i+1)%segments;d=(j+1)*segments+i
   faces.extend([[a,b,c],[a,c,d]])
 add(trimesh.Trimesh(vertices=np.asarray(vertices),faces=np.asarray(faces),process=True),n,base)
 for i in range(16):
  a=math.tau*i/16
  pts=[[x+math.cos(a)*r*rr,y+h*yy,z+math.sin(a)*r*rr] for rr,yy in profile[1:-1]]
  for j in range(len(pts)-1):
   beam(n+"_rib_%02d_%02d"%(i,j),pts[j],pts[j+1],max(.018,r*.018),"cream",6)
 cyl(n+"_neck_ring",(x,y+h*.09,z),r*.82,.09,"gold",24)
 cyl(n+"_crown_ring",(x,y+h*1.34,z),r*.19,.07,"gold",16)
 cone(n+"_finial",(x,y+h*1.66,z),r*.12,h*.28,"gold",12)

def stepped_octagon(n,x,y,z,r,h,c):
 cyl(n+"_lower",(x,y+h*.28,z),r,h*.56,c,8)
 cyl(n+"_cornice",(x,y+h*.58,z),r*1.12,h*.12,"light",8)
 cyl(n+"_upper",(x,y+h*.77,z),r*.91,h*.34,c,8)
 for i in range(8):
  a=math.tau*i/8
  box(n+"_panel_%d"%i,(x+math.cos(a)*r*.93,y+h*.3,z+math.sin(a)*r*.93),(.18,h*.35,.08),"turq")

def roof_tile_rows(n,x,y,z,w,d,rows=7,cols=9,c="roof"):
 for row in range(rows):
  zz=z-d*.42+row*(d*.84/max(1,rows-1))
  yy=y+row*.055
  for col in range(cols):
   xx=x-w*.44+col*(w*.88/max(1,cols-1))
   box(n+"_tile_%02d_%02d"%(row,col),(xx,yy,zz),(w*.095,.075,d*.15),c)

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
  stepped_octagon("central_dome_drum",0,4.48,-.05,.94,.78,"light");persian_dome("central_persian_dome",0,4.82,-.05,1.02,.82,"turq")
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
  # Smaller domed pavilions give the keep a layered Persian skyline.
  for x in (-2.28,2.28):
   stepped_octagon("side_dome_drum",x,2.95,-.15,.48,.42,"stone")
   persian_dome("side_persian_dome",x,3.15,-.15,.54,.48,"turq2")
  # Deep-set monumental iwan with a framed threshold and glazed courses.
  box("iwan_outer_shadow",(0,1.48,2.72),(2.28,2.58,.18),"dark")
  box("iwan_inner_reveal",(0,1.48,2.83),(1.74,2.18,.08),"turq")
  box("iwan_threshold",(0,.30,2.92),(2.8,.18,.72),"light")
  for x in (-1.18,1.18):
   box("iwan_frame_pier",(x,1.62,2.76),(.20,2.75,.28),"cream")
   box("iwan_frame_cap",(x,3.02,2.78),(.42,.18,.38),"gold")
  for y in (.92,1.02,2.72,2.82):
   box("glazed_course",(0,y,1.96),(3.25,.055,.10),"turq")
  for x in (-1.42,-.95,-.48,0,.48,.95,1.42):
   ball("glaze_rosette",(x,2.88,2.00),(.09,.09,.055),"gold")
  # Remove all banners/flags; the identity comes from architecture, not flags.
 elif kind=="lumber":
  box("mill_body",(0,1,0),(3.45,1.35,2.55),"wood");box("front_beam",(0,1.62,1.32),(3.65,.18,.18),"wood2")
  for x in (-1.45,1.45):box("support",(x,1,1.18),(.18,1.7,.18),"wood2")
  gable("roof",0,1.78,0,4,3.15,1.18,"roof")
  for z in (-1.2,-.6,0,.6,1.2):box("roof_tile",(0,2.32,z),(4.08,.1,.13),"red")
  for row in range(3):
   for j in range(4):
    x=-1.1+j*.72;y=.48+row*.32;cyl_z("log",(x,y,-1.72),.18,.88,"wood2",12);cyl_z("log_end",(x,y,-1.26),.145,.035,"cream",12)
  box("saw_table",(1.2,.78,1.75),(1.35,.18,.72),"wood2");cyl_z("saw_blade",(1.2,1.15,1.7),.48,.08,"silver",24);cyl_z("saw_hub",(1.2,1.15,1.76),.12,.1,"gold")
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
  for x in (-.48,.48):cyl_x("cart_wheel",(x,.35,2),.25,.14,"dark",12)
 elif kind=="barracks":
  box("hall",(0,1.05,0),(3.8,1.55,2.75),"stone");box("stone_course",(0,.52,0),(4,.22,2.95),"light")
  for x in (-1.35,0,1.35):cyl("porch_column",(x,1.15,1.48),.16,1.55,"cream",12);cyl("column_cap",(x,1.93,1.48),.25,.14,"gold",12)
  roof("turquoise_roof",0,1.92,0,4.35,3.25,1.15,"turq");box("finial_base",(0,3.13,0),(.55,.18,.55),"gold");cone("finial",(0,3.48,0),.24,.55,"gold")
  arch("entry",0,.38,1.48,1.25,1.65,.18,"cream");box("entry_dark",(0,.88,1.43),(.65,1,.08),"dark")
  for x in (-2.15,2.15):
   box("rack",(x,.9,.8),(.14,1.5,.14),"wood")
   for j in range(3):box("spear",(x-.18+j*.18,1.65,.8),(.035,1.5,.035),"wood2");cone("spear_tip",(x-.18+j*.18,2.42,.8),.09,.2,"silver",8)
 # All remaining production, storage, research and military buildings get full GLB meshes too.
 if kind not in ("citadel","lumber","farm","gold_mine","silver_mine","iron_mine","barracks"):
  stone_kinds=("cavalry","archery","siege_workshop","academy","commander_hall","spy_tower","hospital","gate","clan_hall","weapon_forge","war_hall","tower")
  body_mat="stone" if kind in stone_kinds else "sand"
  roof_mat="turq" if kind in ("academy","commander_hall","war_hall","clan_hall","market") else "roof"
  box(kind+"_foundation",(0,.22,0),(4.65,.42,4.0),"dark")
  box(kind+"_plinth",(0,.48,0),(4.35,.20,3.72),"light")
  box(kind+"_main_mass",(0,1.42,0),(3.75,1.82,3.15),body_mat)
  box(kind+"_cornice",(0,2.38,0),(4.02,.18,3.42),"cream")
  # Deep front portal, stone archivolt and turquoise shadow reveal.
  arch(kind+"_portal",0,.48,1.62,1.48,1.88,.18,"cream")
  box(kind+"_portal_shadow",(0,1.08,1.73),(.78,1.12,.08),"dark")
  box(kind+"_portal_door",(0,1.0,1.79),(.62,.98,.06),"wood")
  for x in (-1.38,1.38):
   cyl(kind+"_column_base",(x,.68,1.56),.25,.18,"gold",12)
   cyl(kind+"_front_column",(x,1.45,1.56),.14,1.42,"cream",12)
   cyl(kind+"_column_cap",(x,2.18,1.56),.29,.18,"turq",12)
   box(kind+"_window_shadow",(x,1.62,1.59),(.34,.62,.08),"dark")
   box(kind+"_window_glaze",(x,1.62,1.65),(.20,.42,.04),"turq2")
  # A raised roof silhouette instead of a flat slab.
  gable(kind+"_roof",0,2.45,0,4.25,3.55,1.05,roof_mat)
  box(kind+"_roof_ridge",(0,3.52,0),(.20,.16,3.45),"gold")
  if kind in ("academy","commander_hall","war_hall","clan_hall","market","hospital"):
   stepped_octagon(kind+"_dome_drum",0,3.15,-.05,.62,.50,"light")
   persian_dome(kind+"_dome",0,3.38,-.05,.68,.48,roof_mat)
  if kind in ("spy_tower","tower"):
   for x in (-1.3,1.3):
    box(kind+"_tower_pier",(x,2.65,-.65),(.55,2.0,.55),"stone")
    box(kind+"_tower_cap",(x,3.72,-.65),(.78,.20,.78),"gold")
  if kind in ("cavalry","barracks","archery","siege_workshop"):
   for x in (-.85,0,.85):
    box(kind+"_equipment_rack",(x,.92,-1.2),(.12,1.1,.12),"wood2")
  if kind.endswith("_store") or kind=="storehouse":
   for x in (-1.15,0,1.15):
    box(kind+"_storage_bay",(x,.92,-1.65),(.82,.92,.16),"wood2")
  if kind=="gate":
   box("gate_wall_left",(-2.2,1.35,0),(.55,2.4,4.0),"stone")
   box("gate_wall_right",(2.2,1.35,0),(.55,2.4,4.0),"stone")
  if kind=="farm":
   pass

 # Functional buildings receive distinct, readable construction language.
 if kind=="lumber":
  roof_tile_rows("mill_roof_tiles",0,2.42,0,3.9,2.9,6,9,"roof")
  for x in (-1.55,1.55):
   beam("mill_diagonal_brace",(x,.55,1.42),(x,1.9,1.42),.075,"wood2",8)
  cyl_z("mill_wheel_outer",(2.05,1.12,-.18),.78,.13,"wood2",24)
  cyl_z("mill_wheel_inner",(2.05,1.12,-.18),.58,.15,"wood",24)
  cyl_z("mill_wheel_hub",(2.05,1.12,-.18),.19,.2,"gold",16)
  for i in range(12):
   a=math.tau*i/12
   beam("mill_wheel_spoke_"+str(i),(2.05+math.cos(a)*.18,1.12+math.sin(a)*.18,-.28),(2.05+math.cos(a)*.68,1.12+math.sin(a)*.68,-.28),.045,"cream",6)
 elif kind=="farm":
  for row in range(4):
   z=-2.15+row*.82
   box("irrigation_bed_"+str(row),(0,.22,z),(4.9,.12,.62),"sand")
   box("furrow_water_"+str(row),(0,.295,z),(4.55,.025,.10),"water")
  for x in (-2.48,2.48):
   box("field_border_"+str(x),(x,.25,0),(.18,.22,5.4),"light")
  box("irrigation_channel",(2.8,.25,0),(.32,.16,5.1),"water")
  for i in range(5):
   box("farm_store_sack",(1.85,.48,-1.45+i*.58),(.48,.46,.42),"cream")
 elif kind.endswith("_mine"):
  for x in (-.88,.88):
   box("mine_portal_foot_"+str(x),(x,.20,1.18),(.34,.26,.38),"stone")
  box("mine_portal_header",(0,1.92,1.22),(2.35,.24,.34),"wood2")
  for i in range(4):
   beam("mine_support_brace_"+str(i),(-.78+i*.52,.42,1.16),(-.78+i*.52,1.72,1.16),.055,"wood",8)
  ore_color={"gold_mine":"gold","silver_mine":"silver","iron_mine":"iron"}[kind]
  for i in range(9):
   a=math.tau*i/9
   ball("ore_cluster_"+str(i),(math.cos(a)*1.5,.58,1.68+math.sin(a)*.48),(.18,.22,.20),ore_color)

 surface_detail(kind)
 scene.export(os.path.join(OUT,kind+".glb"))
BUILDINGS=("citadel","lumber","farm","iron_mine","silver_mine","gold_mine","barracks","cavalry","archery","siege_workshop","market","academy","commander_hall","spy_tower","hospital","military_camp","gate","clan_hall","food_store","wood_store","iron_store","silver_store","gold_store","weapon_forge","war_hall","tower","storehouse","well")
for k in BUILDINGS:
 build(k);print("generated",k)
