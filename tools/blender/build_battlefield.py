"""청운문 전장 3D 배경 생성기 (Blender bpy, 무료).

실행: python3.11 -m venv ... && pip install bpy==4.2.0
      bpyenv/bin/python tools/blender/build_battlefield.py godot/assets/env/battlefield.glb

좌표: 전투 격자 8x8, 타일 1칸 = 1m. Blender (x, -y) → Godot (x, z).
타일 (gx, gy)의 중심 = Godot (gx+0.5, 0, gy+0.5).
"""
import bpy, bmesh, math, random, sys
from mathutils import Vector, noise

OUT = sys.argv[-1] if sys.argv[-1].endswith('.glb') else 'battlefield.glb'
N = 8
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

MATS = {}
def mat(name, rgb, rough=0.9, emit=None):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*rgb, 1)
    b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = 2.0
    MATS[name] = m
    return m

def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)

def box(name, loc, size, m, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        mod = o.modifiers.new('bev', 'BEVEL'); mod.width = bevel; mod.segments = 1
        bpy.ops.object.modifier_apply(modifier='bev')
    o.data.materials.append(m)
    return o

def cyl(name, loc, r, h, m, verts=8, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc)
    o = bpy.context.object; o.name = name; o.data.materials.append(m)
    return o

def rock(name, loc, s, m, seed):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=loc)
    o = bpy.context.object; o.name = name
    for v in o.data.vertices:
        n = noise.noise(v.co * 1.7 + Vector((seed, seed * .3, 0)))
        v.co *= 1 + 0.35 * n
    o.scale = s
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.shade_flat()
    o.data.materials.append(m)
    return o

def cone_mtn(name, loc, r, h, m, snow, seed):
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r, depth=h, location=(loc[0], loc[1], h / 2 + loc[2]))
    o = bpy.context.object; o.name = name
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.subdivide(number_cuts=3); bpy.ops.object.mode_set(mode='OBJECT')
    for v in o.data.vertices:
        k = noise.noise(v.co * .25 + Vector((seed, 0, 0)))
        v.co.x += k * r * .25; v.co.y += k * r * .25; v.co.z += k * h * .08
    bpy.ops.object.shade_flat()
    o.data.materials.append(m)
    o.data.materials.append(snow)
    for p in o.data.polygons:
        if p.center.z > h * 0.18:
            p.material_index = 1
    return o

# ---------- 재질 ----------
STONE = [mat(f'stone{i}', srgb(c)) for i, c in enumerate(['#7d827a', '#71766f', '#868a7f', '#7f7a6d'])]
STONE_D = mat('stone_dark', srgb('#5f665f'))
CLIFF = mat('cliff', srgb('#6c6a5c'))
CLIFF2 = mat('cliff2', srgb('#55584c'))
GRASS = mat('grass', srgb('#5d7a3c'))
GRASS2 = mat('grass2', srgb('#58783a'))
RED = mat('lacquer', srgb('#a3302a'), 0.6)
ROOF = mat('roof', srgb('#2f3a40'), 0.7)
GOLD = mat('gold', srgb('#d4a64a'), 0.4)
WOOD = mat('wood', srgb('#5a3a26'))
PINE = mat('pine', srgb('#2f5a3a'))
PINE2 = mat('pine2', srgb('#3e7046'))
SAKURA = [mat('sakura0', srgb('#f2a7b8')), mat('sakura1', srgb('#e98aa2')), mat('sakura2', srgb('#ffd0da'))]
MTN = [mat('mtn0', srgb('#5f8f8a')), mat('mtn1', srgb('#4b7a78')), mat('mtn2', srgb('#7aa6a0'))]
SNOW = mat('snow', srgb('#e6efe9'))
LAMP = mat('lamp', srgb('#ffd890'), 0.5, emit=srgb('#ffb050'))
BAMBOO = mat('bamboo', srgb('#5c9a4a'))

# ---------- 석판 광장 (8x8 타일) ----------
for gx in range(N):
    for gy in range(N):
        h = 0.18 + random.uniform(-.015, .015)
        m = STONE[(gx * 3 + gy * 5 + random.randint(0, 1)) % 4]
        box(f'tile_{gx}_{gy}', (gx + .5, -(gy + .5), -h / 2), (.95, .95, h), m, bevel=.03)
# 이음매(줄눈)
box('grout', (N / 2, -N / 2, -.2), (N + .02, N + .02, .2), STONE_D)
# 광장 테두리 연석
for i in range(N):
    for (x, y, sx, sy) in [(i + .5, .15, 1, .3), (i + .5, -N - .15, 1, .3), (-.15, -(i + .5), .3, 1), (N + .15, -(i + .5), .3, 1)]:
        box('curb', (x, y, -.05), (sx * .98, sy, .14), STONE_D, bevel=.02)

# ---------- 대지와 절벽 ----------
box('plateau', (N / 2, -N / 2, -1.6), (N + 5, N + 5, 2.8), CLIFF)
for i in range(46):
    a = i / 46 * math.tau
    r = (N + 5) / 2 * 1.02
    x = N / 2 + math.cos(a) * r * random.uniform(.92, 1.05)
    y = -N / 2 + math.sin(a) * r * random.uniform(.92, 1.05)
    rock('cliffrock', (x, y, -1.4 - random.uniform(0, 1.2)), (random.uniform(.9, 1.6), random.uniform(.9, 1.6), random.uniform(1.2, 2.0)), random.choice([CLIFF, CLIFF2]), i)
# 잔디 띠
for (x, y, sx, sy) in [(N / 2, 1.6, N + 5, 2.6), (N / 2, -N - 1.6, N + 5, 2.6), (-1.6, -N / 2, 2.6, N + .6), (N + 1.6, -N / 2, 2.6, N + .6)]:
    box('grassband', (x, y, -.16), (sx, sy, .1), GRASS)
for i in range(40):
    x = random.uniform(-2.3, N + 2.3); y = random.uniform(-N - 2.3, 2.3)
    if -0.4 < x < N + .4 and -N - .4 < y < .4: continue
    box('tuft', (x, y, -.1), (.18, .18, random.uniform(.05, .12)), random.choice([GRASS, GRASS2]), rot=(0, 0, random.uniform(0, 3)))

# ---------- 산문 (뒤쪽 모서리) ----------
def gate(cx, cy, rot):
    parts = []
    for dx in (-1.3, 1.3):
        parts.append(cyl('pillar', (dx, 0, 1.25), .14, 2.5, RED))
        parts.append(cyl('base', (dx, 0, .12), .24, .24, STONE_D, verts=8))
    parts.append(box('beam', (0, 0, 2.2), (3.2, .22, .22), RED))
    parts.append(box('beam2', (0, 0, 2.55), (3.4, .26, .18), RED))
    parts.append(box('plaque', (0, .14, 2.05), (.9, .06, .34), GOLD))
    parts.append(box('roof1', (0, 0, 2.85), (4.2, 1.3, .22), ROOF))
    parts.append(box('roof2', (0, 0, 3.05), (3.4, 1.0, .2), ROOF))
    parts.append(box('ridge', (0, 0, 3.22), (3.0, .2, .14), ROOF))
    for s in (-1, 1):
        parts.append(box('eave', (s * 2.15, 0, 2.98), (.3, 1.3, .12), ROOF, rot=(0, s * -.5, 0)))
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    for p in bpy.context.selected_objects:
        p.select_set(p in parts)
    bpy.ops.object.join()
    g = bpy.context.object; g.name = 'gate'
    g.location = (cx, cy, 0); g.rotation_euler = (0, 0, rot)
    return g

bpy.ops.object.select_all(action='DESELECT')
gate(-1.9, 1.9, math.radians(-45))

# 산문 계단
for i in range(4):
    box('step', (-1.1 - i * .35, 1.1 + i * .35, -.15 + i * .12), (2.8, .5, .2), STONE[1], rot=(0, 0, math.radians(-45)), bevel=.02)

# ---------- 석등 ----------
def lantern(x, y):
    box('l_base', (x, y, .1), (.4, .4, .2), STONE_D)
    cyl('l_post', (x, y, .5), .1, .6, STONE[0], verts=6)
    box('l_light', (x, y, .92), (.34, .34, .26), LAMP)
    box('l_cap', (x, y, 1.12), (.5, .5, .12), STONE_D)
    cyl('l_top', (x, y, 1.24), .12, .14, STONE_D, verts=6, r2=0)
for (x, y) in [(-.9, .9), (N + .9, .9), (-.9, -N - .9)]:
    lantern(x, y)

# ---------- 소나무 ----------
def pine(x, y, s):
    cyl('trunk', (x, y, .7 * s), .13 * s, 1.4 * s, WOOD, verts=6)
    for i, (r, z) in enumerate([(1.0, 1.5), (.8, 2.0), (.55, 2.45)]):
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=r * s, depth=.55 * s, location=(x + (i - 1) * .15 * s, y, z * s))
        o = bpy.context.object; o.data.materials.append(random.choice([PINE, PINE2])); o.scale.z = .7
for (x, y, s) in [(N + 2.2, 1.6, 1.2), (N + 3.0, -1.5, 1.0), (N + 2.6, -4.5, 1.3), (-2.8, 2.8, 1.0)]:
    pine(x, y, s)

# ---------- 벚나무 (왼쪽 모서리) ----------
def sakura(x, y):
    cyl('s_trunk', (x, y, .9), .18, 1.8, WOOD, verts=6)
    box('s_branch', (x + .4, y, 1.7), (.9, .14, .14), WOOD, rot=(0, -.6, 0))
    for i in range(22):
        a = random.uniform(0, math.tau); r = random.uniform(.2, 1.4)
        rock('blossom', (x + math.cos(a) * r, y + math.sin(a) * r, 2.1 + random.uniform(-.3, .6)), (.55, .55, .45), random.choice(SAKURA), i + 100)
sakura(-2.4, -N - 1.6)
sakura(N + 3.2, 2.0)

# ---------- 대나무 숲 ----------
for i in range(26):
    x = random.uniform(-5, -2.6); y = random.uniform(-N + 1, -1)
    h = random.uniform(3, 5.5)
    cyl('bamboo', (x, y, h / 2), .06, h, BAMBOO, verts=5)

# ---------- 바위 장애물 자리 표시는 게임에서 배치 ----------

# ---------- 원경 산맥 ----------
for i in range(34):
    a = math.radians(random.uniform(95, 265))  # 화면 뒤쪽 반원
    d = random.uniform(24, 46)
    x = N / 2 + math.cos(a + math.radians(-45)) * d
    y = -N / 2 + math.sin(a + math.radians(-45)) * d
    h = random.uniform(8, 20)
    cone_mtn('mtn', (x, y, -14), random.uniform(5, 10), h + 14, random.choice(MTN), SNOW, i)
# 아래 구름바다 판
box('cloudsea', (N / 2, -N / 2, -9), (160, 160, .2), mat('cloudsea', srgb('#cfe1dc'), 1.0))

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True)
print('EXPORTED', OUT)
