#!/usr/bin/env python3
"""Persia Strategy — stylized Persian GLB buildings (mobile-readable silhouettes)."""
import os, math, random
import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFilter
from trimesh.visual.material import PBRMaterial

OUT = os.path.join(os.path.dirname(__file__), "..", "Godot", "assets", "models")
os.makedirs(OUT, exist_ok=True)
C = {
    "sand": (164, 139, 102, 255), "cream": (190, 177, 150, 255), "stone": (112, 111, 105, 255),
    "light": (164, 160, 148, 255), "dark": (43, 40, 36, 255), "turq": (29, 100, 103, 255),
    "turq2": (49, 128, 126, 255), "gold": (169, 128, 56, 255), "wood": (90, 58, 39, 255),
    "wood2": (135, 91, 54, 255), "roof": (111, 57, 43, 255), "red": (132, 58, 46, 255),
    "water": (42, 128, 154, 255), "crop": (174, 158, 76, 255), "green": (119, 143, 62, 255),
    "iron": (79, 87, 89, 255), "silver": (177, 190, 197, 255),
}
TEX = {}

def _make_texture(kind, seed):
    rng = random.Random(seed)
    size = 256
    im = Image.new("RGB", (size, size), (130, 120, 105))
    d = ImageDraw.Draw(im)
    if kind == "stone":
        for y in range(-8, size, 36):
            off = 0 if (y // 36) % 2 == 0 else 24
            for x in range(-off, size, 64):
                c = rng.randint(100, 160)
                d.rectangle((x + 2, y + 2, x + 60, y + 32), fill=(c, int(c * 0.98), int(c * 0.9)), outline=(70, 68, 62))
    elif kind == "wood":
        for y in range(0, size, 28):
            c = rng.randint(70, 140)
            d.rectangle((0, y, size, y + 26), fill=(c, int(c * 0.67), int(c * 0.43)), outline=(50, 35, 25))
    elif kind == "turq":
        for y in range(0, size, 48):
            for x in range(0, size, 48):
                c = rng.randint(70, 140)
                d.rectangle((x + 2, y + 2, x + 44, y + 44), fill=(30, c, int(c * 0.98)), outline=(200, 170, 110))
    elif kind == "roof":
        for y in range(-10, size, 32):
            for x in range(-10, size, 32):
                c = rng.randint(90, 150)
                d.ellipse((x, y, x + 28, y + 28), fill=(c, int(c * 0.5), int(c * 0.4)), outline=(60, 40, 35))
    else:
        for _ in range(4000):
            x, y = rng.randrange(size), rng.randrange(size)
            c = rng.randint(120, 200)
            d.point((x, y), fill=(c, int(c * 0.85), int(c * 0.65)))
    return im.filter(ImageFilter.GaussianBlur(0.2))

for i, k in enumerate(("stone", "wood", "turq", "roof", "sand")):
    TEX[k] = _make_texture(k, 200 + i * 17)
MAT_KIND = {
    "stone": "stone", "light": "stone", "cream": "sand", "sand": "sand", "dark": "stone",
    "turq": "turq", "turq2": "turq", "gold": "stone", "wood": "wood", "wood2": "wood",
    "roof": "roof", "red": "roof", "water": "turq", "crop": "sand", "green": "sand",
    "iron": "stone", "silver": "stone",
}
scene = None

def add(m, n, c):
    ext = np.maximum(np.asarray(m.bounds[1] - m.bounds[0], dtype=float), 1e-4)
    axes = np.argsort(ext)[-2:]
    uv = (np.asarray(m.vertices[:, axes]) - np.asarray(m.bounds[0])[axes]) / ext[axes]
    mk = MAT_KIND.get(c, "stone")
    mat = PBRMaterial(
        name=c, baseColorFactor=C[c], baseColorTexture=TEX[mk],
        metallicFactor=0.15 if c in ("gold", "iron", "silver") else 0.02,
        roughnessFactor=0.4 if c in ("gold", "silver") else 0.8,
    )
    m.visual = trimesh.visual.TextureVisuals(uv=uv, material=mat)
    scene.add_geometry(m, node_name=n, geom_name=n)

def box(n, p, s, c):
    m = trimesh.creation.box(extents=s)
    m.apply_translation(p)
    add(m, n, c)

def cyl(n, p, r, h, c, k=12):
    m = trimesh.creation.cylinder(radius=r, height=h, sections=k)
    m.apply_transform(trimesh.transformations.rotation_matrix(-math.pi / 2, [1, 0, 0]))
    m.apply_translation(p)
    add(m, n, c)

def cyl_z(n, p, r, h, c, k=12):
    m = trimesh.creation.cylinder(radius=r, height=h, sections=k)
    m.apply_translation(p)
    add(m, n, c)

def cone(n, p, r, h, c, k=10):
    m = trimesh.creation.cone(radius=r, height=h, sections=k)
    m.apply_transform(trimesh.transformations.rotation_matrix(-math.pi / 2, [1, 0, 0]))
    m.apply_translation(p)
    add(m, n, c)

def ball(n, p, s, c):
    m = trimesh.creation.icosphere(subdivisions=1)
    m.apply_scale(s)
    m.apply_translation(p)
    add(m, n, c)

def roof_py(n, x, y, z, w, d, h, c):
    v = np.array([[x - w / 2, y, z - d / 2], [x + w / 2, y, z - d / 2], [x + w / 2, y, z + d / 2], [x - w / 2, y, z + d / 2], [x, y + h, z]])
    f = np.array([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4], [0, 3, 2], [0, 2, 1]])
    add(trimesh.Trimesh(vertices=v, faces=f), n, c)

def gable(n, x, y, z, w, d, h, c):
    v = np.array([
        [x - w / 2, y, z - d / 2], [x + w / 2, y, z - d / 2], [x, y + h, z - d / 2],
        [x - w / 2, y, z + d / 2], [x + w / 2, y, z + d / 2], [x, y + h, z + d / 2],
    ])
    f = np.array([[0, 1, 2], [3, 5, 4], [0, 2, 5], [0, 5, 3], [1, 4, 5], [1, 5, 2], [0, 3, 4], [0, 4, 1]])
    add(trimesh.Trimesh(vertices=v, faces=f), n, c)

def arch(n, x, y, z, w, h, d, c):
    r = w / 2
    spring = y + h * 0.5
    box(n + "_jl", (x - r + 0.08, y + h * 0.25, z), (0.14, h * 0.5, d), c)
    box(n + "_jr", (x + r - 0.08, y + h * 0.25, z), (0.14, h * 0.5, d), c)
    for i in range(7):
        a = math.pi * i / 6
        m = trimesh.creation.box(extents=(0.16, 0.16, d))
        m.apply_transform(trimesh.transformations.rotation_matrix(-a, [0, 0, 1]))
        m.apply_translation([x + math.cos(a) * r, spring + math.sin(a) * h * 0.45, z])
        add(m, n + "_s" + str(i), c)

def foundation(n):
    box(n + "_foot", (0, 0.14, 0), (5.2, 0.28, 4.8), "dark")
    box(n + "_plinth", (0, 0.34, 0), (4.9, 0.14, 4.5), "cream")

def persian_dome(n, x, y, z, r, h, base="turq"):
    profile = [(0, 0), (0.8, 0.08), (1.0, 0.35), (0.88, 0.7), (0.5, 1.05), (0.15, 1.35), (0, 1.5)]
    verts, faces, seg = [], [], 24
    for rr, yy in profile:
        for i in range(seg):
            a = math.tau * i / seg
            verts.append([x + math.cos(a) * r * rr, y + h * yy, z + math.sin(a) * r * rr])
    for j in range(len(profile) - 1):
        for i in range(seg):
            a, b = j * seg + i, j * seg + (i + 1) % seg
            c, d = (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i
            faces.extend([[a, b, c], [a, c, d]])
    add(trimesh.Trimesh(vertices=np.asarray(verts), faces=np.asarray(faces), process=True), n, base)
    cone(n + "_finial", (x, y + h * 1.55, z), r * 0.12, h * 0.25, "gold", 8)

def build(kind):
    global scene
    scene = trimesh.Scene()
    foundation(kind)

    if kind == "citadel":
        box("keep", (0, 1.6, 0), (4.0, 2.4, 3.7), "sand")
        box("keep_top", (0, 2.9, 0), (4.3, 0.22, 4.0), "light")
        box("upper", (0, 3.7, -0.1), (2.9, 1.5, 2.7), "stone")
        box("wing_L", (-2.8, 1.3, 0), (1.5, 1.8, 2.5), "sand")
        box("wing_R", (2.8, 1.3, 0), (1.5, 1.8, 2.5), "sand")
        for x in (-2.0, 2.0):
            for z in (-1.8, 1.8):
                cyl("tw", (x, 2.9, z), 0.7, 2.6, "stone", 12)
                persian_dome("td", x, 4.4, z, 0.65, 0.5, "turq")
        box("iwan", (0, 1.3, 2.1), (2.1, 2.3, 0.8), "stone")
        box("gate", (0, 1.0, 2.65), (1.1, 1.7, 0.12), "dark")
        arch("iwan_arch", 0, 0.35, 2.7, 1.6, 2.0, 0.25, "cream")
        for i in range(5):
            box("st" + str(i), (0, 0.15 + i * 0.07, 2.9 + i * 0.22), (2.5 - i * 0.18, 0.14, 0.35), "light")
        box("kashi", (0, 3.0, 1.9), (3.9, 0.18, 0.1), "turq")
        persian_dome("main_dome", 0, 5.0, -0.1, 1.1, 0.9, "turq")
        persian_dome("sdL", -2.8, 2.5, 0, 0.45, 0.4, "turq")
        persian_dome("sdR", 2.8, 2.5, 0, 0.45, 0.4, "turq")

    elif kind == "barracks":
        box("hall", (0, 1.1, 0), (4.2, 1.7, 2.8), "stone")
        box("course", (0, 0.5, 0), (4.4, 0.2, 3.0), "light")
        for x in (-1.4, 0, 1.4):
            cyl("col", (x, 1.2, 1.5), 0.15, 1.5, "cream", 10)
            cyl("cap", (x, 2.0, 1.5), 0.22, 0.12, "gold", 10)
        roof_py("roof", 0, 2.0, 0, 4.6, 3.3, 1.1, "turq")
        cone("fin", (0, 3.35, 0), 0.22, 0.5, "gold", 8)
        arch("door", 0, 0.35, 1.5, 1.2, 1.6, 0.16, "cream")
        box("door_dark", (0, 0.9, 1.45), (0.6, 1.0, 0.08), "dark")
        for x in (-2.2, 2.2):
            box("rack", (x, 0.95, 0.7), (0.12, 1.4, 0.12), "wood")
            for j in range(3):
                box("sp", (x - 0.15 + j * 0.15, 1.6, 0.7), (0.03, 1.3, 0.03), "wood2")
                cone("tip", (x - 0.15 + j * 0.15, 2.35, 0.7), 0.08, 0.18, "silver", 6)

    elif kind == "tower":
        cyl("shaft", (0, 2.2, 0), 1.15, 3.8, "stone", 16)
        box("base", (0, 0.45, 0), (2.6, 0.5, 2.6), "dark")
        cyl("band", (0, 3.9, 0), 1.25, 0.2, "cream", 16)
        for i in range(8):
            a = math.tau * i / 8
            box("merlon", (math.cos(a) * 1.15, 4.2, math.sin(a) * 1.15), (0.28, 0.4, 0.28), "light")
        persian_dome("cap", 0, 4.35, 0, 0.95, 0.7, "turq")
        box("slit", (0, 2.5, 1.2), (0.15, 0.7, 0.08), "dark")

    elif kind == "gate":
        box("wall_L", (-2.0, 1.5, 0), (1.2, 2.8, 2.2), "stone")
        box("wall_R", (2.0, 1.5, 0), (1.2, 2.8, 2.2), "stone")
        box("lintel", (0, 2.6, 0), (3.2, 0.4, 2.0), "light")
        arch("passage", 0, 0.3, 0, 2.4, 2.4, 1.8, "cream")
        box("door", (0, 1.0, 0.9), (1.6, 1.8, 0.15), "dark")
        for x in (-2.0, 2.0):
            cyl("gt", (x, 3.2, 0), 0.55, 1.6, "stone", 12)
            persian_dome("gd", x, 4.1, 0, 0.5, 0.4, "turq")
        box("kashi", (0, 2.85, 1.1), (3.0, 0.15, 0.1), "turq")

    elif kind == "market":
        box("platform", (0, 0.35, 0), (4.5, 0.3, 3.5), "cream")
        for x in (-1.6, 1.6):
            for z in (-1.2, 1.2):
                cyl("col", (x, 1.3, z), 0.18, 1.8, "cream", 10)
                cyl("cap", (x, 2.25, z), 0.28, 0.12, "gold", 10)
        roof_py("canopy", 0, 2.3, 0, 4.8, 3.8, 0.9, "turq")
        box("stall_L", (-1.5, 0.7, 0), (1.2, 0.6, 1.5), "wood")
        box("stall_R", (1.5, 0.7, 0), (1.2, 0.6, 1.5), "wood2")
        for i in range(4):
            ball("goods", (-1.5 + (i % 2) * 0.4, 1.15, -0.3 + (i // 2) * 0.5), (0.2, 0.18, 0.2), "gold" if i % 2 else "red")

    elif kind == "storehouse":
        box("body", (0, 1.0, 0), (3.6, 1.6, 3.0), "sand")
        box("plinth", (0, 0.4, 0), (3.9, 0.25, 3.3), "stone")
        box("roof", (0, 1.95, 0), (3.9, 0.25, 3.3), "roof")
        box("door", (0, 0.85, 1.55), (0.9, 1.3, 0.1), "dark")
        box("band", (0, 1.5, 1.52), (3.2, 0.12, 0.08), "turq")

    elif kind == "lumber":
        box("mill", (0, 1.0, 0), (3.4, 1.4, 2.5), "wood")
        gable("roof", 0, 1.75, 0, 3.9, 3.0, 1.1, "roof")
        cyl_z("wheel", (2.0, 1.1, -0.2), 0.75, 0.12, "wood2", 16)

    elif kind == "farm":
        box("house", (0, 0.95, 0.2), (2.6, 1.4, 2.2), "sand")
        roof_py("rf", 0, 1.7, 0.2, 3.1, 2.7, 0.9, "red")
        for row in range(4):
            z = -2.2 + row * 0.8
            box("furrow", (0, 0.25, z), (4.5, 0.15, 0.55), "dark")
            for col in range(5):
                cone("crop", (-1.6 + col * 0.8, 0.55, z), 0.1, 0.45, "crop", 6)
        box("canal", (2.5, 0.22, 0), (0.35, 0.12, 4.5), "water")

    elif kind.endswith("_mine"):
        metal = {"iron": "iron", "silver": "silver", "gold": "gold"}.get(kind.split("_")[0], "iron")
        box("rock_L", (-1.0, 1.0, -0.2), (1.6, 1.8, 2.3), "stone")
        box("rock_R", (1.0, 1.0, -0.2), (1.6, 1.8, 2.3), "light")
        box("portal", (0, 0.85, 1.0), (1.2, 1.5, 0.1), "dark")
        for x, z in [(-1.4, 1.4), (1.4, 1.5)]:
            ball("ore", (x, 0.55, z), (0.35, 0.28, 0.32), metal)

    elif kind == "well":
        cyl("rim", (0, 0.55, 0), 0.9, 0.7, "stone", 16)
        cyl("water", (0, 0.45, 0), 0.7, 0.35, "water", 12)
        box("post_L", (-0.7, 1.3, 0), (0.12, 1.2, 0.12), "wood")
        box("post_R", (0.7, 1.3, 0), (0.12, 1.2, 0.12), "wood")
        box("beam", (0, 1.95, 0), (1.6, 0.12, 0.12), "wood2")

    elif kind in ("academy", "commander_hall", "clan_hall", "war_hall"):
        box("body", (0, 1.2, 0), (3.8, 1.8, 3.0), "stone")
        roof_py("rf", 0, 2.2, 0, 4.3, 3.5, 1.0, "turq")
        arch("entry", 0, 0.4, 1.55, 1.3, 1.7, 0.18, "cream")
        persian_dome("dome", 0, 3.3, 0, 0.7, 0.55, "turq")

    elif kind in ("archery", "cavalry", "siege_workshop", "weapon_forge", "military_camp"):
        box("body", (0, 1.0, 0), (3.5, 1.5, 2.6), "stone")
        gable("rf", 0, 1.85, 0, 4.0, 3.0, 1.0, "roof")
        arch("entry", 0, 0.35, 1.35, 1.1, 1.5, 0.15, "cream")
        if kind == "weapon_forge":
            box("chimney", (-1.2, 2.2, -0.5), (0.45, 1.4, 0.45), "dark")

    elif kind in ("food_store", "wood_store", "iron_store", "silver_store", "gold_store"):
        box("body", (0, 0.95, 0), (3.2, 1.5, 2.8), "sand")
        box("roof", (0, 1.85, 0), (3.5, 0.22, 3.1), "roof")
        box("door", (0, 0.8, 1.45), (0.8, 1.2, 0.08), "dark")

    elif kind == "hospital":
        box("body", (0, 1.1, 0), (3.6, 1.6, 2.8), "cream")
        roof_py("rf", 0, 2.0, 0, 4.0, 3.2, 0.9, "turq")
        box("cross_h", (0, 2.5, 1.5), (0.6, 0.12, 0.08), "red")
        box("cross_v", (0, 2.5, 1.5), (0.12, 0.6, 0.08), "red")

    elif kind == "spy_tower":
        cyl("shaft", (0, 2.0, 0), 0.85, 3.4, "stone", 14)
        box("lookout", (0, 3.9, 0), (2.0, 0.5, 2.0), "light")
        persian_dome("cap", 0, 4.4, 0, 0.7, 0.5, "turq")

    else:
        box("body", (0, 1.0, 0), (3.2, 1.4, 2.6), "sand")
        roof_py("rf", 0, 1.8, 0, 3.6, 2.9, 0.85, "roof")

    scene.export(os.path.join(OUT, kind + ".glb"))

BUILDINGS = (
    "citadel", "lumber", "farm", "iron_mine", "silver_mine", "gold_mine",
    "barracks", "cavalry", "archery", "siege_workshop", "market", "academy",
    "commander_hall", "spy_tower", "hospital", "military_camp", "gate", "clan_hall",
    "food_store", "wood_store", "iron_store", "silver_store", "gold_store",
    "weapon_forge", "war_hall", "tower", "storehouse", "well",
)
if __name__ == "__main__":
    for k in BUILDINGS:
        build(k)
        print("generated", k)
