"""절차적 모델링 도구: 로프트/튜브/머리카락 가닥/표면 데칼 + 셀 셰이딩 재질 + 외곽선."""
import bpy, math
import numpy as np
from mathutils import Matrix, Vector
V = lambda *a: np.array(a, float)
def unit(v): n = np.linalg.norm(v); return v / n if n > 1e-9 else v
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def interp(xs, ys):
    """단조 x에 대한 부드러운(Catmull) 보간 함수"""
    xs = np.array(xs, float); ys = np.array(ys, float)
    if xs[0] > xs[-1]: xs, ys = xs[::-1], ys[::-1]
    m = np.gradient(ys, xs, axis=0)
    def f(x):
        x = min(max(x, xs[0]), xs[-1]); i = min(np.searchsorted(xs, x, 'right') - 1, len(xs) - 2)
        h = xs[i+1] - xs[i]; t = (x - xs[i]) / h
        return (2*t**3-3*t*t+1)*ys[i] + (t**3-2*t*t+t)*h*m[i] + (-2*t**3+3*t*t)*ys[i+1] + (t**3-t*t)*h*m[i+1]
    return f
def curve(pts):
    """점들을 지나는 곡선. 호 길이 비율 t(0~1)로 평가"""
    p = np.array(pts, float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    return interp(d / d[-1], p)

# ---------------- 팔레트: (기본색, 그림자색) A=컨셉 정면도, B=영상 속 취한 상태 ----------------
def H(h): return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
PAL = {
 'skin':   ('EAA6A6', 'CF7F88', 'DE9296', 'BC6A7A'), 'skinsh': ('CB7C83', 'B96A74', 'BC6A7A', 'A45868'),
 'hair':   ('DB8197', 'BC617E', 'D0708F', 'A84E72'), 'hairin': ('C56B87', 'A9506F', 'B85A7C', '954264'),
 'hairtip': ('FFE8EC', 'F2BECB', 'F3E4EE', 'CDB4C8'), 'streak': ('D3D3D1', 'A9A6AB', 'DCD6DE', 'A89FB0'), 'hairdk': ('9A3F5E', '7C2E4B', '8E2F55', '702345'),
 'dark':   ('332C31', '201B20', '3A2F39', '241B24'), 'dark2':  ('51434B', '382E35', '463947', '2D2330'),
 'black':  ('1D181C', '120E12', '1D161C', '110C11'), 'shirt':  ('716A70', '565056', '6E6070', '534657'),
 'purple': ('CDB4BA', 'A8939C', 'A797A8', '81717F'), 'glove':  ('DAD3D8', 'A59BA7', 'CFC6D6', '968AA2'),
 'grey':   ('85727C', '655560', '7F6E7E', '5D4E5E'), 'white':  ('F6F1F2', 'F6F1F2', 'EFE6EE', 'EFE6EE'), 'horn': ('A79EA6', '7B727C', '968A98', '6A5F6E'), 'hornd': ('4A4247', '332C32', '43373F', '2C232B'),
 'skirt':  ('41363C', '2A2227', '3D313B', '261D26'), 'frill':  ('574850', '3A2F36', '4D3F4B', '30252F'), 'shine': ('9D8A91', '7A6870', '8C7886', '685766'), 'stock': ('64515B', '4A3B44', '584755', '3F313D'),
 'ink':    ('0E0A0D',)*4, 'eyewhite': ('DAD4D6', 'DAD4D6', 'C4B4BE', 'C4B4BE'),
 'iris':   ('F2426C', 'F2426C', 'E02A58', 'E02A58'), 'irishl': ('FFB9C8', 'FFB9C8', 'FFB3C4', 'FFB3C4'),
 'irisdk': ('B21C46', 'B21C46', '94143A', '94143A'), 'tongue': ('D4506A', 'D4506A', '9E2E4C', '9E2E4C'),
 'blush':  ('C4566A', 'C4566A', 'AC3F58', 'AC3F58'), 'stitch': ('B3ABB0', '968D94', 'A99DAC', '857989'),
 'bell':   ('A8A3AB', '77717C', '9A90A0', '6B6172'), 'nailp': ('F0587E', 'C83C62', 'D85A7A', 'A84060'),
 'patch':  ('8B7C84', '695B64', '776778', '55475A')}
def lin(c): return tuple(x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4 for x in c) + (1.,)

def toon_group():
    g = bpy.data.node_groups.new('CelShade', 'ShaderNodeTree'); it = g.interface
    for n in ('BaseA', 'ShadeA', 'BaseB', 'ShadeB'): it.new_socket(n, in_out='INPUT', socket_type='NodeSocketColor')
    it.new_socket('Shader', in_out='OUTPUT', socket_type='NodeSocketShader')
    N = g.nodes; L = g.links
    def nd(t, **k):
        n = N.new(t)
        for a, b in k.items(): setattr(n, a, b)
        return n
    def val(name, v): n = nd('ShaderNodeValue', name=name, label=name); n.outputs[0].default_value = v; return n.outputs[0]
    def vec(name, v):
        n = nd('ShaderNodeCombineXYZ', name=name, label=name)
        for i in range(3): n.inputs[i].default_value = v[i]
        return n.outputs[0]
    def m(op, a, b=None, clamp=False):
        n = nd('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, x in enumerate((a, b)):
            if x is None: continue
            if isinstance(x, (int, float)): n.inputs[i].default_value = x
            else: L.new(x, n.inputs[i])
        return n.outputs[0]
    def dot(a, b): n = nd('ShaderNodeVectorMath', operation='DOT_PRODUCT'); L.new(a, n.inputs[0]); L.new(b, n.inputs[1]); return n.outputs['Value']
    def step(x, a, b):
        n = nd('ShaderNodeMapRange', interpolation_type='SMOOTHSTEP'); L.new(x, n.inputs[0]); n.inputs[1].default_value = a; n.inputs[2].default_value = b; return n.outputs[0]
    def mix(f, a, b, bt='MIX'):
        n = nd('ShaderNodeMix', data_type='RGBA', blend_type=bt)
        s = [x for x in n.inputs if x.type == 'RGBA']; o = [x for x in n.outputs if x.type == 'RGBA'][0]
        if isinstance(f, (int, float)): n.inputs[0].default_value = f
        else: L.new(f, n.inputs[0])
        L.new(a, s[0]); L.new(b, s[1]); return o
    gi = nd('NodeGroupInput'); geo = nd('ShaderNodeNewGeometry'); at = nd('ShaderNodeAttribute', attribute_name='sh')
    drunk = val('Drunk', 0)
    nl = m('ADD', dot(geo.outputs['Normal'], vec('KeyDir', unit(V(-.45, -.75, .62)))), at.outputs['Fac'])
    lit = step(nl, .10, .15)
    base = mix(drunk, gi.outputs['BaseA'], gi.outputs['BaseB']); shade = mix(drunk, gi.outputs['ShadeA'], gi.outputs['ShadeB'])
    c = mix(lit, shade, base)
    fr = step(m('SUBTRACT', 1., dot(geo.outputs['Normal'], geo.outputs['Incoming'])), .66, .72)
    rl = step(dot(geo.outputs['Normal'], vec('RimDir', unit(V(.6, .75, .35)))), .12, .2)
    rim = m('MULTIPLY', m('MULTIPLY', fr, rl), val('RimStrength', .0))
    rc = nd('ShaderNodeRGB', name='RimColor'); rc.outputs[0].default_value = lin(H('FF6AA8'))
    c = mix(rim, c, rc.outputs[0])
    ti = nd('ShaderNodeRGB', name='Tint'); ti.outputs[0].default_value = (1, 1, 1, 1)
    c = mix(1., c, ti.outputs[0], 'MULTIPLY')
    em = nd('ShaderNodeEmission'); L.new(c, em.inputs[0])
    go = nd('NodeGroupOutput'); L.new(em.outputs[0], go.inputs[0])
    return g

MATS = {}
def mats():
    g = toon_group()
    for n, cs in PAL.items():
        ma = bpy.data.materials.new('FS_' + n); ma.use_nodes = True; t = ma.node_tree; t.nodes.clear()
        q = t.nodes.new('ShaderNodeGroup'); q.node_tree = g
        for i, c in enumerate(cs): q.inputs[i].default_value = lin(H(c))
        o = t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(q.outputs[0], o.inputs[0])
        ma.diffuse_color = lin(H(cs[0])); MATS[n] = ma
    ma = bpy.data.materials.new('FS_Outline'); ma.use_nodes = True; t = ma.node_tree; t.nodes.clear()
    ge = t.nodes.new('ShaderNodeNewGeometry'); mx = t.nodes.new('ShaderNodeMixShader'); tr = t.nodes.new('ShaderNodeBsdfTransparent')
    em = t.nodes.new('ShaderNodeEmission'); em.inputs[0].default_value = lin(H('1B1218')); o = t.nodes.new('ShaderNodeOutputMaterial')
    t.links.new(ge.outputs['Backfacing'], mx.inputs[0]); t.links.new(em.outputs[0], mx.inputs[1]); t.links.new(tr.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0])
    ma.use_backface_culling = True; ma.diffuse_color = (.01, .008, .01, 1); MATS['_ol'] = ma

class MB:
    """메시 빌더. 정점마다 뼈 가중치/그림자 바이어스/외곽선 굵기를 함께 기록"""
    def __init__(s, name, outline=.011): s.n = name; s.ol = outline; s.v = []; s.f = []; s.c = []; s.w = []; s.sh = []; s.t = []; s.keys = {}; s.sub = None
    def grid(s, P, col, w, wrap=False, sh=0., th=1., cap=(False, False), flip=False, keys=None):
        """P[i][j] 격자. col/w/sh/th 는 상수 또는 (i,j)->값"""
        if s.ol and not callable(th) and th == 0:              # 장식 면은 외곽선 없는 별도 오브젝트로
            s.sub = s.sub or MB(s.n + '_Detail', 0); return s.sub.grid(P, col, w, wrap, sh, 1., cap, flip, keys)
        P = np.asarray(P, float); n, m = P.shape[:2]; o = len(s.v)
        fc = col if callable(col) else (lambda i, j: col); fw = w if callable(w) else (lambda i, j: w)
        fs = sh if callable(sh) else (lambda i, j: sh); ft = th if callable(th) else (lambda i, j: th)
        for i in range(n):
            for j in range(m): s.v.append(P[i, j]); s.w.append(fw(i, j)); s.sh.append(fs(i, j)); s.t.append(ft(i, j))
        for k, Q in (keys or {}).items():
            for i in range(n):
                for j in range(m): s.keys.setdefault(k, {})[o+i*m+j] = Q[i][j]
        for i in range(n-1):
            for j in range(m if wrap else m-1):
                q = (o+i*m+j, o+i*m+(j+1) % m, o+(i+1)*m+(j+1) % m, o+(i+1)*m+j)
                s.f.append(q[::-1] if flip else q); s.c.append(fc(i, j))
        for e, i in ((0, 0), (1, n-1)):
            if cap[e]:
                c = len(s.v); s.v.append(P[i].mean(0)); s.w.append(fw(i, 0)); s.sh.append(fs(i, 0)); s.t.append(ft(i, 0))
                for j in range(m if wrap else m-1):
                    q = (o+i*m+j, o+i*m+(j+1) % m, c)
                    s.f.append(q if (e == 1) != flip else q[::-1]); s.c.append(fc(min(i, n-2), j))
        return o
    def build(s, arm=None):
        if s.sub: s.sub.build(arm)
        if not s.v: return
        me = bpy.data.meshes.new(s.n); me.from_pydata([tuple(x) for x in s.v], [], s.f); ob = bpy.data.objects.new(s.n, me)
        bpy.context.collection.objects.link(ob); names = list(dict.fromkeys(s.c))
        for n in names: me.materials.append(MATS[n])
        ix = {n: i for i, n in enumerate(names)}
        me.polygons.foreach_set('material_index', [ix[c] for c in s.c]); me.polygons.foreach_set('use_smooth', [True]*len(s.f))
        a = me.attributes.new('sh', 'FLOAT', 'POINT'); a.data.foreach_set('value', np.array(s.sh, float))
        gs = {}
        for i, w in enumerate(s.w):
            w = {w: 1.} if isinstance(w, str) else w
            for b, x in w.items():
                if x > 1e-3: gs.setdefault(b, []).append((i, x))
        for b, l in gs.items():
            g = ob.vertex_groups.new(name=b)
            for i, x in l: g.add([i], x, 'REPLACE')
        if s.keys:
            ob.shape_key_add(name='Basis')
            for k, d in s.keys.items():
                sk = ob.shape_key_add(name=k, from_mix=False); sk.value = 0.
                for i, p in d.items(): sk.data[i].co = p
        if arm: ob.parent = arm; md = ob.modifiers.new('Armature', 'ARMATURE'); md.object = arm
        if s.ol:
            g = ob.vertex_groups.new(name='_outline')
            for i, x in enumerate(s.t): g.add([i], float(x), 'REPLACE')
            me.materials.append(MATS['_ol'])
            md = ob.modifiers.new('Outline', 'SOLIDIFY'); md.thickness = s.ol; md.offset = 1; md.use_flip_normals = True; md.use_rim = False
            md.material_offset = 99; md.vertex_group = '_outline'; md.use_quality_normals = True
        me.update(); return ob

class Loft:
    """중심선 + 타원 단면. p(t,a): a=0 정면(-Y), +는 캐릭터 왼쪽(+X)"""
    def __init__(s, center, rx, rf, rb=None, front=V(0, -1, 0), fixed=False, n=2., disp=None):
        s.C = center; s.rx = rx; s.rf = rf; s.rb = rb or rf; s.fr = front; s.fixed = fixed; s.n = n; s.d = disp
    def frame(s, t):
        if s.fixed: return V(0, 0, -1), V(1, 0, 0), V(0, -1, 0)
        e = 1e-3; d = unit(s.C(min(t+e, 1)) - s.C(max(t-e, 0))); f = unit(s.fr - d*np.dot(s.fr, d)); return d, np.cross(f, d), f
    def p(s, t, a, off=0.):
        d, x, f = s.frame(t); sa, ca = math.sin(a), math.cos(a); k = 2/s.n
        px = math.copysign(abs(sa)**k, sa); py = math.copysign(abs(ca)**k, ca)
        r = s.C(t) + x*px*(s.rx(t)+off) + f*py*((s.rf if ca > 0 else s.rb)(t)+off)
        return r + (s.d(t, a) if s.d else 0)
    def grid(s, nt=24, na=32, t0=0., t1=1., off=0.): return [[s.p(t, 2*math.pi*j/na, off) for j in range(na)] for t in np.linspace(t0, t1, nt)]
    def patch(s, fn, nu, nv, off): return [[s.p(*fn(u, v), off) for v in np.linspace(0, 1, nv)] for u in np.linspace(0, 1, nu)]

def tube(mb, pts, r, col, w, n=8, m=None, sh=0., cap=True, th=1., front=V(0, -1, .01), flat=1.):
    """점열을 지나는 튜브. r: 상수/함수(t)"""
    c = curve(pts); m = m or max(3, len(pts)*3); R = r if callable(r) else (lambda t: r)
    lo = Loft(c, R, lambda t: R(t)*flat, front=front); ts = np.linspace(0, 1, m)
    ww = (lambda i, j: w(ts[i])) if callable(w) else w; cc = (lambda i, j: col((ts[i]+ts[min(i+1, m-1)])/2)) if callable(col) else col
    mb.grid([[lo.p(t, 2*math.pi*j/n) for j in range(n)] for t in ts], cc, ww, wrap=True, cap=(cap, cap), sh=sh, th=th, flip=True); return lo

def lock(mb, pts, width, w, col='hair', col_in=None, thick=.35, bend=.35, out=None, n=24, sh=0., prof=None, tip=None, lines=()):
    """머리카락 가닥. tip=(색, 경계 t, 불꽃 진폭, 위상): 격자 행을 경계 곡선에 맞춰 휘어 매끈한 투톤을 만든다. lines=((옆위치, t0, t1),..) 손그림 결"""
    c = curve(pts); out = out or (lambda p: V(p[0], p[1]-.05, .0)); K = 8
    prof = prof or (lambda t: (ss(-.25, .3, t)) * (1 - ss(.45, 1.02, t)**1.15) + .012); fl = [(s, 1) for s in np.linspace(-1, 1, K+1)]+[(s, -1) for s in np.linspace(1, -1, K+1)[1:-1]]
    def pt(t, s, f, off=0.):
        e = 2e-3; d = unit(c(min(t+e, 1)) - c(max(t-e, 0))); q = c(t); o = out(q); o = unit(o - d*np.dot(o, d)); x = np.cross(d, o); W = width*prof(t)
        return q + x*W*s + o*(W*((thick if f > 0 else -.12)*(1-s*s) - bend*s*s)+off)
    if tip: nb = max(2, int(n*tip[1])); B = [min(.93, max(.08, tip[1]+tip[2]*math.sin(s*2.6+tip[3])*(1.2-.4*abs(s)))) for s, f in fl]; T = lambda i, j: B[j]*i/nb if i <= nb else B[j]+(1-B[j])*(i-nb)/(n-1-nb)
    else: nb = n; T = lambda i, j: i/(n-1)
    P = [[pt(T(i, j), *fl[j]) for j in range(len(fl))] for i in range(n)]; ci = col_in or col
    ww = (lambda i, j: w(T(i, j), P[i][j])) if callable(w) else w
    mb.grid(P, lambda i, j: tip[0] if i >= nb else (col if j < K else ci), ww, wrap=True, sh=sh, cap=(True, True), th=lambda i, j: .3+.7*min(1, 4*(1-T(i, j))))
    for s0, t0, t1 in lines:
        Q = [pt(t, s0*(1-.5*(t-t0)), 1, .002) for t in np.linspace(t0, t1, 7)]; tube(mb, Q, lambda t: .0036*math.sin(math.pi*min(.97, .12+t*.85))+.0008, 'ink', (lambda t: w(t0+(t1-t0)*t, Q[int(t*6)])) if callable(w) else w, n=5, th=0., sh=1, m=14)
