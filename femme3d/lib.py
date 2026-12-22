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
 'skin':   ('FFE9E3', 'F7BDB9', 'E79CA6', 'C96F86'), 'skinsh': ('F7BDB9', 'EFA5A8', 'C96F86', 'AE5870'),
 'hair':   ('FFE6EC', 'F5C2D0', 'E0708F', 'B84A72'), 'hairin': ('E88BA3', 'CC6787', 'EDE9F2', 'B9AFC6'),
 'streak': ('FFFFFF', 'DFD5E0', 'F2F0F6', 'B9AFC6'), 'hairdk': ('D0708C', 'B4557A', '8E2F55', '702345'),
 'dark':   ('5B5A5E', '3C3A41', '4A3F4C', '2D2431'), 'dark2':  ('4B4A4F', '313036', '3B313E', '241C28'),
 'black':  ('2A292D', '19181C', '241D27', '140F17'), 'shirt':  ('C9C8CC', '9A92A3', 'A79AAC', '766A80'),
 'purple': ('8A7F92', '6E6379', '6F6078', '55485F'), 'glove':  ('F1F0F3', 'BDB5C6', 'CFC6D6', '968AA2'),
 'grey':   ('BDBCC0', '8D8A94', '9C92A2', '6E6478'), 'white':  ('FFFFFF', 'FFFFFF', 'EFE6EE', 'EFE6EE'),
 'ink':    ('16141A',)*4, 'eyewhite': ('FBF6F6', 'FBF6F6', 'F3DDE2', 'F3DDE2'),
 'iris':   ('E8264F', 'E8264F', 'D01E48', 'D01E48'), 'irishl': ('FFC3D0', 'FFC3D0', 'FFB3C4', 'FFB3C4'),
 'irisdk': ('9B1236', '9B1236', '86102F', '86102F'), 'tongue': ('D4506A', 'D4506A', '9E2E4C', '9E2E4C'),
 'blush':  ('F39AA0', 'F39AA0', 'C24A62', 'C24A62'), 'stitch': ('D9D8DC', 'BDBAC4', 'BDB2C2', '978BA0'),
 'bell':   ('ECEBEE', 'A9A4B0', 'C6BDCB', '877B92'), 'nailp': ('E8708C', 'C75070', 'D85A7A', 'A84060'),
 'patch':  ('77757B', '55535A', '5F5362', '40354A')}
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

def lock(mb, pts, width, w, col='hair', col_in=None, thick=.35, bend=.35, out=None, n=22, sh=0., prof=None, tipcol=None, twist=0.):
    """머리카락 가닥: 뿌리는 둥글고 끝은 뾰족한 렌즈 단면. out(p)->바깥 방향"""
    c = curve(pts); out = out or (lambda p: V(p[0], p[1]-.05, .0)); K = 6
    prof = prof or (lambda t: (ss(-.25, .3, t)) * (1 - ss(.45, 1.02, t)**1.15) + .012); P = []; ts = np.linspace(0, 1, n)
    for t in ts:
        e = 2e-3; d = unit(c(min(t+e, 1)) - c(max(t-e, 0))); q = c(t); o = out(q); o = unit(o - d*np.dot(o, d)); x = np.cross(d, o)
        if twist: a = twist*t; o, x = o*math.cos(a)+x*math.sin(a), x*math.cos(a)-o*math.sin(a)
        W = width*prof(t); row = []
        for s in np.linspace(-1, 1, K+1): row.append(q + x*W*s + o*W*(thick*(1-s*s) - bend*s*s))
        for s in np.linspace(1, -1, K+1)[1:-1]: row.append(q + x*W*s + o*W*(-.12*(1-s*s) - bend*s*s))
        P.append(row)
    ci = col_in or col
    def cc(i, j):
        if tipcol and ts[i] > tipcol[1] + .05*math.sin(j*2.1): return tipcol[0]
        return col if j < K else ci
    ww = (lambda i, j: w(ts[i], P[i][j])) if callable(w) else w
    mb.grid(P, cc, ww, wrap=True, sh=sh, cap=(True, True), th=lambda i, j: .35+.65*min(1, 4*(1-ts[i])))
