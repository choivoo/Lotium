"""Femme Soule 3D 모델. 컨셉 정면도 100px = 1유닛, 발바닥 z=0, 정면 = -Y, 캐릭터 왼쪽 = +X"""
from lib import *
pi = math.pi; rad = math.radians
# ======================== 뼈대 ========================
SH, EL, WR = V(.33, .02, 4.36), V(.58, .05, 3.86), V(.83, .01, 3.36)
AD = unit(WR - EL); PN = unit(np.cross(AD, V(0, -1, 0)))   # 손: 진행 방향 / 손등쪽 법선(바깥-위)
FW = unit(np.cross(PN, AD))                                   # 손가락 벌어지는 방향(앞쪽)
if FW[1] > 0: FW = -FW
mir = lambda p: V(-p[0], p[1], p[2])
FING = {'index': (.055, .19, .185), 'mid': (.018, .20, .205), 'ring': (-.02, .19, .19), 'pinky': (-.056, .17, .15)}
EARP = [V(.36, .06, 5.20), V(.50, .03, 5.00), V(.65, .00, 4.80), V(.81, -.03, 4.63), V(.98, -.05, 4.51)]
TAILP = [V(0, .16, 3.40), V(.01, .28, 2.85), V(-.02, .55, 2.25), V(.12, .78, 1.72), V(.45, .88, 1.38), V(.82, .88, 1.10), V(1.10, .84, .78), V(1.20, .78, .44), V(1.10, .72, .16), V(.90, .68, .05)]
BAZ = [-112, -140, -168, 168, 140, 112]                       # 뒷머리 체인 방위각
def hair_env(z):                                              # 뒷머리 덩어리 외곽 반경(x, y)과 중심 y
    return interp([3.6, 3.95, 4.3, 4.65, 4.95, 5.2], [.86, .93, .76, .52, .46, .44])(z), interp([3.6, 3.95, 4.3, 4.65, 4.95, 5.2], [.52, .62, .60, .50, .45, .45])(z), interp([3.6, 4.0, 4.5, 5.0], [.36, .30, .16, .03])(z)
def hp(az, z, l=0.):
    x, y, c = hair_env(z); a = rad(az); return V((x+l)*math.sin(a), c-(y+l)*math.cos(a), z)
BONES = {}
def skeleton():
    ad = bpy.data.armatures.new('FS_Rig'); arm = bpy.data.objects.new('FS_Rig', ad); bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    def b(n, h, t, p=None):
        e = ad.edit_bones.new(n); e.head = h; e.tail = t; e.parent = ad.edit_bones[p] if p else None; BONES[n] = (V(*h), V(*t), p)
    b('root', (0, 0, 0), (0, .3, 0)); b('hips', (0, .02, 3.55), (0, .02, 3.8), 'root'); b('spine', (0, .02, 3.8), (0, .02, 4.08), 'hips')
    b('chest', (0, .02, 4.08), (0, .03, 4.5), 'spine'); b('neck', (0, .03, 4.5), (0, .02, 4.72), 'chest'); b('head', (0, .02, 4.72), (0, .02, 5.5), 'neck')
    for s, m in (('L', lambda p: p), ('R', mir)):
        b('clav'+s, m(V(.08, .02, 4.42)), m(SH), 'chest'); b('uparm'+s, m(SH), m(EL), 'clav'+s); b('forearm'+s, m(EL), m(WR), 'uparm'+s); b('hand'+s, m(WR), m(WR+AD*.18), 'forearm'+s)
        for f, (o, st, ln) in FING.items():
            q = WR+AD*st+FW*o; e = [q, q+AD*ln*.42, q+AD*ln*.74, q+AD*ln]
            for k in range(3): b(f'{f}{k+1}{s}', m(e[k]), m(e[k+1]), 'hand'+s if k == 0 else f'{f}{k}{s}')
        q = WR+AD*.05+FW*.065-PN*.01; td = unit(AD*.75+FW*.62-PN*.18); e = [q, q+td*.085, q+td*.155, q+td*.21]
        for k in range(3): b(f'thumb{k+1}{s}', m(e[k]), m(e[k+1]), 'hand'+s if k == 0 else f'thumb{k}{s}')
        b('thigh'+s, m(V(.15, .02, 3.45)), m(V(.120, -.01, 1.95)), 'hips'); b('shin'+s, m(V(.120, -.01, 1.95)), m(V(.165, .06, .50)), 'thigh'+s)
        b('foot'+s, m(V(.165, .06, .50)), m(V(.17, -.16, .08)), 'shin'+s)
        for k in range(4): b(f'ear{k+1}{s}', m(EARP[k]), m(EARP[k+1]), 'head' if k == 0 else f'ear{k}{s}')
        q = [V(.43, -.10, 5.05), V(.45, -.12, 4.86), V(.42, -.13, 4.62)]
        for k in range(2): b(f'side{k+1}{s}', m(q[k]), m(q[k+1]), 'head' if k == 0 else f'side{k}{s}')
    b('bang', (0, -.45, 5.36), (0, -.47, 5.05), 'head')
    for i, az in enumerate(BAZ):
        q = [hp(az, z) for z in (4.95, 4.65, 4.35, 4.05, 3.75)]
        for k in range(4): b(f'back{i}_{k+1}', q[k], q[k+1], 'head' if k == 0 else f'back{i}_{k}')
    for i in range(9): b(f'tail{i+1}', TAILP[i], TAILP[i+1], 'hips' if i == 0 else f'tail{i}')
    for i in range(8):
        a = 2*pi*i/8; b(f'skirt{i}', (.28*math.sin(a), -.24*math.cos(a)+.02, 3.66), (.9*math.sin(a), -.72*math.cos(a)+.06, 2.8), 'hips')
    b('bow', (0, -.17, 4.42), (0, -.24, 4.22), 'chest'); b('bell', (0, -.27, 4.46), (0, -.27, 4.30), 'chest')
    bpy.ops.object.mode_set(mode='OBJECT'); return arm

def chain(names, zs):   # z 높이에 따라 체인 뼈에 가중치 분배. zs: 각 뼈 머리 높이
    def f(t, p):
        z = p[2]; w = {}
        lv = [(names[0], 1.)]
        for n, h in zip(names[1:], zs[1:]): lv.append((n, float(1-ss(h-.10, h+.10, z))))
        r = 1.
        for n, x in reversed(lv): w[n] = r*x; r *= 1-x
        return w
    return f
def back_w(az):
    d = [abs((az-a+180) % 360-180) for a in BAZ]; i, j = np.argsort(d)[:2]; k = d[j]/(d[i]+d[j]+1e-9)
    def g(i): return chain(['head']+[f'back{i}_{q}' for q in (1, 2, 3, 4)], [9, 4.93, 4.65, 4.35, 4.05])
    A, B = g(i), g(j)
    def f(t, p):
        w = {n: x*k for n, x in A(t, p).items()}
        for n, x in B(t, p).items(): w[n] = w.get(n, 0)+x*(1-k)
        return w
    return f

# ======================== 얼굴 ========================
FZ = [4.665, 4.685, 4.73, 4.80, 4.88, 4.98, 5.10, 5.22, 5.34, 5.43, 5.47]
fw = interp(FZ, [.026, .062, .116, .182, .240, .286, .312, .316, .26, .15, .01])
ff = interp(FZ, [.30, .325, .345, .352, .352, .350, .355, .35, .28, .16, .01])
fb = interp(FZ, [.0, .02, .08, .16, .24, .31, .35, .34, .28, .16, .01])
NE = 2.7
def face_y(x, z):
    k = min(abs(x)/max(fw(z), 1e-3), .985); y = -ff(z)*(1-k**NE)**(1/NE)
    return y - .028*math.exp(-((x/.026)**2+((z-4.885)/.030)**2))
def FP(x, z, off): 
    y = face_y(x, z); e = .004
    n = unit(V((face_y(x+e, z)-face_y(x-e, z))/(2*e), -1, (face_y(x, z+e)-face_y(x, z-e))/(2*e))); return V(x, y, z)+n*off
def face(arm):
    mb = MB('FS_Head', 0.0117); P = []
    for z in np.r_[np.linspace(4.665, 4.8, 9), np.linspace(4.82, 5.47, 24)]:
        r = []
        for j in range(56):
            a = 2*pi*j/56; s, c = math.sin(a), math.cos(a)
            if c > 0: x = fw(z)*math.copysign(abs(s)**(2/NE), s); r.append(V(x, face_y(x, z), z))
            else: r.append(V(fw(z)*s, -fb(z)*c, z))
        P.append(r)
    P[0] = [p*V(.8, 1, 1) for p in P[0]]
    mb.grid(P[::-1], 'skin', 'head', wrap=True, cap=(True, True), sh=lambda i, j: 1.2 if i < 31 else -.6, flip=True)
    def jaw(q): z = 4.667+.058*q*q; x = fw(z)*math.copysign(abs(math.sin(1.25*q))**(2/NE), q); return V(x, face_y(x, z)-.003, z-.004)
    tube(mb, [jaw(q) for q in np.linspace(-1, 1, 31)], lambda t: .0062*math.sin(pi*min(.98, max(.02, t)))**.6, 'ink', 'head', n=6, m=60, th=0.)   # 턱선
    mb.build(arm)
    # ---- 데칼: x 구간에서 위/아래 경계로 정의. keys 로 표정(Blink/Sing) ----
    dc = MB('FS_Face', 0)
    def band(xf, up, lo, col, off, nu=28, nv=5, keys=None):
        def G(xf, up, lo): return [[FP(xf(u), lo(u)+(up(u)-lo(u))*v, off) for v in np.linspace(0, 1, nv)] for u in np.linspace(0, 1, nu)]
        dc.grid(G(xf, up, lo), col, 'head', sh=2., flip=True, keys={k: G(*q) for k, q in (keys or {}).items()})
    def ell(cx, cz, rx, rz, col, off, blink=None, nv=5, n=2.):
        if blink: sg0 = math.copysign(1, cx); cx = sg0*OX(abs(cx)); cz = OZ(cz); rx *= ES; rz *= ES
        xf = lambda u: cx-rx*math.cos(pi*u); h = lambda u: rz*max(0, 1-abs(math.cos(pi*u))**n)**(1/n)
        ks = {'Blink': (xf, lambda u: blink, lambda u: blink), 'Joy': (xf, lambda u: blink, lambda u: blink)} if blink else {}
        if blink:                                              # 시선/놀람: 표면을 따라 홍채만 이동·축소
            sg = math.copysign(1, cx); mv = lambda dx, dz, k=1.: (lambda u: sg*OX(.142)+(xf(u)-sg*OX(.142))*k+dx, lambda u: min(4.971+(cz-4.971+h(u))*k+dz, LID if k == 1 else 9), lambda u: 4.971+(cz-4.971-h(u))*k+dz)
            if abs(cx) < .16: ks |= {'LookL': mv(.029, 0), 'LookR': mv(-.029, 0), 'LookU': mv(0, .022), 'LookD': mv(0, -.018), 'Wide': mv(0, 0, .72)}
            else: ks['Wide'] = (xf, lambda u: cz+h(u)*1.06, lambda u: cz-h(u)*1.03)
        band(xf, (lambda u: max(min(cz+h(u), LID), cz-h(u))) if blink else (lambda u: cz+h(u)), lambda u: cz-h(u), col, off, nv=nv, keys=ks)
    ZB = 4.955; ES = .82; LID = 5.050; OX = lambda x: .150+(x-.150)*ES; OZ = lambda z: 4.970+(z-4.970)*ES       # 눈 크기 배율
    for s in (-1, 1):
        cx, cz = .172*s, 4.975; ell(cx, cz-.004, .112, .112, 'eyewhite', .004, ZB)
        ix = .142*s
        ell(ix, cz-.004, .070, .096, 'ink', .007, ZB)
        if s < 0:                                               # 캐릭터 오른눈: 검은 단추 + 흰 십자
            ell(ix, cz-.004, .063, .089, 'black', .009, ZB)
            for a, b in ((.005, .056), (.030, .005)): ell(ix, cz+.004-(.0 if a < .01 else .004), a, b, 'white', .012, ZB, n=8)
        else:                                                   # 캐릭터 왼눈: 붉은 홍채
            ell(ix, cz-.004, .062, .088, 'iris', .009, ZB); ell(ix, cz+.052, .042, .026, 'irisdk', .0105, ZB)
            ell(ix, cz-.056, .036, .024, 'irishl', .0115, ZB); ell(ix-.004, cz+.054, .035, .024, 'white', .0125, ZB); ell(ix, cz-.003, .008, .008, 'irishl', .0125, ZB)
        # 윗눈썹(속눈썹): 굵은 호 + 바깥 꼬리 → 감으면 굵은 일자선
        o = lambda u, s=s: s*OX(.060+.232*u)
        arc0 = lambda u: OZ(cz)+.114*ES*math.sqrt(max(0, 1-((.060+.232*u-.172)/.118)**2))**.9
        arc = lambda u: min(arc0(u), LID+.002+.014*math.sin(pi*u))
        th = lambda u: .007+.020*math.sin(pi*(.12+.80*u))**.8
        cl = lambda u: ZB+.012-.016*u
        band(o, lambda u: arc(u)+th(u), lambda u: arc(u)-.004, 'ink', .015, 34, 3, {'Blink': (lambda u, s=s: s*OX(.052+.246*u), lambda u: cl(u)+.0105, lambda u: cl(u)-.0105), 'Joy': (lambda u, s=s: s*OX(.052+.246*u), lambda u: ZB-.026+.052*math.sin(pi*u)+.0115, lambda u: ZB-.026+.052*math.sin(pi*u)-.0115), 'Wide': (o, lambda u: arc0(u)+th(u)+.012, lambda u: arc0(u)+.006)})
        for k, (dx, dz, L) in enumerate(((.285, 4.985, .050), (.278, 5.020, .045))):
            band(lambda u, dx=dx, L=L: s*OX(dx+L*u), lambda u, dz=dz: OZ(dz)+.018*u+.011*(1-u), lambda u, dz=dz: OZ(dz)+.018*u-.011*(1-u), 'ink', .014, 8, 2, {'Blink': (lambda u, dx=dx: s*OX(dx), lambda u: ZB, lambda u: ZB), 'Joy': (lambda u, dx=dx: s*OX(dx), lambda u: ZB, lambda u: ZB)})
        band(lambda u: s*OX(.10+.15*u), lambda u: OZ(4.862)+.010*(2*u-1)**2+.0035, lambda u: OZ(4.862)+.010*(2*u-1)**2, 'ink', .008, 14, 2, {'Blink': (lambda u: s*OX(.10+.15*u), lambda u: ZB, lambda u: ZB), 'Joy': (lambda u: s*OX(.10+.15*u), lambda u: ZB, lambda u: ZB)})
        band(lambda u: s*(.085+.17*u), lambda u: 5.140+.022*math.sin(pi*u*.9)+.005, lambda u: 5.140+.022*math.sin(pi*u*.9)-.002, 'hairin', .006, 16, 2)
        for k in range(4):                                      # 볼 홍조 빗금 (키 Blush 로 나타남)
            x0 = .205+.020*k; z0 = 4.868
            hid = (lambda u: s*x0, lambda u: z0, lambda u: z0)
            G = lambda xf, up, lo: [[FP(xf(u), lo(u)+(up(u)-lo(u))*v, .007) for v in (0, 1)] for u in np.linspace(0, 1, 5)]
            vis = (lambda u, x0=x0: s*(x0+.016*u), lambda u: z0-.028+.056*u+.010, lambda u: z0-.028+.056*u-.004)
            dc.grid(G(*hid), 'blush', 'head', sh=2., keys={'Blush': G(*vis)})
    # 입: 미소 선 → 노래하는 벌린 입
    mx = lambda u: .064*(2*u-1); sm = lambda u: 4.768+.020*(2*u-1)**2
    ox = lambda u: -.056*math.cos(pi*u); q = lambda u: math.sin(pi*u)
    def mo(w, top, dep, k=.75): return (lambda u: -w*math.cos(pi*u), lambda u: top+.004*q(u), lambda u: top-.006-dep*q(u)**k)
    ln = lambda w, f: (lambda u: w*(2*u-1), lambda u: f(2*u-1)+.0045, lambda u: f(2*u-1)-.0045)
    band(mx, lambda u: sm(u)+.0045, lambda u: sm(u)-.0045, 'ink', .008, 30, 7, {'Sing': mo(.056, 4.838, .116), 'Ih': mo(.066, 4.800, .046), 'Ou': mo(.026, 4.800, .044), 'Ee': mo(.080, 4.798, .034, .5), 'Oh': mo(.040, 4.818, .084),
         'Smile': ln(.100, lambda x: 4.764+.046*x*x), 'Frown': ln(.070, lambda x: 4.788-.026*x*x)})
    tx = lambda u: -.032*math.cos(pi*u); tg = lambda w, z, h: (lambda u: -w*math.cos(pi*u), lambda u: z+h*q(u), lambda u: z-h*.6*q(u))
    band(tx, lambda u: 4.768+.020*(tx(u)/.064)**2, lambda u: 4.768+.020*(tx(u)/.064)**2, 'tongue', .010, 16, 4, {'Sing': tg(.032, 4.733, .020), 'Oh': tg(.020, 4.746, .012)})
    ell(0, 4.893, .006, .0035, 'skinsh', .004)
    # 앞머리 그림자
    zz = lambda u: 5.060+.030*abs(math.sin(u*pi*4.5))-.06*(abs(2*u-1)**3)
    band(lambda u: -.300+.600*u, lambda u: 5.27-.02*(2*u-1)**2, zz, 'skinsh', .002, 80, 6)
    return dc.build(arm)

# ======================== 머리카락 / 뿔 ========================
CZ, RX, RY, RZ, CY = 5.08, .445, .455, .475, .03
def D(az, z, l=0.):
    a = rad(az)
    if z > CZ: r = math.sqrt(max(1e-4, 1-((z-CZ)/RZ)**2)); n = unit(V(math.sin(a)*r/RX, -math.cos(a)*r/RY, (z-CZ)/RZ**2)); return V(RX*r*math.sin(a), CY-RY*r*math.cos(a), z)+n*l
    k = 1-.10*(CZ-z)/.4; return V((RX*k+l)*math.sin(a), CY-(RY*k+l)*math.cos(a), z)
def hout(p): return V(p[0]/RX**2, (p[1]-CY)/RY**2, max(0, p[2]-CZ)/RZ**2)
def hair(arm):
    cap = MB('FS_HairCap', 0.0117); P = []
    lowz = lambda a: 5.24 if a < 42 else (5.24-.46*ss(42, 80, a) if a < 80 else 4.78)
    for i in range(20):
        r = []
        for j in range(64):
            az = 360*j/64; k = az if az <= 180 else 360-az; z = lowz(k)+(CZ+RZ*.9995-lowz(k))*math.sin((1-i/19)*pi/2); r.append(D(az, z, -.012))
        P.append(r)
    cap.grid(P, 'hair', 'head', wrap=True, cap=(True, False), flip=True); cap.build(arm)
    fr = MB('FS_HairFront', 0.0101)
    bw = lambda t, p: {'head': 1-float(ss(.35, .9, t))*.8, 'bang': float(ss(.35, .9, t))*.8}
    pf = lambda t: (.35+.65*ss(0, .4, t))*(1-.35*ss(.45, .9, t))*(1-ss(.80, 1.01, t)**1.3)+.008
    B_ = lambda q, wd, col='hair', ln=((.1, .3, .75),), pr=pf, sh=.10: lock(fr, [D(a, z, l) for a, z, l in q], wd, bw, col, 'hairin', thick=.22, bend=.0, out=hout, prof=pr, sh=sh, lines=ln)
    B_([(-6, 5.53, .012), (-22, 5.40, .022), (-31, 5.22, .026), (-30, 5.045, .024)], .078); B_([(6, 5.53, .012), (22, 5.40, .022), (31, 5.22, .026), (30, 5.045, .024)], .078)
    B_([(-3, 5.535, .02), (-13, 5.39, .036), (-20, 5.20, .042), (-18, 5.005, .038)], .074, ln=((-.2, .25, .85),)); B_([(3, 5.535, .02), (13, 5.39, .036), (19, 5.20, .042), (17, 5.010, .038)], .074, ln=((.2, .25, .85),))
    B_([(1, 5.535, .03), (-3, 5.39, .054), (-8, 5.20, .060), (-6, 4.995, .054)], .066, ln=((-.2, .4, .9),)); B_([(1, 5.535, .03), (6, 5.39, .050), (8, 5.20, .056), (4, 4.995, .050)], .064, ln=((.4, .2, .85),))
    for m in (-1, 1): B_([(m*7, 5.52, .03), (m*24, 5.43, .062), (m*37, 5.27, .066), (m*38, 5.10, .058), (m*31, 4.95, .050)], .034, ln=())     # 이마 옆 둥근 가닥
    B_([(2, 5.525, .05), (7, 5.41, .078), (7.5, 5.27, .088), (1, 5.12, .086), (-8, 5.01, .074)], .046, 'streak', (), lambda t: (.12+.88*ss(0, .45, t))*(1-ss(.5, 1.01, t)**1.3)+.01, .25)
    for m in (-1, 1): tube(fr, [D(m*(9+19*u), 5.135+.030*math.sin(pi*min(1, u*1.1+.08)), .092-.035*u) for u in np.linspace(0, 1, 9)], lambda t: .0045*math.sin(pi*min(.97, t*.9+.08))+.0006, 'hairdk', 'head', n=5, th=0., sh=1, m=20)   # 머리 위로 비치는 눈썹
    for s in (-1, 1):
        S = 'L' if s > 0 else 'R'; sw = chain(['head', f'side1{S}', f'side2{S}'], [9, 5.0, 4.83])
        G = lambda *q: [D(s*a, z, l) for a, z, l in q]
        # 정수리의 고리 모양 앞갈래 (안쪽 진분홍)
        lock(fr, G((8, 5.50, .035), (16, 5.500, .085), (30, 5.44, .100), (40, 5.35, .075), (47, 5.24, .035), (52, 5.12, .02)), .058, 'head', 'hair', 'hairdk', thick=.22, bend=.25, out=hout, prof=lambda t: .55+.45*ss(0, .3, t)-.9*ss(.6, 1.05, t))
        lock(fr, G((9, 5.49, .040), (19, 5.462, .062), (29, 5.40, .064), (37, 5.315, .035)), .082, 'head', 'hairdk', thick=.2, bend=.1, out=hout)
        # 얼굴 옆 큰 갈래들: 끝이 하얗게
        k_ = dict(thick=.28, bend=.2, out=hout); tp = lambda t, a=.07, p=1.2: ('hairtip', min(.90, t+.12), a*.9, p*s)
        lock(fr, G((30, 5.48, .02), (42, 5.32, .042), (49, 5.12, .050), (49, 4.97, .055), (39, 4.855, .062), (21, 4.815, .070)), .128, sw, tip=tp(.74, .08), lines=((s*.1, .2, .58),), prof=lambda t: (.35+.65*ss(0, .35, t))*(1-ss(.55, 1.0, t)**1.2)+.01, **k_)
        lock(fr, G((50, 5.46, .015), (62, 5.28, .040), (69, 5.10, .055), (74, 4.98, .110), (82, 4.96, .250)), .135, sw, tip=tp(.70, .09, 2.2), lines=((s*.2, .2, .62),), **k_)
        lock(fr, G((74, 5.44, .012), (82, 5.25, .032), (86, 5.06, .045), (87, 4.90, .090), (92, 4.84, .230)), .13, sw, tip=tp(.72, .08, 2.0), lines=((0, .3, .65),), **k_)
        lock(fr, G((58, 5.10, .015), (60, 4.95, .030), (56, 4.82, .045), (43, 4.745, .062), (24, 4.725, .080)), .105, sw, tip=tp(.68, .08), **k_)
        lock(fr, G((66, 5.02, .010), (68, 4.86, .03), (64, 4.71, .05), (49, 4.625, .065), (31, 4.615, .080)), .110, sw, tip=tp(.70, .07), **k_)
        lock(fr, G((78, 5.02, .010), (82, 4.86, .04), (82, 4.70, .08), (88, 4.60, .18), (95, 4.61, .30)), .115, sw, tip=tp(.66, .09, 2.1), **k_)
        lock(fr, G((74, 4.90, .0), (76, 4.72, .03), (72, 4.56, .06), (62, 4.47, .08), (50, 4.48, .08)), .100, sw, tip=tp(.72, .08), **k_)
    # 뒤통수를 덮는 갈래
    for i in range(11):
        az = 90+18*i; l = .012+.012*(i % 2); lock(fr, [D(az*(1) if az else 0, z, l+q) for z, q in ((5.54, 0), (5.42, .01), (5.22, .02), (5.0, .025), (4.80, .05), (4.62, .11+.03*(i % 3)))], .135, back_w((az+180) % 360-180) if False else 'head', thick=.22, bend=.12, out=hout, prof=lambda t: .4+.6*ss(0, .4, t)-1.0*ss(.6, 1.05, t)+.02)
    fr.build(arm)
    # ---- 뒷머리 ----
    bk = MB('FS_HairBack', 0.0117); out = lambda p: V(p[0]*1.1, p[1]-.10, .12)
    rng = np.random.default_rng(4)
    P = []                                                      # 안쪽 진분홍 덩어리
    for z in np.linspace(5.0, 4.22, 16): P.append([hp(a, z, -.10-.03*math.sin(a*.12)) for a in np.linspace(98, 262, 40)])
    W = [[back_w((a+180) % 360-180)(0, P[i][j]) for j, a in enumerate(np.linspace(98, 262, 40))] for i in range(16)]
    bk.grid(P, 'hairin', lambda i, j: W[i][j], flip=True, th=0.)
    wrapw = lambda az: back_w((az+180) % 360-180)
    for i in range(12):                                         # 안쪽 층: 몸 옆으로 보이는 장미색
        az = 100+160*i/11; f = 8*(1 if az > 180 else -1)
        lock(bk, [hp(az+f*.5*math.sin(k*1.9+i), z, -.09+.03*math.sin(k*2+i)) for k, z in enumerate(np.linspace(4.9, 3.78+.1*(i % 2), 6))]+[hp(az-f, 3.68+.1*(i % 2), .0)], .20, wrapw(az), 'hair', thick=.3, bend=.2, out=out, tip=('hairtip', .74, .09, i*1.3))
    def big(az, zt, l0, wd, seed, tb):                          # 바깥 층: S자 물결, 끝은 위로 말리는 고리
        pts = [hp(az+8*math.sin(k*1.5+seed)*k/6, z, l0+.055*math.sin(k*1.9+seed)*min(1, k/2)) for k, z in enumerate(np.linspace(5.02, zt, 7))]; e = pts[-1]; o = unit(V(e[0], (e[1]-.25)*.8, 0))
        pts += [e+o*.11+V(0, 0, -.10), e+o*.27+V(0, 0, -.08), e+o*.36+V(0, 0, .04)]
        lock(bk, pts, wd, wrapw(az), 'hair', thick=.30, bend=.2, out=out, n=40, prof=lambda t: (.55+.45*ss(0, .25, t))*(1-ss(.60, 1.0, t)**1.2)+.01, tip=('hairtip', tb, .10, seed), lines=((.3*math.sin(seed), .35, .56),))
    for i in range(11): big(98+164*i/10, 3.74+.17*(i % 3 == 1)+.09*(i % 2), .0, .25, i*1.3+.6, .60+.05*math.sin(i*2.2))
    for i in range(10):                                         # 실루엣의 말린 불꽃 플릭
        az = 100+160*i/9; z0 = (4.36, 4.04, 4.62)[i % 3]+.05*math.sin(i*2.4); q = hp(az, z0, .0); o = unit(V(q[0], (q[1]-.2)*.8, 0)); L = (.34, .40, .26)[i % 3]
        lock(bk, [q-o*.08+V(0, 0, .26), q+o*.02+V(0, 0, .10), q+o*.10+V(0, 0, -.05), q+o*(.12+L*.5)+V(0, 0, -.11), q+o*(.12+L)+V(0, 0, -.01)], .17, wrapw(az), 'hair', thick=.35, bend=.2, out=lambda p, o=o: V(0, 0, 1)+o*.8, n=26, prof=lambda t: ss(-.3, .3, t)*(1-ss(.4, 1, t))+.01, tip=('hairtip', .46, .10, i*1.7))
    for s in (-1, 1):                                           # 어깨 뒤에서 앞으로 보이는 가닥
        for az, zt, c in ((96, 3.86, 'hair'), (92, 4.08, 'hair')):
            lock(bk, [hp(s*(az+5*math.sin(k*1.8)), z, -.02+.035*math.sin(k*2.1)) for k, z in enumerate(np.linspace(4.92, zt, 6))]+[hp(s*(az-2), zt-.08, .10), hp(s*(az-1), zt-.05, .22), hp(s*az, zt+.05, .28)], .17, back_w(s*az), c, thick=.32, bend=.2, out=out, n=32, tip=('hairtip', .62, .10, s*1.1+az), lines=((0, .4, .6),))
    bk.build(arm)
    # ---- 귀처럼 움직이는 긴 머리 ----
    er = MB('FS_EarHair', 0.0122)
    for s in (-1, 1):
        S = 'L' if s > 0 else 'R'; M = V(s, 1, 1); c = curve([p*M for p in EARP]); nt, K = 40, 9; P = []
        prof = lambda t: (.062+.058*ss(0, .55, t))*math.sqrt(max(0, 1-max(0, (t-.86)/.14)**2))+.003
        TS = np.sin(np.linspace(0, pi/2, nt))
        for t in TS:
            d = unit(c(min(t+.003, 1))-c(max(t-.003, 0))); up = unit(V(0, 0, 1)-d*d[2]); o = unit(np.cross(d, up)); o = o if o[1] < 0 else -o; w = prof(t); r = []
            for q in np.linspace(-1, 1, K): r.append(c(t)+up*w*q+o*w*(.30*(1-q*q)))
            for q in np.linspace(1, -1, K)[1:-1]: r.append(c(t)+up*w*q-o*w*(.30*(1-q*q)))
            P.append(r)
        ew = lambda i, j: (lambda x: {**({'head': 1-x*4} if x < .25 else {}), **{f'ear{k+1}{S}': max(0, 1-abs(x*4-.5-k)) if 0 < k < 3 else max(0, min(1, (1.5-x*4) if k == 0 else (x*4-2.5)))*(min(1, x*4) if x < .25 else 1) for k in range(4)}})(TS[i])
        er.grid(P, lambda i, j: 'hairtip' if j < 1 or j >= 15 else 'hair', ew, wrap=True, cap=(True, True), flip=s > 0)
        # 장식은 귀 앞면 위에 얹는 데칼
        def E(t, q, off):
            d = unit(c(min(t+.003, 1))-c(max(t-.003, 0))); up = unit(V(0, 0, 1)-d*d[2]); o = unit(np.cross(d, up)); o = o if o[1] < 0 else -o; w = prof(t); return c(t)+up*w*q+o*(w*.30*(1-q*q)+off)
        def dec(tq, col, off): er.grid([[E(t, q, off) for t, q in r] for r in tq], col, lambda i, j: ew(int(np.searchsorted(TS, min(tq[i][j][0], .999))), 0), th=0.)
        if s > 0:                                              # 검은 톱니 패치
            for t0, t1, q0, q1 in ((.56, .74, .55, 1.03), (.56, .62, .15, 1.03), (.68, .74, .15, 1.03)): dec([[(t, q) for q in np.linspace(q0, q1, 6)] for t in np.linspace(t0, t1, 6)], 'black', .010)
        else:                                                  # 초승달 무늬
            r = []
            for a in np.linspace(-1.9, 1.9, 18):
                ct, cq = .73, .55; r.append([(ct+.075*math.cos(a)*k-.0*(1-k), cq+.62*math.sin(a)*k) for k in (1, .93, .86)])
            dec(r, 'ink', .008); dec([[(.73+.075*math.cos(a)*k, .55+.62*math.sin(a)*k) for k in np.linspace(.0, .86, 4)] for a in np.linspace(-1.9, 1.9, 18)], 'streak', .008)
    er.build(arm)
    hn = MB('FS_Horns', 0.0117)
    for s in (-1, 1):
        pts = [V(s*x, y, z) for x, y, z in ((.30, .10, 5.25), (.40, .11, 5.36), (.475, .10, 5.445), (.545, .075, 5.475), (.605, .05, 5.435), (.622, .03, 5.35), (.600, .02, 5.275))]
        lo = tube(hn, pts, lambda t: .100*(1-t)**.60+.004, 'hornd' if s < 0 else 'horn', 'head', n=20, m=36)
        for t in (.16, .29, .42, .55, .68): tube(hn, [lo.p(t+.02*math.cos(a), a, .003) for a in np.linspace(0, 2*pi, 25)], .0035, 'stitch', 'head', n=5, m=40, cap=False, th=0., sh=1)
    hn.build(arm)

# ======================== 몸통 / 옷 ========================
TZ = [4.70, 4.60, 4.53, 4.48, 4.42, 4.34, 4.22, 4.08, 3.96, 3.84, 3.72, 3.60]
tw = interp(TZ, [.085, .088, .110, .19, .285, .318, .312, .288, .250, .236, .252, .29]); tf = interp(TZ, [.080, .082, .092, .11, .135, .155, .175, .18, .165, .155, .165, .19])
tb = interp(TZ, [.085, .088, .10, .125, .15, .17, .175, .17, .155, .15, .165, .20])
Z = lambda t: 4.70-1.10*t; T = lambda z: (4.70-z)/1.10
def bust(t, a):
    if math.cos(a) < 0: return 0
    z = Z(t); x = tw(z)*math.sin(a); e = 0
    for s in (-1, 1):
        dz = z-4.150; e += math.exp(-((x-s*.145)/.135)**2-(dz/(.165 if dz > 0 else .105))**2)
    return V(x*.30*e/max(.2, abs(x)*3+.4), -.205*min(e, 1.05), 0)
TORSO = Loft(lambda t: V(0, .03, Z(t)), lambda t: tw(Z(t)), lambda t: tf(Z(t)), lambda t: tb(Z(t)), fixed=True, n=2.25, disp=bust)
def tws(z):
    w = {}; r = 1.
    for n, h in (('hips', 3.80), ('spine', 4.06), ('chest', 4.54)): k = float(1-ss(h-.08, h+.08, z)); w[n] = r*k; r *= 1-k
    w['neck'] = r; return w
def line(mb, lo, tas, r, col, w, off=.004, sh=1.): tube(mb, [lo.p(t, a, off) for t, a in tas], r, col, w, n=5, th=0., sh=sh, m=max(4, len(tas)*2))
def body(arm):
    nk = MB('FS_Neck', 0.0106); tube(nk, [V(0, .04, 4.82), V(0, .035, 4.66), V(0, .03, 4.5)], .082, 'skin', 'neck', n=20, m=6, sh=-.9); nk.build(arm)
    sh = MB('FS_Shirt', 0.0117); ts = np.linspace(T(4.60), T(3.70), 64)
    def sc(i, j):
        a = 2*pi*(j+.5)/72; z = Z(ts[i]); x = math.sin(a)*tw(z)
        return 'shirt'
    sh.grid([[TORSO.p(t, 2*pi*j/72) for j in range(72)] for t in ts], sc, lambda i, j: tws(Z(ts[i])), wrap=True, flip=True, sh=.55)
    pu = lambda a: 4.075+.020*math.sin(min(abs(a), 1.5)/1.5*pi)
    aa_ = np.linspace(-1.5, 1.5, 70); sh.grid([[TORSO.p(T(3.80+(pu(a)-3.80)*u), a, .003) for a in aa_] for u in np.linspace(1, 0, 14)], 'purple', lambda i, j: tws(pu(0)-.27*i/13), flip=True, th=0., sh=1.)
    sh.build(arm)
    de = MB('FS_ShirtDetail', 0.0064); tz = lambda z: tws(z)
    P = [[TORSO.p(t, a, .009) for a in np.linspace(-.125, .125, 7)] for t in np.linspace(T(4.56), T(3.86), 34)]
    de.grid(P, lambda i, j: 'purple' if i > 22 else 'shirt', lambda i, j: tws(4.56-.64*i/33), th=0., flip=True, sh=.6)
    for a in (-.125, .125): line(de, TORSO, [(T(z), a) for z in np.linspace(4.5, 3.86, 20)], .0045, 'dark', lambda t: tws(4.5-.58*t), .009)
    for s in (-1, 1): line(de, TORSO, [(T(z), s*(.62+.10*math.sin((z-3.9)*5))) for z in np.linspace(4.42, 3.86, 20)], .0060, 'black', lambda t: tws(4.42-.5*t), .003)
    for s, q0 in ((-1, .34), (1, .34), (-1, .95), (1, .95)): line(de, TORSO, [(T(z), s*(q0+.08*math.sin((z-3.9)*5))) for z in np.linspace(4.36, 3.88, 16)], .0032, 'black', lambda t: tws(4.36-.48*t), .003)
    for z in (4.26, 4.17, 4.06, 3.985):
        c = TORSO.p(T(z), 0, .012); de.grid([[c+V(.017*r*math.sin(q), -.008*(1-r*r), .017*r*math.cos(q)) for q in np.linspace(0, 2*pi, 13)] for r in (.01, .6, 1)], 'black', tws(z), th=0.)
    de.build(arm)
    # ---- 스탠드 칼라 + 스티치 ----
    cl = MB('FS_Collar', 0.0096); col = Loft(lambda t: V(0, .032+.006*t, 4.655-.125*t), lambda t: .098+.014*t, lambda t: .098+.014*t, fixed=True)
    cl.grid(col.grid(6, 40), 'dark', 'neck', wrap=True, flip=True); cl.grid([[p*V(.93, .93, 1)+V(0, .002, 0) for p in r] for r in col.grid(2, 40, 0, .3)], 'dark2', 'neck', wrap=True, th=0.)
    line(cl, col, [(.42, a) for a in np.linspace(.25, 2*pi-.25, 40)], .003, 'stitch', 'neck')
    for a in np.linspace(.32, 2*pi-.32, 22): line(cl, col, [(.22, a), (.62, a)], .003, 'stitch', 'neck')
    # ---- 세일러 칼라: 몸통 표면을 띄운 판. 앞은 뾰족, 뒤는 사각 ----
    def reach(a):
        k = abs(a)
        return float(np.interp(k, [.0, .06, .66, 1.05, 1.5, 2.0, 2.45, pi], [4.50, 4.48, 4.185, 4.34, 4.42, 4.36, 4.18, 4.17]))
    aa = np.r_[np.linspace(-pi, pi, 97)]
    def C(a, u, o=0.):
        z = 4.545+(reach(a)-4.545)*u; t = T(z); p = TORSO.p(t, a, .022+.018*u+o); return p
    def G(sgn):
        A = np.linspace(.06, pi, 50)*sgn; return A, [[C(a, u) for a in A] for u in np.linspace(0, 1, 12)]
    for s in (-1, 1):
        A, g = G(s); cl.grid(g, 'dark', 'chest', flip=s > 0, sh=.05)
        tube(cl, [C(a, 1., .002) for a in A], .0075, 'ink', 'chest', n=6, m=150, th=0.)
        tube(cl, [C(a, .84, .005) for a in A[4:]], .0042, 'stitch', 'chest', n=5, m=110, th=0., sh=1)
        tube(cl, [C(a, u, .005) for u in np.linspace(.15, .84, 6) for a in (A[4],)], .0042, 'stitch', 'chest', n=5, th=0., sh=1)
        q = C(s*.64, .66, .006); 
        for dx, dz in ((.016, 0), (0, .016)): tube(cl, [q-V(dx, 0, dz), q+V(dx, 0, dz)], .0035, 'stitch', 'chest', n=4, th=0., sh=1)
    cl.build(arm)
    # ---- 리본 + 종 ----
    bo = MB('FS_Bow', 0.0096); bc = V(0, -.215, 4.435)
    for s in (-1, 1):
        P = []
        for t in np.linspace(0, 1, 14):
            h = .030+.088*ss(0, .75, t)-.012*ss(.85, 1, t); d = .022+.034*math.sin(pi*min(1, t*1.05)); c = bc+V(s*(.015+.185*t), .03*t*t+.0, .012*t); n = 18
            P.append([c+V(0, -d*math.cos(2*pi*j/n)*(1-.35*abs(math.sin(2*pi*j/n))), h*math.sin(2*pi*j/n)) for j in range(n)])
        bo.grid(P, 'black', 'bow', wrap=True, cap=(True, True), flip=s > 0, sh=.12)
        for t0, sl in ((.35, 1), (.35, -1)): tube(bo, [bc+V(s*(.03+.10*k), -.050-.006*k, sl*(.006+.030*k)) for k in (0, .5, 1)], lambda t: .004*(1-t)+.001, 'dark', 'bow', n=4, th=0., sh=1)
        P = []
        for t in np.linspace(0, 1, 10):
            c = bc+V(s*(.02+.115*t), -.012-.03*t, -.03-.175*t); w = .030+.035*t; xd = unit(V(.9, 0, s*.45)); tip = .045*t**4
            P.append([c+xd*w*q+V(0, -.007*math.sin(q*4), -tip*(1-2*abs(abs(q)-.0) if False else -abs(q)*1.6+.8)) for q in np.linspace(-1, 1, 9)])
        bo.grid(P, 'black', 'bow', sh=.12); bo.grid([[p+V(0, .006, 0) for p in r] for r in P], 'black', 'bow', flip=True)
    tube(bo, [bc+V(0, -.030, .035), bc+V(0, -.034, -.035)], .036, 'black', 'bow', n=14, m=6, sh=.1); bo.build(arm)
    be = MB('FS_Bell', 0.0085); pr = interp([0, .12, .3, .6, .82, .93, 1.], [.010, .026, .034, .042, .058, .074, .076])
    b0 = V(0, -.292, 4.485); L = .145
    be.grid([[b0+V(pr(t)*math.sin(q), -pr(t)*math.cos(q), -L*t) for q in np.linspace(0, 2*pi, 25)[:-1]] for t in np.linspace(0, 1, 18)], 'bell', 'bell', wrap=True, cap=(True, False), flip=True)
    be.grid([[b0+V(pr(t)*.93*math.sin(q), -pr(t)*.93*math.cos(q), -L*t) for q in np.linspace(0, 2*pi, 25)[:-1]] for t in np.linspace(.5, 1, 6)], 'grey', 'bell', wrap=True, th=0.)
    tube(be, [b0+V(0, 0, -L*.7), b0+V(0, 0, -L*1.08), b0+V(0, 0, -L*1.2)], lambda t: .008+.012*ss(.5, .8, t), 'bell', 'bell', n=10, m=10); be.build(arm)
    # ---- 코르셋 벨트 ----
    co = MB('FS_Corset', 0.0117); CZt, CZb = 3.880, 3.67
    Lb = Loft(lambda t: V(0, .03, CZt+(CZb-CZt)*t), lambda t: tw(CZt+(CZb-CZt)*t)+.022, lambda t: tf(CZt+(CZb-CZt)*t)+.030, lambda t: tb(CZt+(CZb-CZt)*t)+.022, fixed=True, n=2.3); zt = lambda t: tws(CZt+(CZb-CZt)*t)
    co.grid(Lb.grid(10, 56), 'dark', lambda i, j: zt(i/9), wrap=True, flip=True, sh=.05); co.grid([[p*V(.9, .9, 1) for p in r] for r in Lb.grid(2, 56, 0, .1)], 'black', tws(3.97), wrap=True, th=0.)
    for t in (.05, .95): line(co, Lb, [(t, a) for a in np.linspace(0, 2*pi, 60)], .0045, 'black', zt(t), .002)
    line(co, Lb, [(.20, 0), (.86, 0)], .0065, 'stitch', zt(.5), .006); line(co, Lb, [(.55, a) for a in np.linspace(-.26, .26, 5)], .0065, 'stitch', zt(.5), .006)
    for s in (-1, 1):
        line(co, Lb, [(t, s*.62) for t in (.02, .5, .98)], .006, 'black', zt(.5), .003)
        for t in (.2, .4, .6, .8):
            c = Lb.p(t, s*.80, .008); tube(co, [c, c+V(s*.002, -.007, 0)], .0085, 'black', zt(t), n=8, th=0.)
    co.build(arm); return Lb

def skirt(arm):
    sk = MB('FS_Skirt', 0.0128); N = 120
    def rr(z): return interp([3.72, 3.60, 3.40, 3.10, 2.92], [.275, .36, .55, .78, .87])(z)
    def S(a, z, off=0., wave=0.):
        r = rr(z)+off+wave; return V(r*math.sin(a), .05-r*.80*math.cos(a), z)
    fold = lambda a, z: .020*ss(3.6, 2.95, z)*math.sin(8*a+.6)
    def w(a, z):
        k = float(ss(3.70, 3.15, z)); q = (a/(2*pi)*8) % 8; i = int(q); f = q-i; return {'hips': 1-k, f'skirt{i}': k*(1-f), f'skirt{(i+1)%8}': k*f}
    A = [2*pi*j/N for j in range(N)]; zs = np.linspace(3.73, 2.92, 20)
    sk.grid([[S(a, z, 0, fold(a, z)) for a in A] for z in zs], 'skirt', lambda i, j: w(A[j], zs[i]), wrap=True, flip=True)
    def ruffle(z0, z1, o0, o1, freq, amp, ph, col):             # 프릴: 아래로 갈수록 물결이 커짐
        M = 240; AA = [2*pi*j/M for j in range(M)]; us = np.linspace(0, 1, 9); P = []
        for u in us:
            z = z0+(z1-z0)*u; P.append([S(a+amp*.55*u*math.sin(2*freq*a+ph)/1.0, max(z, 2.92), o0+(o1-o0)*u, amp*u*math.sin(freq*a+ph))*V(1, 1, 0)+V(0, 0, z+.030*u*math.cos(freq*a+ph)) for a in AA])
        ww = lambda i, j: w(AA[j], 2.95)
        tube(sk, [P[-1][j]+V(0, 0, .004) for j in range(0, M, 2)]+[P[-1][0]+V(0, 0, .004)], .0055, 'shine', lambda t: w(2*pi*t*.999, 2.95), n=4, th=0., m=M, sh=1)
        sk.grid(P, col, ww, wrap=True, flip=True); sk.grid([[p*V(.985, .985, 1) for p in r] for r in P], 'black', ww, wrap=True, th=0.)
    ruffle(3.00, 2.74, -.01, .12, 13, .088, .4, 'frill'); ruffle(2.88, 2.58, -.08, .03, 15, .075, 1.9, 'skirt')
    # 앞치마 판 + 테두리선 + 주름 그림자
    am = lambda z: interp([3.71, 3.3, 2.97], [.62, .60, .62])(z); za = np.linspace(3.715, 2.965, 16)
    AP = lambda q, z, o: S(q*am(z), z, o, fold(q*am(z), z))
    sk.grid([[AP(q, z, .030) for q in np.linspace(-1, 1, 26)] for z in za], 'skirt', lambda i, j: w((np.linspace(-1, 1, 26)[j]*am(za[i])) % (2*pi), za[i]), flip=True, sh=.04)
    for zz, qq in ((za, lambda i: -.9), (za, lambda i: .9)):
        P = [AP(qq(0)/.9, z, .034) for z in zz]; tube(sk, P, .007, 'ink', lambda t: w((qq(0)*.6) % (2*pi), 3.7-.75*t), n=4, th=0., m=26); P = [AP(qq(0), z, .034) for z in zz[:-1]]; tube(sk, P, .004, 'shine', lambda t: w((qq(0)*.6) % (2*pi), 3.7-.75*t), n=4, th=0., m=26)
    tube(sk, [AP(q, 3.0, .034) for q in np.linspace(-1, 1, 16)], .007, 'ink', w(0, 3.0), n=4, th=0., m=30)
    tube(sk, [AP(q, 3.035, .034) for q in np.linspace(-.9, .9, 16)], .004, 'shine', w(0, 3.0), n=4, th=0., m=30)
    def fold_sh(pts, wd, col='black'): tube(sk, [AP(q, z, .029) for q, z in pts], lambda t: wd*math.sin(pi*min(1, t*.9+.08))+.001, col, lambda t: w((pts[0][0]*.6) % (2*pi), pts[0][1]+(pts[-1][1]-pts[0][1])*t), n=6, th=0., flat=.35)
    fold_sh([(-.45, 3.66), (-.15, 3.60), (.30, 3.62), (.62, 3.67)], .014); fold_sh([(-.30, 3.30), (-.10, 3.16), (.12, 3.22), (.42, 3.42)], .024); fold_sh([(.55, 3.50), (.42, 3.25), (.36, 3.05)], .012); fold_sh([(-.62, 3.50), (-.58, 3.25), (-.50, 3.08)], .010)
    for pts, wd in (([(-.62, 3.60), (-.35, 3.44), (-.02, 3.34), (.34, 3.20)], .017), ([(-.50, 3.50), (-.30, 3.34), (-.12, 3.24)], .013), ([(.78, 3.60), (.72, 3.35), (.74, 3.12)], .008)): fold_sh(pts, wd, 'shine')     # 광택
    # 안감 바지 + 속치마
    sk.grid([[V(rr(max(z, 2.92))*.90*math.sin(a), .05-rr(max(z, 2.92))*.72*math.cos(a), z) for a in A] for z in np.linspace(3.6, 2.72, 8)], 'black', lambda i, j: w(A[j], 3.6-.8*i/7), wrap=True, th=0.)
    return sk.build(arm)

def arms(arm):
    ar = MB('FS_Sleeves', 0.0117); hd = MB('FS_Gloves', 0.0090)
    for s in (-1, 1):
        S = 'L' if s > 0 else 'R'; M = V(s, 1, 1); fl = s > 0; c = curve([p*M for p in (SH-V(.10, 0, -.04), SH, SH*.5+EL*.5, EL, EL*.5+WR*.5, WR+AD*.01)])
        tl = np.linspace(0, 1, 200); de = tl[np.argmin([np.linalg.norm(c(t)-EL*M) for t in tl])]; ds = tl[np.argmin([np.linalg.norm(c(t)-SH*M) for t in tl])]
        r = interp([0, ds*.6, ds+.05, ds+.13, ds+.21, ds+.235, ds+.27, de, de+.12, .82, 1], [.09, .112, .132, .158, .176, .104, .100, .088, .094, .102, .102])
        L = Loft(c, r, r, front=V(0, -1, .02))
        def w(t):
            a = float(ss(ds-.05, ds+.10, t)); b = float(ss(de-.075, de+.075, t)); return {'clav'+S: 1-a, 'uparm'+S: a*(1-b), 'forearm'+S: a*b}
        ts = np.r_[np.linspace(0, ds+.21, 14), np.linspace(ds+.235, 1, 30)]
        ar.grid([[L.p(t, 2*pi*j/28) for j in range(28)] for t in ts], 'dark', lambda i, j: w(ts[i]), wrap=True, cap=(True, True), flip=True)
        # 어깨 십자 스티치
        for a0 in (.15, .55, .95):
            a = s*a0; line(ar, L, [(ds+.02, a), (ds+.085, a)], .0042, 'stitch', w(ds+.05), .004); line(ar, L, [(ds+.062, a-.11), (ds+.062, a+.11)], .0042, 'stitch', w(ds+.05), .004)
        # 팔꿈치 주름
        for t0, a0 in ((de-.05, .5), (de+.02, .9), (ds+.18, .3), (de+.16, -.2)):
            tube(ar, [L.p(t0+.035*k, s*(a0-.35*k), .001) for k in (-1, 0, 1)], lambda t: .012*math.sin(pi*t)+.001, 'black', w(t0), n=6, th=0., flat=.4)
        # 넓은 커프스
        c0, c1 = WR*M-AD*M*.215, WR*M+AD*M*.035; Cc = Loft(lambda t: c0+(c1-c0)*t, lambda t: .138+.030*t, lambda t: .138+.030*t, front=V(0, -1, .02))
        P = [[c0+(p-c0)*.75 for p in Cc.grid(2, 32, 0, .01)[0]]]+Cc.grid(8, 32)+[[c1+(p-c1)*.60-AD*M*.02 for p in Cc.grid(2, 32, .99, 1)[1]]]
        ar.grid(P, lambda i, j: 'dark' if i < 8 else 'black', 'forearm'+S, wrap=True, flip=True, cap=(True, True))
        line(ar, Cc, [(.16, a) for a in np.linspace(0, 2*pi, 40)], .0045, 'stitch', 'forearm'+S)
        for a in np.linspace(0, 2*pi, 17)[:-1]: line(ar, Cc, [(.03, a), (.30, a)], .0042, 'stitch', 'forearm'+S)
        # ---- 장갑 손 ----
        hc = [WR-AD*.02, WR+AD*.04, WR+AD*.11, WR+AD*.18, WR+AD*.205]; pw = interp([0, .27, .58, .89, 1], [.052, .060, .083, .082, .070]); pt = interp([0, .27, .58, .89, 1], [.042, .045, .046, .038, .026])
        cc = curve([p*M for p in hc]); Hh = Loft(cc, pw, pt, front=(-PN if False else PN)*M, n=2.6)
        hd.grid(Hh.grid(12, 24), 'glove', 'hand'+S, wrap=True, cap=(True, True), flip=True)
        def finger(nm, r0):
            js = [BONES[f'{nm}{k}{S}'][0] for k in (1, 2, 3)]+[BONES[f'{nm}3{S}'][1]]; js[0] = js[0]-unit(js[1]-js[0])*.03
            cv = curve(js); cum = np.r_[0, np.cumsum([np.linalg.norm(js[k+1]-js[k]) for k in range(3)])]; cum /= cum[-1]
            def fwt(t): 
                b1 = float(ss(cum[1]-.07, cum[1]+.07, t)); b2 = float(ss(cum[2]-.07, cum[2]+.07, t)); return {f'{nm}1{S}': 1-b1, f'{nm}2{S}': b1*(1-b2), f'{nm}3{S}': b1*b2}
            R = lambda t: r0*(1-.18*t)*math.sqrt(max(.02, 1-max(0, (t-.86)/.14)**2)); lo = Loft(cv, R, R, front=PN*M); tt = np.r_[np.linspace(0, .86, 16), np.linspace(.88, 1, 7)]
            hd.grid([[lo.p(t, 2*pi*j/14) for j in range(14)] for t in tt], 'glove', lambda i, j: fwt(tt[i]), wrap=True, cap=(True, True), flip=True)
            nl = 'nailp'                  # 손톱 삼각 무늬
            hd.grid([[lo.p(.80+.13*u, (q-.5)*1.5*(1-u*.9), .0025) for q in np.linspace(0, 1, 5)] for u in np.linspace(0, 1, 5)], nl, {f'{nm}3{S}': 1.}, th=0., sh=1)
        for nm, r0 in (('index', .0235), ('mid', .0245), ('ring', .0235), ('pinky', .0205), ('thumb', .026)): finger(nm, r0)
    ar.build(arm); hd.build(arm)

def legs(arm):
    lg = MB('FS_Legs', 0.0117); sh = MB('FS_Shoes', 0.0106)
    for s in (-1, 1):
        S = 'L' if s > 0 else 'R'; M = V(s, 1, 1); c = lambda z: interp([.30, .50, 1.2, 1.95, 2.6, 3.45], np.array([V(.17, .085, .30), V(.167, .07, .50), V(.17, .045, 1.2), V(.120, -.01, 1.95), V(.158, .01, 2.6), V(.15, .03, 3.45)]))(z)*M
        r = interp([.30, .42, .62, .95, 1.40, 1.75, 1.95, 2.10, 2.45, 2.75, 3.1, 3.45], [.056, .054, .062, .090, .112, .098, .098, .110, .146, .165, .176, .176])
        L = Loft(lambda t: c(3.45-3.15*t), lambda t: r(3.45-3.15*t), lambda t: r(3.45-3.15*t), front=V(0, -1, 0)); zt = lambda z: (3.45-z)/3.15
        def w(z): k = float(1-ss(1.83, 2.07, z)); f = float(1-ss(.44, .56, z)); return {'thigh'+S: 1-k, 'shin'+S: k*(1-f), 'foot'+S: k*f}
        zs = np.r_[np.linspace(3.45, 2.50, 10), np.linspace(2.485, 1.06, 28), np.linspace(1.045, .30, 16)]
        col = lambda i, j: 'skin' if zs[i] > 2.49 else ('stock' if zs[i] > 1.05 else 'grey')
        lg.grid([[L.p(zt(z), 2*pi*j/28, .007 if 1.05 < z < 2.49 else 0) for j in range(28)] for z in zs], col, lambda i, j: w(zs[i]), wrap=True, flip=True, cap=(True, True))
        for z in (2.49, 2.33): line(lg, L, [(zt(z), a) for a in np.linspace(0, 2*pi, 32)], .005 if z > 2.4 else .003, 'black', w(z), .008)
        for z, n in ((2.41, 22), (1.07, 18)):
            line(lg, L, [(zt(z), a) for a in np.linspace(0, 2*pi, 32)], .004, 'stitch', w(z), .010)
            for a in np.linspace(0, 2*pi, n+1)[:-1]: line(lg, L, [(zt(z+.035), a), (zt(z-.035), a)], .0036, 'stitch', w(z), .010)
        lg.grid([[L.p(zt(z), 2*pi*j/28, .010) for j in range(28)] for z in (.84, .82, .79, .77)], 'dark', w(.8), wrap=True, flip=True)
        # 힐: 발등이 파인 펌프스
        fc = curve([p*M for p in (V(.17, .135, .335), V(.17, .09, .30), V(.17, .01, .235), V(.172, -.09, .125), V(.174, -.19, .062), V(.176, -.29, .048), V(.177, -.36, .045))])
        fr = interp([0, .15, .35, .55, .75, .9, 1], [.05, .070, .070, .078, .080, .052, .008]); fh = interp([0, .15, .35, .55, .75, .9, 1], [.055, .085, .075, .058, .044, .032, .010])
        F = Loft(fc, fr, fh, front=V(0, -.3, 1)); fw_ = 'foot'+S
        sh.grid(F.grid(22, 24), lambda i, j: 'grey' if (3 < i < 13 and (j < 5 or j > 18)) else 'dark2', fw_, wrap=True, cap=(True, True), flip=True)
        tube(sh, [F.p(t, a, .003) for t, a in ((.18, 1.35), (.35, 1.33), (.5, 1.05), (.585, .5), (.60, 0), (.585, -.5), (.5, -1.05), (.35, -1.33), (.18, -1.35))], .005, 'black', fw_, n=5, th=0., m=40)
        tube(sh, [p*M for p in (V(.17, .135, .30), V(.17, .150, .18), V(.17, .150, .0))], lambda t: .046*(1-t)**.7+.020, 'dark2', fw_, n=14, m=12)
    lg.build(arm); sh.build(arm)

def tail(arm, n=420, m=96):
    tl = MB('FS_Tail', 0.0128); c = curve(TAILP); r = interp([0, .1, .3, .5, .7, .85, 1], [.19, .215, .21, .185, .135, .08, .008]); L = Loft(c, r, r, front=V(-1, -.3, 0))
    ts = np.linspace(0, 1, n)
    def blotch(t, a): return math.sin(t*41+1.7*math.sin(a*2+t*9))+math.sin(a*2-t*17+2)+.8*math.sin(a*3+t*63)
    cum = np.r_[0, np.cumsum([np.linalg.norm(TAILP[k+1]-TAILP[k]) for k in range(9)])]; cum /= cum[-1]
    def w(t):
        q = min(8.999, np.interp(t, cum, range(10))); x = q-.5; i = int(math.floor(x)); f = x-i
        if i < 0: return {'tail1': 1.}
        return {f'tail{i+1}': 1-f, f'tail{min(i+2, 9)}': f} if i < 8 else {'tail9': 1.}
    tl.grid([[L.p(t, 2*pi*j/m) for j in range(m)] for t in ts], lambda i, j: 'patch' if blotch(ts[i], 2*pi*j/m) > 1.35-1.1*ts[i] else 'dark2', lambda i, j: w(ts[i]), wrap=True, cap=(True, True), flip=True); return tl.build(arm)

def build(tn=420, tm=96):
    bpy.ops.wm.read_factory_settings(use_empty=True); mats(); arm = skeleton()
    face(arm); hair(arm); body(arm); skirt(arm); arms(arm); legs(arm); tail(arm, tn, tm); return arm
