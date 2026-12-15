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
 elif kind=="adobe":
  for y in range(0,size,38):
   off=0 if (y//38)%2==0 else 42
   for x in range(-off,size,84):
    c=rng.randint(145,190); d.rectangle((x+2,y+2,x+80,y+35),fill=(c,int(c*.68),int(c*.48)),outline=(110,72,52),width=2)
 elif kind=="roof":
  for y in range(-20,size,42):
   for x in range(-30,size,42):
    c=rng.randint(86,150); d.rounded_rectangle((x+2,y+2,x+38,y+40),radius=9,fill=(c,int(c*.52),int(c*.39)),outline=(65,42,36),width=3)
 elif kind=="wood":
  for y in range(0,size,32):
   c=rng.randint(75,150); d.rectangle((0,y,size,y+29),fill=(c,int(c*.67),int(c*.43)),outline=(53,37,27),width=2)
 elif kind=="turq":
  for y in range(0,size,64):
   for x in range(0,size,64):
    c=rng.randint(65,145); d.rectangle((x+3,y+3,x+61,y+61),fill=(30,c,int(c*.98)),outline=(205,177,116),width=4)
 elif kind=="sand":
  for _ in range(8000):
   x=rng.randrange(size);y=rng.randrange(size);c=rng.randint(130,205)
   d.point((x,y),fill=(c,int(c*.82),int(c*.63)))
 elif kind=="iron":
  for _ in range(5000):
   x=rng.randrange(size);y=rng.randrange(size);c=rng.randint(55,145)
   d.ellipse((x,y,x+2,y+2),fill=(c,c,c))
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
 cyl(n+"_neck_ring",(x,y+h*.09,z),r*.82,.09,"gold",24)
 cone(n+"_finial",(x,y+h*1.66,z),r*.12,h*.28,"gold",12)
def stepped_octagon(n,x,y,z,r,h,c):
 cyl(n+"_lower",(x,y+h*.28,z),r,h*.56,c,8)
 cyl(n+"_cornice",(x,y+h*.58,z),r*1.12,h*.12,"light",8)
 cyl(n+"_upper",(x,y+h*.77,z),r*.91,h*.34,c,8)
def surface_detail(kind):
 if kind in ("citadel","barracks","farm","lumber"):
  for y in (.58,.78,1.02):
   box(kind+"_masonry_course",(0,y,1.79 if kind=="citadel" else 1.31),(3.25,.055,.075),"light")
def build(kind):
 global scene
 scene=trimesh.Scene();foundation(kind)
 if kind=="citadel":
  box("keep",(0,1.65,0),(4.1,2.45,3.85),"sand")
  box("keep_cornice",(0,2.92,0),(4.45,.24,4.15),"light")
  box("upper_keep",(0,3.75,-.08),(2.95,1.65,2.85),"stone")
  box("left_wing",(-2.85,1.35,0),(1.55,1.85,2.65),"sand")
  box("right_wing",(2.85,1.35,0),(1.55,1.85,2.65),"sand")
  for x in (-2.05,2.05):
   for z in (-1.85,1.85):
    cyl("tower",(x,2.95,z),.72,2.75,"stone",12)
    persian_dome("tower_dome",x,4.55,z,.68,.55,"turq")
  box("gatehouse",(0,1.35,2.15),(2.15,2.45,.85),"stone")
  box("gate_dark",(0,1.05,2.72),(1.15,1.85,.14),"dark")
  arch("gate_arch",0,.4,2.78,1.65,2.15,.28,"cream")
  for i in range(5):
   box("stair"+str(i),(0,.18+i*.08,2.95+i*.24),(2.6-i*.2,.16,.38),"light")
  box("tile_band",(0,3.05,1.95),(4.0,.2,.1),"turq")
  stepped_octagon("central_dome_drum",0,4.72,-.08,1.05,.85,"light")
  persian_dome("central_persian_dome",0,5.1,-.08,1.15,.95,"turq")
  persian_dome("side_dome_L",-2.85,2.55,0,.48,.42,"turq")
  persian_dome("side_dome_R",2.85,2.55,0,.48,.42,"turq")
 elif kind=="lumber":
  box("mill_body",(0,1,0),(3.45,1.35,2.55),"wood")
  gable("roof",0,1.78,0,4,3.15,1.18,"roof")
  cyl_z("mill_wheel",(2.05,1.12,-.18),.78,.13,"wood2",24)
 elif kind=="farm":
  box("house",(0,.95,.2),(2.7,1.45,2.3),"sand")
  roof("adobe_roof",0,1.75,.2,3.25,2.85,.95,"red")
  for row in range(4):
   z=-2.25+row*.82;box("furrow",(0,.28,z),(4.6,.18,.58),"dark")
 elif kind.endswith("_mine"):
  ore=kind.split("_")[0];metal={"iron":"iron","silver":"silver","gold":"gold"}.get(ore,"iron")
  box("rock_left",(-1,1,-.3),(1.65,1.9,2.4),"stone")
  box("entrance",(0,.83,1),(1.25,1.5,.1),"dark")
  for x,z in [(-1.55,1.4),(1.35,1.45)]:ball("ore_vein",(x,.55,z),(.42,.32,.38),metal)
 elif kind=="barracks":
  box("hall",(0,1.05,0),(3.8,1.55,2.75),"stone")
  roof("turquoise_roof",0,1.92,0,4.35,3.25,1.15,"turq")
  arch("entry",0,.38,1.48,1.25,1.65,.18,"cream")
 else:
  box("body",(0,1.0,0),(3.2,1.4,2.6),"sand")
  roof("roof",0,1.8,0,3.6,2.9,.9,"roof")
 surface_detail(kind)
 scene.export(os.path.join(OUT,kind+".glb"))
BUILDINGS=("citadel","lumber","farm","iron_mine","silver_mine","gold_mine","barracks","cavalry","archery","siege_workshop","market","academy","commander_hall","spy_tower","hospital","military_camp","gate","clan_hall","food_store","wood_store","iron_store","silver_store","gold_store","weapon_forge","war_hall","tower","storehouse","well")
for k in BUILDINGS:
 build(k);print("generated",k)
