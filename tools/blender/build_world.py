"""천하 동부 대륙 3D 월드 생성기 (Blender bpy, 무료).

출력:
  godot/assets/world/world.glb      — 지형 + 물 + 숲 + 거점 구조물
  godot/assets/world/world.json     — 높이맵(Godot 좌표), 거점 위치
좌표 변환: Blender (x, y, z) → Godot (x, z, -y)
"""
import bpy, bmesh, math, random, json, sys, os
from mathutils import Vector, noise

OUT = sys.argv[-1] if sys.argv[-1].endswith('.glb') else 'world.glb'
random.seed(11)
SIZE, RES = 200.0, 161          # 200m 정사각, 1.25m 격자
STEP = SIZE / (RES - 1)

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------- 재질 ----------------
MATS = {}
def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)
def mat(name, hexc, rough=.85, alpha=None, emit=None):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*srgb(hexc), 1)
    b.inputs['Roughness'].default_value = rough
    if alpha is not None:
        b.inputs['Alpha'].default_value = alpha
        m.blend_method = 'BLEND'
        try: m.surface_render_method = 'BLENDED'
        except Exception: pass
    if emit:
        b.inputs['Emission Color'].default_value = (*srgb(emit), 1); b.inputs['Emission Strength'].default_value = 3
    MATS[name] = m; return m

def vcol_mat():
    m = bpy.data.materials.new('terrain'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    ca = nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'Col'
    nt.links.new(ca.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = .95
    return m

M = {k: mat(k, v) for k, v in {
    'plaster': '#e6dfcf', 'plaster2': '#d8cdb6', 'wood': '#6a4428', 'wood2': '#4a2e1c', 'beam': '#8a3a26',
    'roof': '#3a4650', 'roof2': '#5a3a2a', 'roofg': '#4a6a5a', 'roofr': '#6a1a1a', 'gold': '#d4a64a',
    'stone': '#8a8a80', 'stone2': '#6e6e66', 'stone3': '#9a968a', 'darkstone': '#3e3a40', 'redstone': '#5a3034',
    'lacquer': '#a3302a', 'pine': '#2e5a3a', 'pine2': '#3c6c42', 'leaf': '#4f7f3a', 'leaf2': '#678f40',
    'sakura': '#f0a8b8', 'sakura2': '#e88aa2', 'trunk': '#5a3a26', 'snowcap': '#eef2f2', 'cloth': '#c8b890',
    'cloth_r': '#8a1a1a', 'cloth_b': '#2a3a6a', 'thatch': '#a08a58', 'dirt': '#8a7458', 'bamboo': '#5c9a4a',
}.items()}
M['lamp'] = mat('lamp', '#ffe0a0', .5, emit='#ffb050')
M['water'] = mat('water', '#3c7f9a', .1, alpha=.72)

class Part:
    def __init__(s, v=None, f=None, m=None): s.v = v or []; s.f = f or []; s.m = m or []
    def add(s, o):
        n = len(s.v); s.v += o.v; s.f += [tuple(i + n for i in fc) for fc in o.f]; s.m += o.m; return s
    def xf(s, mat):
        s.v = [mat @ v for v in s.v]; return s
    @property
    def location(s): return s
from mathutils import Matrix, Euler
def MX(loc=(0, 0, 0), rot=(0, 0, 0)): return Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
def join(parts):
    p = Part()
    for o in parts: p.add(o)
    return p
def place(p, loc, rot=(0, 0, 0)): return p.xf(MX(loc, rot))
def box(loc, size, m, rot=(0, 0, 0), bevel=0):
    sx, sy, sz = [c / 2 for c in size]
    v = [Vector((x * sx, y * sy, z * sz)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return Part(v, f, [m] * 6).xf(MX(loc, rot))
def cyl(loc, r, h, m, v=10, r2=None, rot=(0, 0, 0)):
    r2 = r if r2 is None else r2
    vs = []; fs = []
    for i in range(v):
        a = i / v * math.tau; vs += [Vector((math.cos(a) * r, math.sin(a) * r, -h / 2)), Vector((math.cos(a) * r2, math.sin(a) * r2, h / 2))]
    for i in range(v):
        j = (i + 1) % v; fs.append((2 * i, 2 * j, 2 * j + 1, 2 * i + 1))
    fs.append(tuple(2 * i for i in reversed(range(v))))
    if r2 > 0: fs.append(tuple(2 * i + 1 for i in range(v)))
    return Part(vs, fs, [m] * len(fs)).xf(MX(loc, rot))
_ICO = {}
def ico(loc, r, m, sub=1, sc=(1, 1, 1), jit=.25, seed=0):
    if sub not in _ICO:
        b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=sub, radius=1)
        _ICO[sub] = ([v.co.copy() for v in b.verts], [tuple(v.index for v in f.verts) for f in b.faces]); b.free()
    V, F = _ICO[sub]
    vs = [Vector((c.x * sc[0], c.y * sc[1], c.z * sc[2])) * r * (1 + jit * noise.noise(c * 1.3 + Vector((seed, seed, 0)))) for c in V]
    return Part(vs, list(F), [m] * len(F)).xf(MX(loc))

GROUPS = {}
def grp(name, o):
    GROUPS.setdefault(name, Part()).add(o); return o
def join_all():
    for name, p in GROUPS.items():
        mats = list(dict.fromkeys(p.m))
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in p.v], [], p.f)
        for mm in mats: me.materials.append(mm)
        idx = {mm: i for i, mm in enumerate(mats)}
        me.polygons.foreach_set('material_index', [idx[mm] for mm in p.m])
        me.validate(); me.update()
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)

# ---------------- 지형 높이 ----------------
def fbm(x, y, o=5, s=1.0):
    t, a, f = 0, 1, s
    for i in range(o):
        t += a * noise.noise(Vector((x * f, y * f, i * 7.1))); a *= .5; f *= 2.03
    return t
def smooth(e0, e1, x):
    t = max(0, min(1, (x - e0) / (e1 - e0))); return t * t * (3 - 2 * t)
def river_x(y): return -12 + 16 * math.sin(y * .032) + 6 * math.sin(y * .081)

SITES = {   # 이름: (bx, by, 반경, 평탄 높이 None=자동, 종류)
    'cheongun': (52, 52, 13, None, 'ruins'),
    'bandit':   (8, 72, 12, None, 'fort'),
    'village':  (-24, -6, 13, None, 'village'),
    'alliance': (-62, 30, 14, None, 'alliance'),
    'temple':   (-56, 74, 12, None, 'temple'),
    'camp':     (30, -36, 12, None, 'camp'),
    'castle':   (62, -66, 15, None, 'castle'),
}
def raw_h(x, y):
    h = 3 + fbm(x * .018, y * .018, 4) * 4
    mm = smooth(10, 75, y + .55 * x + fbm(x * .01, y * .01, 2) * 25)
    ridge = 1 - abs(fbm(x * .028, y * .028, 4))
    h += mm * (7 + 15 * ridge * ridge)
    nw = smooth(30, 90, y - .6 * x)   # 북서 설산
    h += nw * (6 + 12 * (1 - abs(fbm(x * .03 + 9, y * .03, 3))))
    sea = smooth(-70, -125, x + y)
    h = h * (1 - sea) + (-7) * sea
    if y < 75:
        d = abs(x - river_x(y)); w = 4 + max(0, -y) * .03
        h = h * (1 - smooth(w + 6, w, d)) + (-1.8) * smooth(w + 6, w, d) if True else h
    # 혈랑성 주변 화산 지대
    h += 6 * math.exp(-((x - 75) ** 2 + (y + 80) ** 2) / 500)
    return h
site_h = {}
for k, (sx, sy, r, fh, kind) in SITES.items():
    site_h[k] = fh if fh is not None else max(1.2, raw_h(sx, sy))
def height(x, y):
    h = raw_h(x, y)
    for k, (sx, sy, r, fh, kind) in SITES.items():
        d = math.hypot(x - sx, y - sy)
        t = smooth(r + 9, r, d)
        h = h * (1 - t) + site_h[k] * t
    return h

ROADS = [('cheongun', 'bandit'), ('cheongun', 'village'), ('village', 'alliance'), ('alliance', 'temple'),
         ('village', 'camp'), ('camp', 'castle'), ('bandit', 'temple')]
def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay; L = dx * dx + dy * dy
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / L)); return math.hypot(ax + dx * t - px, ay + dy * t - py)
def road_d(x, y):
    best = 99
    for a, b in ROADS:
        A, B = SITES[a], SITES[b]
        mx, my = (A[0] + B[0]) / 2 + (B[1] - A[1]) * .12, (A[1] + B[1]) / 2 - (B[0] - A[0]) * .12
        best = min(best, seg_dist(x, y, A[0], A[1], mx, my), seg_dist(x, y, mx, my, B[0], B[1]))
    return best

# ---------------- 지형 메시 ----------------
bm = bmesh.new()
H = [[0.0] * RES for _ in range(RES)]
verts = []
for j in range(RES):
    row = []
    for i in range(RES):
        x = -SIZE / 2 + i * STEP; y = -SIZE / 2 + j * STEP
        z = height(x, y); H[j][i] = z
        row.append(bm.verts.new((x, y, z)))
    verts.append(row)
for j in range(RES - 1):
    for i in range(RES - 1):
        bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
bm.normal_update()
col = bm.loops.layers.color.new('Col')
C = {k: tuple(int(v[i:i + 2], 16) / 255 for i in (1, 3, 5)) for k, v in {'sand': '#c8b484', 'grass': '#6f9447', 'grass2': '#5c8240', 'forest': '#46693a', 'rock': '#7c786c',
     'rock2': '#646058', 'snow': '#e8eef0', 'red': '#6a3a30', 'road': '#a08a64', 'river': '#4a6a5a', 'plaza': '#9a9484'}.items()}
def lerp(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
for f in bm.faces:
    for lp in f.loops:
        v = lp.vert; x, y, z = v.co; nz = v.normal.z
        n = fbm(x * .06, y * .06, 2)
        c = lerp(C['grass'], C['grass2'], .5 + .5 * n)
        if fbm(x * .025 + 3, y * .025, 2) > .15: c = lerp(c, C['forest'], .7)
        if z < 0.6: c = lerp(C['sand'], C['river'], smooth(.6, -1.5, z))
        if nz < .82 or z > 18: c = lerp(c, lerp(C['rock'], C['rock2'], .5 + .5 * n), smooth(.86, .7, nz) if z <= 18 else 1)
        if z > 27 + 4 * n: c = lerp(c, C['snow'], smooth(27, 31, z + 4 * n))
        r = math.hypot(x - 72, y + 74)
        if r < 34: c = lerp(c, C['red'], smooth(34, 18, r))
        rd = road_d(x, y)
        if rd < 2.2 and z > .5: c = lerp(c, C['road'], smooth(2.2, 1.0, rd))
        for k, (sx, sy, rr, fh, kind) in SITES.items():
            if math.hypot(x - sx, y - sy) < rr - 1 and kind in ('ruins', 'alliance', 'castle', 'village'):
                c = lerp(c, C['plaza'], .6)
        lp[col] = (*c, 1)
me = bpy.data.meshes.new('terrain'); bm.to_mesh(me); bm.free()
terrain = bpy.data.objects.new('terrain', me); bpy.context.collection.objects.link(terrain)
me.materials.append(vcol_mat())
me.color_attributes.active_color = me.color_attributes['Col']; me.color_attributes.render_color_index = 0
for p in me.polygons: p.use_smooth = True

# 물
grp('water', box((0, 0, -.45), (SIZE * 2.2, SIZE * 2.2, .2), M['water']))

# ---------------- 구조물 부품 ----------------
def roof(x, y, z, w, d, h, m, rot=0, curl=True, tilt=(0, 0)):
    """기와 지붕: 경사면 2장 + 용마루 + 들린 처마."""
    objs = []
    a = math.atan2(h, d / 2)
    L = math.hypot(h, d / 2) + .3
    for s in (-1, 1):
        objs.append(box((0, s * d / 4, h / 2), (w + .6, L, .18), m, rot=(s * a, 0, 0)))
    objs.append(box((0, 0, h + .08), (w + .2, .3, .22), M['darkstone']))
    if curl:
        for sx in (-1, 1):
            for sy in (-1, 1):
                objs.append(cyl((sx * (w / 2 + .35), sy * (d / 2 + .1), .35), .12, .5, m, v=6, r2=.02, rot=(sy * -.6, sx * .6, 0)))
    return place(join(objs), (x, y, z), (tilt[0], tilt[1], rot))

def house(x, y, z, rot=0, w=4, d=3, h=2.4, rm=None, thatch=False):
    parts = [box((0, 0, h / 2), (w, d, h), M['plaster']),
             box((0, 0, .2), (w + .2, d + .2, .4), M['stone2'])]
    for sx in (-1, 0, 1):
        parts.append(box((sx * (w / 2 - .1), d / 2 + .02, h / 2), (.22, .1, h), M['wood2']))
        parts.append(box((sx * (w / 2 - .1), -d / 2 - .02, h / 2), (.22, .1, h), M['wood2']))
    parts.append(box((0, -d / 2 - .03, h - .2), (w, .1, .22), M['wood2']))
    parts.append(box((0, -d / 2 - .05, .9), (.9, .1, 1.6), M['wood']))
    parts.append(box((w / 4 + .3, -d / 2 - .05, 1.5), (.7, .1, .6), M['wood2']))
    grp('buildings', place(join(parts), (x, y, z), (0, 0, rot)))
    grp('roofs', roof(x, y, z + h, w, d + .8, 1.3, M['thatch'] if thatch else (rm or M['roof']), rot))

def hall(x, y, z, rot=0, w=10, d=6, ruined=False, rm=None):
    parts = [box((0, 0, .5), (w + 2, d + 2, 1), M['stone3'])]
    for i in range(6):
        for s in (-1, 1):
            if ruined and i in (1, 4) and s == 1: continue
            parts.append(cyl((-w / 2 + i * w / 5, s * d / 2, 2.5), .25, 3.2, M['lacquer']))
    if not ruined:
        parts.append(box((0, 0, 2.4), (w - .6, d - .6, 3), M['plaster2']))
        parts.append(box((0, -d / 2 + .25, 2), (2, .1, 2.6), M['wood']))
        parts.append(box((0, -d / 2 - .2, 3.6), (1.6, .1, .6), M['gold']))
    parts.append(box((0, -d / 2 - 1.4, .25), (3, 1.4, .5), M['stone3']))
    grp('buildings', place(join(parts), (x, y, z), (0, 0, rot)))
    if ruined:
        grp('roofs', roof(x - w * .22, y, z + 4.1, w * .55, d + 1.6, 1.8, rm or M['roof'], rot, tilt=(0, .12)))
        for i in range(10):
            grp('rubble', ico((x + random.uniform(-w / 2, w / 2), y + random.uniform(-d / 2, d / 2), z + 1.2), random.uniform(.3, .7), M['stone2'], seed=i))
    else:
        grp('roofs', roof(x, y, z + 3.9, w + 1, d + 2, 2.2, rm or M['roof'], rot))
        grp('deco', box((x, y, z + 6.2), (w * .5, d * .5, .6), M['lacquer'], rot=(0, 0, rot)))
        grp('roofs', roof(x, y, z + 6.5, w * .55, d * .6, 1.4, rm or M['roof'], rot))

def gate(x, y, z, rot=0, w=4.5, m=None, ruined=False):
    parts = []
    for s in (-1, 1):
        parts.append(cyl((s * w / 2, 0, 2.2), .3, 4.4, M['lacquer']))
        parts.append(cyl((s * w / 2, 0, .25), .5, .5, M['stone2'], v=8))
    parts.append(box((0, 0, 3.6), (w + 1.2, .4, .4), M['lacquer']))
    parts.append(box((0, -.25, 3.1), (1.6, .1, .6), M['gold']))
    grp('buildings', place(join(parts), (x, y, z), (0, 0, rot)))
    if ruined: grp('roofs', roof(x, y, z + 3.6, w + 1.6, 2, 1.1, m or M['roof'], rot, tilt=(.25, 0)))
    else: grp('roofs', roof(x, y, z + 4.2, w + 1.6, 2, 1.1, m or M['roof'], rot))

def wall_line(x0, y0, x1, y1, z, h=2.6, m=None, cren=False, broken=()):
    L = math.hypot(x1 - x0, y1 - y0); n = max(1, int(L / 2))
    a = math.atan2(y1 - y0, x1 - x0)
    for i in range(n):
        if i in broken: continue
        t = (i + .5) / n; cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        hh = h * (random.uniform(.35, .7) if broken and (i - 1 in broken or i + 1 in broken) else 1)
        grp('walls', box((cx, cy, z + hh / 2), (L / n + .05, .7, hh), m or M['plaster2'], rot=(0, 0, a)))
        if cren:
            grp('walls', box((cx, cy, z + hh + .3), (L / n * .5, .8, .6), m or M['plaster2'], rot=(0, 0, a)))
        else:
            grp('roofs', box((cx, cy, z + hh + .15), (L / n + .1, 1.1, .3), M['roof'], rot=(0, 0, a)))

def tower(x, y, z, h=8, m=None, rm=None):
    grp('walls', box((x, y, z + h / 2), (3.6, 3.6, h), m or M['darkstone']))
    for sx in (-1, 1):
        for sy in (-1, 1): grp('walls', box((x + sx * 1.5, y + sy * 1.5, z + h + .4), (.7, .7, .8), m or M['darkstone']))
    grp('roofs', roof(x, y, z + h + .8, 3, 3.4, 1.8, rm or M['roofr']))
    grp('deco', box((x, y - 1.85, z + h * .7), (.6, .1, 1), M['lamp']))

def lantern(x, y, z):
    grp('deco', box((x, y, z + .15), (.5, .5, .3), M['stone2']))
    grp('deco', cyl((x, y, z + .7), .12, .8, M['stone3'], v=6))
    grp('deco', box((x, y, z + 1.25), (.42, .42, .35), M['lamp']))
    grp('deco', cyl((x, y, z + 1.6), .45, .35, M['stone2'], v=4, r2=0))

def pagoda(x, y, z, levels=5):
    grp('buildings', box((x, y, z + .5), (6, 6, 1), M['stone3']))
    for i in range(levels):
        s = 4 - i * .55; zz = z + 1 + i * 2.2
        grp('buildings', box((x, y, zz + .9), (s, s, 1.8), M['plaster']))
        for k in range(4):
            a = k * math.pi / 2
            grp('buildings', cyl((x + math.cos(a + .785) * s * .7, y + math.sin(a + .785) * s * .7, zz + .9), .15, 1.8, M['lacquer'], v=6))
        grp('roofs', roof(x, y, zz + 1.8, s + 1.4, s + 1.4, .9, M['roofg']))
    grp('deco', cyl((x, y, z + 1 + levels * 2.2 + 1.2), .12, 2.4, M['gold'], v=6))

def tent(x, y, z, m):
    grp('camp', cyl((x, y, z + 1.3), 2.2, 2.6, m, v=8, r2=.1))
    grp('camp', cyl((x, y, z + 2.9), .06, .8, M['wood'], v=4))

def banner(x, y, z, m):
    grp('camp', cyl((x, y, z + 2.5), .07, 5, M['wood2'], v=5))
    grp('camp', box((x + .6, y, z + 4), (1.2, .05, 1.8), m))

def palisade(cx, cy, z, r, gap_a=0):
    n = int(r * 2 * math.pi / .55)
    for i in range(n):
        a = i / n * math.tau
        if abs(math.atan2(math.sin(a - gap_a), math.cos(a - gap_a))) < .28: continue
        h = random.uniform(2.6, 3.2)
        grp('palisade', cyl((cx + math.cos(a) * r, cy + math.sin(a) * r, z + h / 2), .28, h, M['wood'], v=6))
        grp('palisade', cyl((cx + math.cos(a) * r, cy + math.sin(a) * r, z + h + .2), .28, .4, M['wood2'], v=6, r2=0))

def stone_pad(cx, cy, z, m1, m2):
    for gx in range(8):
        for gy in range(8):
            grp('pads', box((cx - 4 + gx + .5, cy - 4 + gy + .5, z + .02), (.96, .96, .12), m1 if (gx + gy) % 2 else m2))

# ---------------- 나무 ----------------
def pine(x, y, z, s=1):
    grp('trunks', cyl((x, y, z + .9 * s), .18 * s, 1.8 * s, M['trunk'], v=5))
    for i, (r, h) in enumerate([(1.5, 1.8), (1.15, 2.7), (.8, 3.5), (.45, 4.1)]):
        grp('pines', cyl((x, y, z + h * s), r * s, 1.2 * s, M['pine'] if i % 2 else M['pine2'], v=7, r2=0))
def broadleaf(x, y, z, s=1, m=None):
    grp('trunks', cyl((x, y, z + 1.1 * s), .2 * s, 2.2 * s, M['trunk'], v=5))
    for k in range(3):
        grp('leaves', ico((x + random.uniform(-.7, .7) * s, y + random.uniform(-.7, .7) * s, z + (2.6 + k * .5) * s), (1.3 - k * .2) * s, m or (M['leaf'] if k % 2 else M['leaf2']), sub=1, seed=random.random() * 9))
def sakura(x, y, z, s=1):
    grp('trunks', cyl((x, y, z + 1 * s), .22 * s, 2 * s, M['trunk'], v=5))
    for k in range(5):
        grp('sakura', ico((x + random.uniform(-1.2, 1.2) * s, y + random.uniform(-1.2, 1.2) * s, z + random.uniform(2.3, 3.4) * s), random.uniform(.8, 1.2) * s, M['sakura'] if k % 2 else M['sakura2'], sub=1, seed=k))

def hgt(x, y):
    i = (x + SIZE / 2) / STEP; j = (y + SIZE / 2) / STEP
    i0, j0 = int(max(0, min(RES - 2, i))), int(max(0, min(RES - 2, j)))
    fx, fy = i - i0, j - j0
    return (H[j0][i0] * (1 - fx) + H[j0][i0 + 1] * fx) * (1 - fy) + (H[j0 + 1][i0] * (1 - fx) + H[j0 + 1][i0 + 1] * fx) * fy

def near_site(x, y, pad=6):
    return any(math.hypot(x - s[0], y - s[1]) < s[2] + pad for s in SITES.values())

for _ in range(2600):
    x, y = random.uniform(-96, 96), random.uniform(-96, 96)
    z = hgt(x, y)
    if z < 1.0 or z > 25 or near_site(x, y) or road_d(x, y) < 3: continue
    dens = fbm(x * .025 + 3, y * .025, 2)
    if dens < .05 and random.random() > .12: continue
    s = random.uniform(.8, 1.4)
    if z > 11: pine(x, y, z - .2, s)
    elif random.random() < .55: broadleaf(x, y, z - .2, s)
    else: pine(x, y, z - .2, s)
for _ in range(220):
    x, y = random.uniform(-96, 96), random.uniform(-96, 96); z = hgt(x, y)
    if z < .8 or near_site(x, y, 2) or road_d(x, y) < 2.5: continue
    grp('rocks', ico((x, y, z), random.uniform(.5, 1.6), M['stone2'] if random.random() < .5 else M['stone'], sub=1, sc=(1, 1, .7), jit=.35, seed=random.random() * 9))
# 대나무숲 (하류촌 북쪽)
for _ in range(160):
    x, y = random.uniform(-48, -30), random.uniform(6, 20); z = hgt(x, y)
    if near_site(x, y, 1): continue
    h = random.uniform(4, 7); grp('bamboo', cyl((x, y, z + h / 2), .09, h, M['bamboo'], v=5))

# ---------------- 거점 ----------------
def S(k): sx, sy, r, fh, kind = SITES[k]; return sx, sy, site_h[k]

# 1) 청운산 폐허
x, y, z = S('cheongun')
stone_pad(x, y, z, M['stone'], M['stone3'])
gate(x - 1, y - 11, z, 0, ruined=True)
hall(x, y + 9, z, 0, ruined=True)
wall_line(x - 12, y - 11, x - 3.5, y - 11, z, broken=(2,)); wall_line(x + 1.5, y - 11, x + 12, y - 11, z, broken=(1, 3))
wall_line(x - 12, y - 11, x - 12, y + 12, z, broken=(3, 4, 8)); wall_line(x + 12, y - 11, x + 12, y + 12, z, broken=(5, 6))
for dx, dy in [(-7, -8), (7, -8), (-7, 5), (7, 5)]: lantern(x + dx, y + dy, z)
for dx, dy in [(-10, 8), (10, 10), (-9, -6)]: sakura(x + dx, y + dy, z)

# 2) 흑풍채 산채
x, y, z = S('bandit')
palisade(x, y, z, 11.5, gap_a=-math.pi / 2)
for dx, dy, m in [(-6, 6, M['cloth']), (6, 6, M['cloth']), (0, 8, M['cloth_r'])]: tent(x + dx, y + dy, z, m)
tower(x + 9, y - 6, z, 6, M['wood'], M['thatch']); tower(x - 9, y - 6, z, 6, M['wood'], M['thatch'])
for dx in (-3, 3): banner(x + dx, y - 11, z, M['cloth_r'])
house(x, y + 3, z, 0, 5, 3.5, rm=M['thatch'], thatch=True)

# 3) 하류촌
x, y, z = S('village')
for i, (dx, dy, r) in enumerate([(-10, 6, 0), (-4, 10, .2), (4, 10, -.1), (10, 6, 0), (-11, -4, 1.57), (11, -3, -1.57), (-6, -10, 3.14), (6, -10, 3.14), (16, 2, -1.4), (-16, 1, 1.5)]):
    house(x + dx, y + dy, hgt(x + dx, y + dy), r, rm=M['roof'] if i % 3 else M['thatch'], thatch=i % 3 == 0)
grp('deco', cyl((x + 2, y + 1, z + .5), .9, 1, M['stone2'], v=10)); grp('deco', box((x + 2, y + 1, z + 1.8), (2, .2, .2), M['wood']))
rx = river_x(y)
grp('bridge', box((rx, y, 1.3), (14, 3, .4), M['wood']))
for s in (-1, 1): grp('bridge', box((rx, y + s * 1.4, 1.9), (14, .15, .8), M['wood2']))

# 4) 무림맹 지부
x, y, z = S('alliance')
stone_pad(x, y - 2, z, M['stone3'], M['stone'])
for (a, b, c, d) in [(-14, -14, 14, -14), (14, -14, 14, 14), (14, 14, -14, 14), (-14, 14, -14, -14)]:
    if a == -14 and c == 14 and b == -14:
        wall_line(x - 14, y - 14, x - 3, y - 14, z); wall_line(x + 3, y - 14, x + 14, y - 14, z)
    else: wall_line(x + a, y + b, x + c, y + d, z)
gate(x, y - 14, z, 0)
hall(x, y + 9, z, 0, w=12, d=6)
for dx in (-10, 10): pagoda(x + dx, y + 9, z, 3)
for dx, dy in [(-6, -10), (6, -10)]: lantern(x + dx, y + dy, z)

# 5) 설산 고찰
x, y, z = S('temple')
pagoda(x + 9, y + 6, z, 5)
hall(x - 2, y + 9, z, 0, w=9, d=5, rm=M['roofg'])
for i in range(6): grp('deco', box((x, y - 12 - i * 1.0, z - .3 - i * .5), (4, 1, .5), M['stone3']))
for dx, dy in [(-8, -6), (8, -6)]: lantern(x + dx, y + dy, z)
for i in range(8): pine(x + random.uniform(-14, 14), y + random.uniform(10, 16), z, 1.2)

# 6) 혈랑성 외곽 진영
x, y, z = S('camp')
for i in range(8):
    a = i / 8 * math.tau; tent(x + math.cos(a) * 10, y + math.sin(a) * 10, hgt(x + math.cos(a) * 10, y + math.sin(a) * 10), M['cloth_r'] if i % 2 else M['darkstone'])
for i in range(4): banner(x - 6 + i * 4, y + 12, z, M['cloth_r'])
palisade(x, y, z, 13, gap_a=math.pi / 2 + .3)

# 7) 혈랑성
x, y, z = S('castle')
stone_pad(x, y, z, M['redstone'], M['darkstone'])
for (a, b, c, d) in [(-16, -16, 16, -16), (16, -16, 16, 16), (16, 16, -16, 16), (-16, 16, -16, -16)]:
    if b == 16 and d == 16:
        wall_line(x - 16, y + 16, x - 3, y + 16, z, 4.5, M['darkstone'], cren=True); wall_line(x + 3, y + 16, x + 16, y + 16, z, 4.5, M['darkstone'], cren=True)
    else: wall_line(x + a, y + b, x + c, y + d, z, 4.5, M['darkstone'], cren=True)
for sx in (-1, 1):
    for sy in (-1, 1): tower(x + sx * 16, y + sy * 16, z, 9)
gate(x, y + 16, z, math.pi, w=5, m=M['roofr'])
# 본성
grp('walls', box((x, y - 9, z + 3), (14, 7, 6), M['darkstone']))
grp('roofs', roof(x, y - 9, z + 6, 15, 8, 2.6, M['roofr']))
grp('walls', box((x, y - 9, z + 9.5), (8, 4.5, 4), M['darkstone']))
grp('roofs', roof(x, y - 9, z + 11.5, 9, 5.5, 2, M['roofr']))
for dx in (-5, 5): banner(x + dx, y + 18, z, M['cloth_r'])
for dx, dy in [(-8, 4), (8, 4), (-8, -3), (8, -3)]: lantern(x + dx, y + dy, z)

# 원경 구름 띠
for i in range(26):
    a = i / 26 * math.tau; r = random.uniform(115, 135)
    grp('clouds', ico((math.cos(a) * r, math.sin(a) * r, random.uniform(6, 14)), random.uniform(7, 12), mat('cloud', '#f4f6f6', 1.0), sub=2, sc=(1.6, 1, .45), jit=.15, seed=i))

join_all()
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=True)

# Godot 좌표 높이맵: rows = z(-100..100) → by = -z
hm = []
for zj in range(RES):
    gz = -SIZE / 2 + zj * STEP
    hm.append([round(hgt(-SIZE / 2 + i * STEP, -gz), 2) for i in range(RES)])
sites = {k: {'x': v[0], 'z': -v[1], 'y': round(site_h[k], 2), 'r': v[2], 'kind': v[4]} for k, v in SITES.items()}
with open(os.path.join(os.path.dirname(OUT), 'world.json'), 'w') as f:
    json.dump({'size': SIZE, 'res': RES, 'heights': hm, 'sites': sites}, f)
print('EXPORTED', OUT)
