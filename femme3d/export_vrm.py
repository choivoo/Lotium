"""VRM 1.0 내보내기: T포즈 고정 → 팔레트 텍스처 1장으로 재질 통합 → GLB → VRM 확장 기록. + 춤을 휴머노이드 모션 JSON 으로 저장
사용: export_vrm.py 출력폴더"""
import sys, json, struct
from dance import *
from PIL import Image
O = sys.argv[1]; os.makedirs(O, exist_ok=True); K = 1.6/5.55
HUM = {'hips': 'hips', 'spine': 'spine', 'chest': 'chest', 'neck': 'neck', 'head': 'head'}
for S, n in (('L', 'left'), ('R', 'right')):
    HUM |= {n+a: b+S for a, b in (('Shoulder', 'clav'), ('UpperArm', 'uparm'), ('LowerArm', 'forearm'), ('Hand', 'hand'), ('UpperLeg', 'thigh'), ('LowerLeg', 'shin'), ('Foot', 'foot'))}
    for f, g in (('Index', 'index'), ('Middle', 'mid'), ('Ring', 'ring'), ('Little', 'pinky')): HUM |= {f'{n}{f}{p}': f'{g}{k}{S}' for k, p in ((1, 'Proximal'), (2, 'Intermediate'), (3, 'Distal'))}
    HUM |= {f'{n}Thumb{p}': f'thumb{k}{S}' for k, p in ((1, 'Metacarpal'), (2, 'Proximal'), (3, 'Distal'))}
arm = build(200, 56); P = Pose(arm)
# ---------- T포즈 ----------
def tpose():
    P.clear(); P.a.scale = (1, 1, 1); P.upd()
    for S, m in (('L', 1), ('R', -1)):
        P.aim('uparm'+S, V(m, 0, 0)); P.aim('forearm'+S, V(m, 0, 0)); P.hand(S, V(m, 0, 0), V(0, 0, 1))
tpose(); C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))                         # 블렌더(Z위,-Y정면) → glTF(Y위,+Z정면)
rot = lambda n: arm.pose.bones[n].matrix.to_3x3().normalized()
T = {h: rot(b) for h, b in HUM.items()}; hip0 = arm.pose.bones['hips'].head.copy()
PAR = {}
for h, b in HUM.items():
    q = BONES[b][2]; inv = {v: k for k, v in HUM.items()}
    while q and q not in inv: q = BONES[q][2]
    PAR[h] = inv.get(q)
def record(n, f0):                                                             # 부모 기준 정규화 회전 → 어떤 VRM에도 적용 가능
    fr = []
    for f in range(n):
        f0(f); D = {h: rot(b) @ T[h].inverted() for h, b in HUM.items()}; d = {}
        for h in HUM:
            q = C @ ((D[PAR[h]].inverted() @ D[h]) if PAR[h] else D[h]) @ C.transposed(); q = q.to_quaternion(); d[h] = [round(v, 4) for v in (q.x, q.y, q.z, q.w)]
        v = C @ (arm.pose.bones['hips'].head-hip0); fr.append({'r': d, 'p': [round(x/3.55, 4) for x in v]})
    return fr
json.dump({'name': 'dance', 'fps': 33, 'frames': record(N, lambda f: pose(P, f, True))}, open(f'{O}/dance.json', 'w'), separators=(',', ':')); tpose()
# ---------- T포즈를 기본 자세로 굳히기 ----------
me = [o for o in bpy.data.objects if o.type == 'MESH']; VL = bpy.context.view_layer
def act(o): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); VL.objects.active = o
for o in me:
    for m in [m for m in o.modifiers if m.type == 'SOLIDIFY']: o.modifiers.remove(m)
    if not o.data.shape_keys: act(o); bpy.ops.object.modifier_apply(modifier='Armature')
act(arm); bpy.ops.object.mode_set(mode='POSE'); bpy.ops.pose.armature_apply(selected=False); bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones; LEAF = ['ear4L', 'ear4R', 'side2L', 'side2R', 'bang', 'bow', 'bell', 'tail9']+[f'back{i}_4' for i in range(6)]+[f'skirt{i}' for i in range(8)]
for n in LEAF: e = eb.new(n+'_end'); e.head = eb[n].tail; e.tail = e.head+(eb[n].tail-eb[n].head)*.3; e.parent = eb[n]
bpy.ops.object.mode_set(mode='OBJECT')
# ---------- 팔레트: 가로=색x명암변형, 세로=외곽선 굵기 ----------
names = list(PAL); CW = 4; TW = 512; cell = {}
def pal(k):
    b = np.zeros((16, TW, 3), np.uint8); s = b.copy()
    for i, n in enumerate(names):
        c, d = (np.array([int(PAL[n][k+j][q:q+2], 16) for q in (0, 2, 4)]) for j in (0, 1))
        for v, (x, y) in enumerate(((c, d), (c, c), (d, d))): u = (i*3+v)*CW; b[:, u:u+CW] = x; s[:, u:u+CW] = y; cell[n, v] = (u+CW/2)/TW
    return Image.fromarray(b), Image.fromarray(s)
import io
png = lambda im: (lambda b: (im.save(b, 'PNG'), b.getvalue())[1])(io.BytesIO())
A0, A1 = pal(0); B0, B1 = pal(2); A0.save(f'{O}/pal_a0.png'); B0.save(f'{O}/femme_drunk_base.png'); B1.save(f'{O}/femme_drunk_shade.png')
w = np.zeros((16, 4, 3), np.uint8); w[:, :, 1] = np.linspace(255, 0, 16).astype(np.uint8)[:, None]; OW = Image.fromarray(w)
mt = bpy.data.materials.new('FemmeSoule'); mt.use_nodes = True; t = mt.node_tree; bs = t.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = 1; bs.inputs['Metallic'].default_value = 0
tx = t.nodes.new('ShaderNodeTexImage'); tx.image = bpy.data.images.load(os.path.abspath(f'{O}/pal_a0.png')); tx.interpolation = 'Closest'; t.links.new(tx.outputs[0], bs.inputs['Base Color'])
for o in me:
    d = o.data; nm = [m.name[3:] if m else '' for m in d.materials]; vi = np.zeros(len(d.loops), int); d.loops.foreach_get('vertex_index', vi); sh = np.zeros(len(d.vertices)); d.attributes['sh'].data.foreach_get('value', sh)
    g = o.vertex_groups.get('_outline'); th = np.zeros(len(d.vertices))
    if g:
        for v in d.vertices:
            for q in v.groups:
                if q.group == g.index: th[v.index] = q.weight
        o.vertex_groups.remove(g)
    uv = np.zeros((len(d.loops), 2))
    for p in d.polygons:
        L = slice(p.loop_start, p.loop_start+p.loop_total); m = sh[vi[L]].mean(); uv[L, 0] = cell[nm[p.material_index], 1 if m > .9 else (2 if m < -.7 else 0)]
    uv[:, 1] = .03+.94*th[vi]; l = d.uv_layers.new(name='UVMap'); l.data.foreach_set('uv', uv.ravel()); d.materials.clear(); d.materials.append(mt); d.polygons.foreach_set('material_index', [0]*len(d.polygons)); d.attributes.remove(d.attributes['sh'])
face_ = bpy.data.objects['FS_Face']; ks = face_.data.shape_keys.key_blocks                     # 좌우 깜빡임 분리
for S, m in (('L', 1), ('R', -1)):
    k = face_.shape_key_add(name='Blink'+S, from_mix=False); k.value = 0
    for i, b in enumerate(ks['Basis'].data): k.data[i].co = ks['Blink'].data[i].co if b.co.x*m > 0 else b.co
for k in ks: k.value = 0
body_ = [o for o in me if o is not face_]; act(body_[0]); [o.select_set(True) for o in body_]; bpy.ops.object.join(); body_ = VL.objects.active; body_.name = 'Body'; face_.name = 'Face'; body_.data.name = 'Body'; face_.data.name = 'Face'
if not any(m.type == 'ARMATURE' for m in body_.modifiers): body_.modifiers.new('Armature', 'ARMATURE').object = arm
for o in (body_, face_): act(o); bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
for o in (body_, face_): o.parent = None                                       # 1.6m 크기로 데이터 자체를 축소
S_ = Matrix.Scale(K, 4); arm.data.transform(S_); body_.data.transform(S_); face_.data.transform(S_, shape_keys=True)
for o in (body_, face_): o.parent = arm
arm.name = 'Root'; tmp = f'{O}/tmp.glb'; print('verts', len(body_.data.vertices), len(face_.data.vertices))
bpy.ops.export_scene.gltf(filepath=os.path.abspath(tmp), export_format='GLB', export_animations=False, export_morph_normal=False, export_yup=True, export_def_bones=False, export_rest_position_armature=True)
# ---------- VRM 확장 ----------
raw = open(tmp, 'rb').read(); jl = struct.unpack('<I', raw[12:16])[0]; J = json.loads(raw[20:20+jl]); B = bytearray(raw[20+jl+8:]); os.remove(tmp); os.remove(f'{O}/pal_a0.png')
nid = {n['name']: i for i, n in enumerate(J['nodes'])}
def tex(im):
    while len(B) % 4: B.append(0)
    b = png(im); J['bufferViews'].append({'buffer': 0, 'byteOffset': len(B), 'byteLength': len(b)}); B.extend(b); J['images'].append({'bufferView': len(J['bufferViews'])-1, 'mimeType': 'image/png'})
    J['samplers'].append({'magFilter': 9728, 'minFilter': 9728}); J['textures'].append({'source': len(J['images'])-1, 'sampler': len(J['samplers'])-1}); return len(J['textures'])-1
J.setdefault('samplers', []); t1 = tex(A1); t2 = tex(OW)
M = J['materials'][0]; base = M['pbrMetallicRoughness']['baseColorTexture']['index']; J['samplers'].append({'magFilter': 9728, 'minFilter': 9728}); J['textures'][base]['sampler'] = len(J['samplers'])-1; M['doubleSided'] = False
M['extensions'] = {'VRMC_materials_mtoon': {'specVersion': '1.0', 'shadeColorFactor': [1, 1, 1], 'shadeMultiplyTexture': {'index': t1}, 'shadingShiftFactor': -.12, 'shadingToonyFactor': .96, 'giEqualizationFactor': 1, 'outlineWidthMode': 'worldCoordinates', 'outlineWidthFactor': .0031, 'outlineWidthMultiplyTexture': {'index': t2}, 'outlineColorFactor': [.011, .006, .009], 'outlineLightingMixFactor': 0}, 'KHR_materials_unlit': {}}
fm = next(i for i, m in enumerate(J['meshes']) if m['name'] == 'Face'); tn = J['meshes'][fm]['extras']['targetNames']; fn = next(i for i, n in enumerate(J['nodes']) if n.get('mesh') == fm)
def ex(d, **k): return {'morphTargetBinds': [{'node': fn, 'index': tn.index(a), 'weight': w} for a, w in d.items()], 'isBinary': False, 'overrideBlink': 'none', 'overrideLookAt': 'none', 'overrideMouth': 'none', **k}
pre = {'blink': {'Blink': 1}, 'blinkLeft': {'BlinkL': 1}, 'blinkRight': {'BlinkR': 1}, 'aa': {'Sing': 1}, 'ih': {'Ih': 1}, 'ou': {'Ou': 1}, 'ee': {'Ee': 1}, 'oh': {'Oh': 1}, 'lookLeft': {'LookL': 1}, 'lookRight': {'LookR': 1}, 'lookUp': {'LookU': 1}, 'lookDown': {'LookD': 1}, 'sad': {'Frown': 1, 'Blink': .45}, 'relaxed': {'Blink': .55, 'Smile': .5}, 'surprised': {'Wide': 1, 'Oh': .45}}
pr = {k: ex(v) for k, v in pre.items()}; pr['happy'] = ex({'Joy': 1, 'Smile': 1}, overrideBlink='block', overrideLookAt='block'); pr['neutral'] = ex({})
cu = {k: ex({v: 1}) for k, v in (('smile', 'Smile'), ('frown', 'Frown'), ('wide', 'Wide'), ('joy', 'Joy'), ('blush', 'Blush'))}; cu['drunk'] = ex({'Blink': 1, 'Blush': 1}, overrideBlink='block')
rm = lambda y0, y1: {'inputMaxValue': y0, 'outputScale': y1}
J['extensions'] = {'VRMC_vrm': {'specVersion': '1.0', 'meta': {'name': 'Femme Soule (fan model)', 'version': '1.0', 'authors': ['fan-made 3D (Blender Python)'], 'copyrightInformation': 'Character (c) Alliance Arts Inc. / Design: odyk', 'licenseUrl': 'https://vrm.dev/licenses/1.0/', 'avatarPermission': 'onlyAuthor', 'commercialUsage': 'personalNonProfit', 'creditNotation': 'required', 'allowRedistribution': False, 'modification': 'prohibited'},
  'humanoid': {'humanBones': {h: {'node': nid[b]} for h, b in HUM.items()}}, 'expressions': {'preset': pr, 'custom': cu},
  'lookAt': {'type': 'expression', 'offsetFromHeadBone': [0, .07, .09], 'rangeMapHorizontalInner': rm(30, 1), 'rangeMapHorizontalOuter': rm(30, 1), 'rangeMapVerticalDown': rm(25, 1), 'rangeMapVerticalUp': rm(25, 1)}}}
cg = lambda p: V(p[0], p[2], -p[1])*K; col = []
def sph(b, p, r, p2=None):
    f = bpy.data.objects['Root'].data.bones[b].matrix_local.inverted(); q = lambda x: [round(float(v), 4) for v in f @ Vector(V(*x)*K)]
    col.append({'node': nid[b], 'shape': {'sphere': {'offset': q(p), 'radius': r*K}} if p2 is None else {'capsule': {'offset': q(p), 'radius': r*K, 'tail': q(p2)}}}); return len(col)-1
g = [{'name': 'head', 'colliders': [sph('head', (0, .03, 5.08), .34)]}, {'name': 'torso', 'colliders': [sph('chest', (0, .05, 4.40), .20, (0, .04, 4.05)), sph('hips', (0, .05, 3.7), .24)]}, {'name': 'legs', 'colliders': [sph('thigh'+S, (m*.15, .02, 3.4), .17, (m*.16, 0, 2.2)) for S, m in (('L', 1), ('R', -1))]}]
sp = []
def spring(nm, bs, stiff, grav, drag, r, cg_, center=None):
    f = lambda v, i: v[min(i, len(v)-1)] if isinstance(v, (list, tuple)) else v
    sp.append({'name': nm, 'joints': [{'node': nid[b], 'hitRadius': r*K, 'stiffness': f(stiff, i), 'gravityPower': grav, 'gravityDir': [0, -1, 0], 'dragForce': drag} for i, b in enumerate(bs)], 'colliderGroups': cg_, **({'center': nid[center]} if center else {})})
for S in 'LR': spring('ear'+S, [f'ear{k}{S}' for k in (1, 2, 3, 4)]+[f'ear4{S}_end'], [1.5, 1.1, .8, .7], .10, .32, .08, [0]); spring('side'+S, [f'side1{S}', f'side2{S}', f'side2{S}_end'], 1.8, .05, .4, .03, [])
spring('bang', ['bang', 'bang_end'], 3., 0, .5, .02, [])
for i in range(6): spring(f'back{i}', [f'back{i}_{k}' for k in (1, 2, 3, 4)]+[f'back{i}_4_end'], [1.4, 1.0, .8, .7], .12, .38, .06, [1])
spring('tail', [f'tail{k}' for k in range(1, 10)]+['tail9_end'], 2.2, 0, .4, .08, [])
for i in range(8): spring(f'skirt{i}', [f'skirt{i}', f'skirt{i}_end'], 2.0, .1, .45, .06, [2])
spring('bow', ['bow', 'bow_end'], 2.5, .05, .4, .02, []); spring('bell', ['bell', 'bell_end'], .7, .3, .22, .02, [])
J['extensions']['VRMC_springBone'] = {'specVersion': '1.0', 'colliders': col, 'colliderGroups': g, 'springs': sp}
J['extensionsUsed'] = sorted(set(J.get('extensionsUsed', []))|{'VRMC_vrm', 'VRMC_materials_mtoon', 'VRMC_springBone', 'KHR_materials_unlit'})
while len(B) % 4: B.append(0)
J['buffers'][0]['byteLength'] = len(B); j = json.dumps(J, ensure_ascii=False, separators=(',', ':')).encode(); j += b' '*(-len(j) % 4)
open(f'{O}/femme_soule.vrm', 'wb').write(struct.pack('<4sII', b'glTF', 2, 12+8+len(j)+8+len(B))+struct.pack('<I4s', len(j), b'JSON')+j+struct.pack('<I4s', len(B), b'BIN\0')+B)
print('VRM ok', len(B)+len(j), 'targets', tn, 'missing', [h for h, b in HUM.items() if b not in nid])
