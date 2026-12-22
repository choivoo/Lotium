// VRM 해석기: VRM 1.0 / 0.x / 일반 GLB 를 하나의 아바타 인터페이스로 통일한다.
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { toonMaterial, outlineMaterial } from './toon.js';
import { SpringSystem } from './spring.js';
const Q = THREE.Quaternion, V3 = THREE.Vector3;
const cap = s => s[0].toUpperCase() + s.slice(1);

const V0EXPR = { a: 'aa', i: 'ih', u: 'ou', e: 'ee', o: 'oh', joy: 'happy', sorrow: 'sad', fun: 'relaxed', blink_l: 'blinkLeft', blink_r: 'blinkRight', lookup: 'lookUp', lookdown: 'lookDown', lookleft: 'lookLeft', lookright: 'lookRight' };
// 일반 GLB 의 뼈 이름 추정(Mixamo 등)
const GUESS = [[/hips|pelvis/i, 'hips'], [/spine$|spine_?0?1$/i, 'spine'], [/spine_?0?2$|chest/i, 'chest'], [/neck/i, 'neck'], [/^(?!.*(top|end|hair)).*head$/i, 'head']];
for (const [s, S] of [['left', '(left|_l$|\\.l$)'], ['right', '(right|_r$|\\.r$)']])
  for (const [r, n] of [['shoulder|clavicle', 'Shoulder'], ['forearm|lowerarm', 'LowerArm'], ['(?<!fore|lower)arm', 'UpperArm'], ['hand$|hand[_.][lr]$', 'Hand'], ['upleg|thigh', 'UpperLeg'], ['(left|right)leg|calf|shin', 'LowerLeg'], ['foot', 'Foot']])
    GUESS.push([new RegExp(`(?=.*${S})(?=.*(${r}))`, 'i'), s + n]);

export class Avatar {
  constructor() { this.root = new THREE.Group(); this.bones = {}; this.expr = {}; this.weights = {}; this.toons = []; this.morphs = []; this.meta = {}; this.kind = 'GLB'; }

  static async load(data) {
    const a = new Avatar();
    const gltf = await new GLTFLoader().parseAsync(data, '');
    const { parser } = gltf, J = parser.json, ext = J.extensions || {}; a.scene = gltf.scene; a.root.add(a.scene);
    const nodes = await Promise.all((J.nodes || []).map((_, i) => parser.getDependency('node', i))); a.nodes = nodes;
    const v1 = ext.VRMC_vrm, v0 = ext.VRM; let hb = {};
    if (v1) { a.kind = 'VRM 1.0'; a.meta = { name: v1.meta?.name, by: v1.meta?.authors?.join(', ') }; for (const k in v1.humanoid.humanBones) hb[k] = v1.humanoid.humanBones[k].node; }
    else if (v0) {
      a.kind = 'VRM 0.x'; a.meta = { name: v0.meta?.title, by: v0.meta?.author }; a.scene.rotation.y = Math.PI;
      const th = { Proximal: 'Metacarpal', Intermediate: 'Proximal', Distal: 'Distal' };
      for (const b of v0.humanoid.humanBones) hb[b.bone.replace(/Thumb(Proximal|Intermediate|Distal)/, (_, p) => 'Thumb' + th[p])] = b.node;
    } else nodes.forEach((n, i) => { if (!n.isBone) return; const nm = n.name.replace(/^mixamorig:?/i, ''); for (const [r, k] of GUESS) if (!(k in hb) && r.test(nm)) { hb[k] = i; break; } });
    a.root.updateMatrixWorld(true);
    for (const k in hb) { const n = nodes[hb[k]]; if (n) a.bones[k] = { node: n, W: n.getWorldQuaternion(new Q()), Pi: n.parent.getWorldQuaternion(new Q()).invert(), pos: n.position.clone(), rest: n.quaternion.clone() }; }
    await a._materials(parser, J, v0); a._expressions(J, v1, v0, nodes);
    a.lookType = v1?.lookAt?.type ?? (v0 ? (v0.firstPerson?.lookAtTypeName === 'BlendShape' ? 'expression' : 'bone') : 'bone');
    a.springs = new SpringSystem(); a.springs.fromVRM(ext.VRMC_springBone, v0?.secondaryAnimation, nodes);
    const box = new THREE.Box3().setFromObject(a.scene), h = a.bones.hips; a.height = Math.max(.01, box.max.y - box.min.y);
    if (!v1 && !v0) { const s = 1.6 / a.height; a.root.scale.setScalar(s); a.root.position.y = -box.min.y * s; a.height = 1.6; }
    a.root.updateMatrixWorld(true); a.hipH = h ? h.node.getWorldPosition(new V3()).y : 1;
    a.headY = a.bones.head ? a.bones.head.node.getWorldPosition(new V3()).y : a.height * .85; a.springs.reset();
    // 팔이 머리·몸을 뚫지 않게 할 때 쓰는 체형 치수
    const W = n => a.bones[n]?.node.getWorldPosition(new V3()), hd = W('head'); a.geo = null; if (hd) { const g = { hd, hc: hd.clone(), hr: Math.min(.2, Math.max(.09, (a.height - hd.y) * .42)) * 1 }; g.hc.y += g.hr * .8; let ok = true; for (const s of ['left', 'right']) { const u = W(s + 'UpperArm'), l = W(s + 'LowerArm'), h = W(s + 'Hand'); if (u && l && h) g[s] = { s: u, u: u.distanceTo(l), l: l.distanceTo(h) }; else ok = false; } if (ok) a.geo = g;
      let f = g.hr, w = g.hr; const p = new V3(); a.scene.traverse(m => { const P = m.isMesh && m.geometry.attributes.position; if (!P) return; for (let i = 0; i < P.count; i += 7) { m.getVertexPosition(i, p).applyMatrix4(m.matrixWorld); if (p.y < hd.y + g.hr * .2 || p.y > g.hc.y + g.hr) continue; if (Math.abs(p.x - hd.x) < g.hr * .8) f = Math.max(f, p.z - g.hc.z); if (Math.abs(p.z - hd.z) < g.hr * .5) w = Math.max(w, Math.abs(p.x - hd.x)); } });
      g.hf = Math.min(f, g.hr * 2.6); g.hw = Math.min(w, g.hr * 1.8); }
    return a;
  }

  async _materials(parser, J, v0) {
    const meshes = []; this.scene.traverse(o => { if (o.isMesh) meshes.push(o); }); const cache = new Map();
    const tex = async (i, srgb) => { if (i == null) return null; const t = (await parser.getDependency('texture', i)).clone(); t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; t.needsUpdate = true; return t; };
    for (const m of meshes) {
      const as = parser.associations.get(m), mi = as ? J.meshes[as.meshes]?.primitives[as.primitives ?? 0]?.material : undefined; m.frustumCulled = false;
      if (!cache.has(mi)) {
        const d = J.materials?.[mi] || {}, pb = d.pbrMetallicRoughness || {}, mt = d.extensions?.VRMC_materials_mtoon, p0 = v0?.materialProperties?.[mi];
        const o = { color: new THREE.Color(1, 1, 1).fromArray(pb.baseColorFactor || [1, 1, 1]), opacity: pb.baseColorFactor?.[3] ?? 1, map: await tex(pb.baseColorTexture?.index, true), alphaMode: d.alphaMode || 'OPAQUE', cutoff: d.alphaCutoff ?? .5, side: d.doubleSided ? THREE.DoubleSide : THREE.FrontSide,
          shade: null, shadeMap: null, shift: -.05, toony: .85, olWidth: 0, olColor: new THREE.Color(0, 0, 0), olMap: null, vcol: false };
        if (mt) { o.shade = new THREE.Color().fromArray(mt.shadeColorFactor || [0, 0, 0]); o.shadeMap = await tex(mt.shadeMultiplyTexture?.index, true); o.shift = mt.shadingShiftFactor ?? 0; o.toony = mt.shadingToonyFactor ?? .9;
          if (mt.outlineWidthMode && mt.outlineWidthMode !== 'none') { o.olWidth = mt.outlineWidthFactor || 0; o.olColor.fromArray(mt.outlineColorFactor || [0, 0, 0]); o.olMap = await tex(mt.outlineWidthMultiplyTexture?.index, false); } }
        else if (p0 && /MToon/i.test(p0.shader)) { const c = (k, d) => new THREE.Color().setRGB(...(p0.vectorProperties?.[k] || d).slice(0, 3), THREE.SRGBColorSpace), f = p0.floatProperties || {};
          o.color = c('_Color', [1, 1, 1]); o.shade = c('_ShadeColor', [.97, .81, .86]); o.shadeMap = await tex(p0.textureProperties?._ShadeTexture ?? p0.textureProperties?._MainTex, true); o.map ??= await tex(p0.textureProperties?._MainTex, true); o.toony = f._ShadeToony ?? .9; o.shift = f._ShadeShift ?? 0;
          if (f._OutlineWidthMode === 1) { o.olWidth = (f._OutlineWidth || 0) * .01; o.olColor = c('_OutlineColor', [0, 0, 0]); o.olMap = await tex(p0.textureProperties?._OutlineWidthTexture, false); } }
        else { o.shade = o.color.clone().multiplyScalar(.72); o.shadeMap = o.map; }
        cache.set(mi, { toon: toonMaterial(o), line: o.olWidth > 0 ? outlineMaterial(o) : null, o }); this.toons.push(cache.get(mi));
      }
      const c = cache.get(mi); if (!m.geometry.attributes.normal) m.geometry.computeVertexNormals(); m.material = c.toon; if (c.toon.transparent) m.renderOrder = 10;
      if (c.line) {                                                           // 외곽선: 같은 지오메트리/스켈레톤을 공유하는 뒤집힌 껍질
        const l = m.isSkinnedMesh ? new THREE.SkinnedMesh(m.geometry, c.line) : new THREE.Mesh(m.geometry, c.line);
        if (m.isSkinnedMesh) l.bind(m.skeleton, m.bindMatrix); if (m.morphTargetInfluences) { l.morphTargetInfluences = m.morphTargetInfluences; l.morphTargetDictionary = m.morphTargetDictionary; }
        l.frustumCulled = false; l.position.copy(m.position); l.quaternion.copy(m.quaternion); l.scale.copy(m.scale); m.parent.add(l);
      }
      if (m.morphTargetInfluences) this.morphs.push(m);
    }
  }

  _expressions(J, v1, v0, nodes) {
    const infl = (n, i, w) => { const r = []; n?.traverse(o => { if (o.morphTargetInfluences && i < o.morphTargetInfluences.length && !o.material.isOutline) r.push({ a: o.morphTargetInfluences, i, w }); }); return r; };
    const add = (k, binds, x = {}) => { this.expr[k] = { binds, ...x }; };
    if (v1) for (const g of ['preset', 'custom']) for (const k in v1.expressions?.[g] || {}) { const e = v1.expressions[g][k]; add(k, (e.morphTargetBinds || []).flatMap(b => infl(nodes[b.node], b.index, b.weight)), { ob: e.overrideBlink, om: e.overrideMouth, ol: e.overrideLookAt, bin: e.isBinary }); }
    else if (v0) for (const g of v0.blendShapeMaster?.blendShapeGroups || []) { const p = (g.presetName || 'unknown').toLowerCase(), k = p === 'unknown' ? g.name : (V0EXPR[p] || p);
      add(k, (g.binds || []).flatMap(b => nodes.flatMap((n, i) => J.nodes[i].mesh === b.mesh ? infl(n, b.index, b.weight / 100) : []))); }
    for (const m of this.morphs) for (const k in m.morphTargetDictionary || {}) if (!this.expr[k]) add(k, [{ a: m.morphTargetInfluences, i: m.morphTargetDictionary[k], w: 1 }], { raw: true });
    const al = (k, ...n) => { if (!this.expr[k]) for (const x of n) if (this.expr[x]) { this.expr[k] = this.expr[x]; break; } };
    al('blinkLeft', 'eyeBlinkLeft', 'eyeBlink_L'); al('blinkRight', 'eyeBlinkRight', 'eyeBlink_R'); al('aa', 'jawOpen', 'viseme_aa');
    this.arkit = !!(this.expr.jawOpen && this.expr.eyeBlinkLeft && this.expr.mouthPucker);   // 퍼펙트싱크 지원 모델
  }
  has(k) { return !!this.expr[k]?.binds.length; }
  set(k, w) { if (this.expr[k]) this.weights[k] = Math.min(1, Math.max(0, w || 0)); }

  /** 정규화 회전 적용: 모든 뼈의 기준 자세를 '정면을 보는 T포즈 축'으로 통일 */
  pose(name, q) { const b = this.bones[name]; if (b) b.node.quaternion.copy(b.Pi).multiply(q).multiply(b.W); }
  hips(v) { const b = this.bones.hips; if (b) b.node.position.copy(v).multiplyScalar(this.hipH / this.root.scale.y).applyQuaternion(b.Pi).add(b.pos); }
  look(x, y) {                                                                // x>0: 캐릭터의 왼쪽, y>0: 위
    if (this.lookType === 'expression' || !(this.bones.leftEye || this.bones.rightEye)) { this.set('lookLeft', x); this.set('lookRight', -x); this.set('lookUp', y); this.set('lookDown', -y); }
    else { const q = new Q().setFromEuler(new THREE.Euler(-y * .16, x * .2, 0, 'YXZ')); this.pose('leftEye', q); this.pose('rightEye', q); }
  }
  update(dt) {
    let nb = 1, nm = 1, nl = 1; const w = this.weights;
    for (const k in w) { const e = this.expr[k]; if (!w[k]) continue; const f = o => o === 'block' ? 0 : o === 'blend' ? 1 - w[k] : 1; nb *= f(e.ob); nm *= f(e.om); nl *= f(e.ol); }
    for (const k in this.expr) for (const b of this.expr[k].binds) b.a[b.i] = 0;
    for (const k in w) { const e = this.expr[k]; let v = w[k]; if (!v) continue; if (/^blink/.test(k)) v *= nb; else if (/^(aa|ih|ou|ee|oh)$/.test(k)) v *= nm; else if (/^look/.test(k)) v *= nl; if (e.bin) v = v > .5 ? 1 : 0; for (const b of e.binds) b.a[b.i] = Math.min(1, b.a[b.i] + v * b.w); }
    this.root.updateMatrixWorld(true); this.springs.update(dt);
  }
  dispose() { this.root.removeFromParent(); this.scene.traverse(o => { o.geometry?.dispose(); o.skeleton?.dispose?.(); }); for (const t of this.toons) { for (const m of [t.toon, t.line]) if (m) { for (const u of Object.values(m.uniforms)) u.value?.isTexture && u.value.dispose(); m.dispose(); } } }
}
