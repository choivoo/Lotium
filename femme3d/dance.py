"""영상 속 춤을 16프레임 루프로 재현. 사용: dance.py 출력폴더 [모드] [프레임...]   모드: clip | full | turn"""
from view import *
N = 16
def hold(p, k=1.5): return math.tanh(k*math.cos(p))/math.tanh(k)      # 위/아래에서 버티고 빠르게 이동
def low(p, lag=0.): return .5-.5*hold(p-lag)                           # 0=위, 1=아래
class Pose:
    def __init__(s, arm):
        s.a = arm; s.pb = arm.pose.bones
        for b in s.pb: b.rotation_mode = 'QUATERNION'
        s.rest = {b.name: arm.data.bones[b.name].matrix_local.to_3x3() for b in s.pb}
    def clear(s):
        for b in s.pb: b.matrix_basis = Matrix()
    def rot(s, n, axis, deg):                                          # 뼈대 공간의 축 기준 회전(누적)
        M = s.rest[n]; q = Matrix.Rotation(rad(deg), 3, Vector(axis)); s.pb[n].rotation_quaternion = (M.inverted() @ q @ M).to_quaternion() @ s.pb[n].rotation_quaternion
    def loc(s, n, v): s.pb[n].location = s.rest[n].inverted() @ Vector(v)
    def upd(s): bpy.context.view_layer.update()
    def setrot(s, n, R):                                               # 뼈대 공간의 절대 방향 지정
        s.upd(); h = s.pb[n].head.copy(); z = s.pb[n].scale.copy(); s.pb[n].matrix = Matrix.Translation(h) @ (R @ s.rest[n]).to_4x4(); s.pb[n].scale = z; s.upd()
    def aim(s, n, d):
        r = (BONES[n][1]-BONES[n][0]); s.setrot(n, Vector(r).rotation_difference(Vector(d)).to_matrix())
    def ik(s, S, tgt, pole):                                           # 2본 IK
        s.upd(); h = np.array(s.pb['uparm'+S].head); L1 = np.linalg.norm(EL-SH); L2 = np.linalg.norm(WR-EL); v = tgt-h; d = min(np.linalg.norm(v), (L1+L2)*.995); v = unit(v)
        c = (L1*L1+d*d-L2*L2)/(2*L1*d); p = unit(pole-v*np.dot(pole, v)); e = h+v*L1*c+p*L1*math.sqrt(max(0, 1-c*c)); s.aim('uparm'+S, e-h); s.aim('forearm'+S, h+v*d-e)
    def hand(s, S, d, back):
        m = V(1 if S == 'L' else -1, 1, 1); a, b = AD*m, PN*m; d = unit(d); back = unit(back-d*np.dot(back, d))
        A = Matrix([a, b, np.cross(a, b)]).transposed(); B = Matrix([d, back, np.cross(d, back)]).transposed(); s.setrot('hand'+S, B @ A.transposed())
    def curl(s, S, deg, thumb=0):
        m = V(1 if S == 'L' else -1, 1, 1); a, b = AD*m, PN*m; ax = np.cross(a, -b)
        for f in FING:
            for k in (1, 2, 3): s.rot(f'{f}{k}{S}', ax, deg*(1 if k < 3 else .8))
        if thumb:
            fw_ = FW*m
            for k in (1, 2, 3): s.rot(f'thumb{k}{S}', np.cross(unit(a*.75+fw_*.62), unit(-fw_-b*.9)), thumb*(.6 if k == 1 else 1))
def pose(P, f, full=False):
    p = 2*pi*f/N; s = low(p); P.clear(); X, Y, Zz = (1, 0, 0), (0, 1, 0), (0, 0, 1); sw = math.sin(p)
    P.a.scale = (1+.030*s-.012, 1+.030*s-.012, 1-.050*s+.018)
    P.loc('hips', (.05-.13*s, -.02-.05*s, -.17*s))
    P.rot('hips', Y, -2+4*s); P.rot('spine', X, 3+7*s); P.rot('spine', Y, 2-5*s); P.rot('chest', Y, 3-6*s); P.rot('chest', X, 1+3*s)
    h = low(p, .35); P.rot('neck', X, -4-3*h); P.rot('neck', Y, -1+3*h); P.rot('head', X, -6+9*h); P.rot('head', Y, -4+9*h); P.rot('head', Zz, -5+3*h); P.pb['head'].scale = (1.12,)*3; P.pb['handR'].scale = P.pb['handL'].scale = (1.3,)*3
    # 캐릭터 오른팔(화면 왼쪽): 주먹을 얼굴 옆에서 바깥 아래로 흔든다
    a = low(p, .18); P.rot('clavR', Y, 7-9*a)
    P.ik('R', V(-.80-.36*a, -.44-.05*a, 4.52-.62*a), V(-.75, .25, -.8)); P.hand('R', V(.20-.55*a, -.12, 1), V(-.1, 1, .15)); P.curl('R', 78, 38)
    # 왼팔: 테이블을 짚고 버틴다
    P.ik('L', V(.74, -.48, 3.16 if not full else 3.42), V(.9, .5, .1)); P.hand('L', V(.35, -.9, -.25), V(.1, .2, 1)); P.curl('L', 12, 8)
    # 흔들리는 부분: 체인 아래로 갈수록 늦게 따라온다
    for S, m in (('L', 1), ('R', -1)):
        for k in range(4):
            q = low(p, .55+.38*k); P.rot(f'ear{k+1}{S}', Y, m*((16, 6, -2, -6)[k]-(46, 20, 16, 16)[k]*q)); P.rot(f'ear{k+1}{S}', X, 3*math.sin(p-.5*k))
        for k in range(2): P.rot(f'side{k+1}{S}', Y, m*(3-20*low(p, .5+.5*k)))
    P.rot('bang', X, 5-13*low(p, .6))
    for i, az in enumerate(BAZ):
        o = V(math.sin(rad(az)), -math.cos(rad(az)), 0); ax = np.cross(V(0, 0, -1), o)
        for k in range(4): P.rot(f'back{i}_{k+1}', ax, (-3, 1, 3, 4)[k]+(9, 9, 10, 13)[k]*low(p, .5+.45*k)); P.rot(f'back{i}_{k+1}', Y, 2.2*math.sin(p-.6*k))
    for i in range(8):
        t = 2*pi*i/8; P.rot(f'skirt{i}', np.cross(V(0, 0, -1), V(math.sin(t), -math.cos(t), 0)), -1+9*low(p, .5))
    P.rot('bow', X, -6*math.sin(p-.6)); P.rot('bell', X, -4-9*math.sin(p-.8)); P.rot('bell', Y, 12*math.sin(p-1.2))
    for k in range(2, 9): P.rot(f'tail{k+1}', Zz, 7*math.sin(p-.55*k)); P.rot(f'tail{k+1}', X, 2.5*math.cos(p-.55*k))
    if full:                                                           # 전신: 골반이 내려간 만큼 무릎을 굽힌다
        for S, m in (('L', 1), ('R', -1)):
            P.upd(); hd = np.array(P.pb['thigh'+S].head); an = V(m*.165, .06, .50); v = an-hd; L1 = np.linalg.norm(BONES['thighL'][1]-BONES['thighL'][0]); L2 = np.linalg.norm(BONES['shinL'][1]-BONES['shinL'][0])
            d = min(np.linalg.norm(v), (L1+L2)*.999); v = unit(v); c = (L1*L1+d*d-L2*L2)/(2*L1*d); q = unit(V(m*.25, -1, 0)); q = unit(q-v*np.dot(q, v)); e = hd+v*L1*c+q*L1*math.sqrt(max(0, 1-c*c))
            P.aim('thigh'+S, e-hd); P.aim('shin'+S, hd+v*d-e); P.setrot('foot'+S, Matrix.Identity(3))
        P.a.scale = (1, 1, 1)
    P.upd(); expr(Blink=1, Sing=1-.25*s, Blush=1)
def bake(P, full=False):                                               # .blend 안에서도 재생되도록 키프레임 저장
    sc = bpy.context.scene; sc.frame_start = 0; sc.frame_end = N-1; sc.render.fps = 33
    for f in range(N+1):
        pose(P, f, full); P.a.keyframe_insert('scale', frame=f)
        for b in P.pb:
            for c in ('location', 'rotation_quaternion', 'scale'): b.keyframe_insert(c, frame=f)
def look(drunk, tint, rim, key=None):
    g = bpy.data.node_groups['CelShade'].nodes; g['Drunk'].outputs[0].default_value = drunk; g['RimStrength'].outputs[0].default_value = rim; g['Tint'].outputs[0].default_value = (*tint, 1)
    if key:
        for i in range(3): g['KeyDir'].inputs[i].default_value = float(unit(V(*key))[i])
def clipcam(): cam((-.22, 0, 4.37), 0, 2.5, 14, lens=14*36/6.25)
if __name__ == '__main__':
    O, mode = sys.argv[1], sys.argv[2]; fr = [int(x) for x in sys.argv[3:]] or range(N if mode != 'turn' else 64); os.makedirs(O, exist_ok=True)
    arm = build(); P = Pose(arm)
    if mode == 'clip': sc = setup(1920, 1080, 28); sc.render.film_transparent = True; look(1, (.76, .62, .73), .85, (-.35, -.6, .72)); clipcam()
    else: sc = setup(720, 960, 24, (.93, .86, .89, 1)); look(0, (1, 1, 1), 0)
    for f in fr:
        pose(P, f, mode != 'clip')
        if mode != 'clip': cam((0, .15, 2.95), 0 if mode == 'full' else 360*f/64, 4, 16, lens=16*36/5.0*.75)
        shot(f'{O}/{f:03d}.png')
