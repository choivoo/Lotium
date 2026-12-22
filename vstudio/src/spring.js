// 흔들림 물리: 베를레 적분 스프링 본 (VRM 1.0 / 0.x 데이터 지원)
import * as THREE from 'three';
const V3 = THREE.Vector3, Q = THREE.Quaternion, a = new V3(), b = new V3(), c = new V3(), d = new V3(), q = new Q(), q2 = new Q(), sc = new V3();
class Joint {
  constructor(node, tail, s, cols) { Object.assign(this, { node, s, cols }); this.tail = tail.clone(); this.axis = tail.clone().normalize(); this.rest = node.quaternion.clone(); this.cur = new V3(); this.prev = new V3(); this.reset(); }
  reset() { this.node.quaternion.copy(this.rest); this.node.updateWorldMatrix(true, false); this.cur.copy(this.tail).applyMatrix4(this.node.matrixWorld); this.prev.copy(this.cur); }
  step(dt, gain) {
    const n = this.node, s = this.s; n.parent.matrixWorld.decompose(d, q, sc); const pos = a.copy(n.position).applyMatrix4(n.parent.matrixWorld), len = this.tail.length() * sc.y;
    const next = b.copy(this.cur).sub(this.prev).multiplyScalar(1 - s.drag).add(this.cur);
    next.addScaledVector(c.copy(this.axis).applyQuaternion(this.rest).applyQuaternion(q), s.stiff * dt * gain).addScaledVector(s.dir, s.grav * dt); next.sub(pos).setLength(len).add(pos);
    for (const k of this.cols) { k.near(next, c); const r = k.r * sc.y + s.r * sc.y, m = d.copy(next).sub(c), L = m.length(); if (L < r && L > 1e-6) { next.copy(c).addScaledVector(m, r / L); next.sub(pos).setLength(len).add(pos); } }
    this.prev.copy(this.cur); this.cur.copy(next); this.apply(q, pos);
  }
  apply(pq, pos) { const n = this.node; q2.copy(pq).multiply(this.rest).invert(); c.copy(this.cur).sub(pos).applyQuaternion(q2).normalize(); n.quaternion.copy(this.rest).multiply(q2.setFromUnitVectors(this.axis, c)); n.updateMatrix(); n.matrixWorld.multiplyMatrices(n.parent.matrixWorld, n.matrix); }
}
class Collider {
  constructor(node, o, r, t) { this.n = node; this.o = new V3(...o); this.r = r; this.t = t && new V3(...t); this.A = new V3(); this.B = new V3(); }
  sync() { this.A.copy(this.o).applyMatrix4(this.n.matrixWorld); if (this.t) this.B.copy(this.t).applyMatrix4(this.n.matrixWorld).sub(this.A); }
  near(p, out) { out.copy(this.A); if (this.t) { const k = Math.min(1, Math.max(0, d.copy(p).sub(this.A).dot(this.B) / Math.max(1e-9, this.B.lengthSq()))); out.addScaledVector(this.B, k); } return out; }
}
export class SpringSystem {
  constructor() { this.chains = []; this.cols = []; this.acc = 0; this.gain = 1; }
  fromVRM(v1, v0, nodes) {
    if (v1) {
      this.cols = (v1.colliders || []).map(k => { const s = k.shape.sphere || k.shape.capsule; return new Collider(nodes[k.node], s.offset || [0, 0, 0], s.radius || 0, k.shape.capsule?.tail); });
      for (const s of v1.springs || []) { const cs = (s.colliderGroups || []).flatMap(g => v1.colliderGroups[g].colliders.map(i => this.cols[i])), ch = [];
        for (let i = 0; i + 1 < s.joints.length; i++) { const j = s.joints[i], n = nodes[j.node], t = nodes[s.joints[i + 1].node]; if (t.position.lengthSq() < 1e-10) continue; ch.push(new Joint(n, t.position, { stiff: j.stiffness ?? 1, grav: j.gravityPower ?? 0, dir: new V3(...(j.gravityDir || [0, -1, 0])), drag: j.dragForce ?? .5, r: j.hitRadius ?? 0 }, cs)); } this.chains.push(ch); }
    } else if (v0) {
      const G = (v0.colliderGroups || []).map(g => g.colliders.map(k => { const o = new Collider(nodes[g.node], [k.offset?.x || 0, k.offset?.y || 0, -(k.offset?.z || 0)], k.radius); this.cols.push(o); return o; }));
      for (const g of v0.boneGroups || []) { const s = { stiff: g.stiffiness ?? 1, grav: g.gravityPower ?? 0, dir: new V3(g.gravityDir?.x || 0, g.gravityDir?.y ?? -1, g.gravityDir?.z || 0), drag: g.dragForce ?? .5, r: g.hitRadius ?? 0 }, cs = (g.colliderGroups || []).flatMap(i => G[i] || []);
        const walk = (n, ch) => { const k = n.children.filter(x => x.isBone || x.type === 'Object3D'), t = k[0] ? k[0].position : n.position.clone().setLength(.07); if (t.lengthSq() > 1e-10) ch.push(new Joint(n, t, s, cs)); k.forEach(x => walk(x, ch)); };
        for (const i of g.bones || []) if (nodes[i]) { const ch = []; walk(nodes[i], ch); this.chains.push(ch); } }
    }
  }
  reset() { for (const h of this.chains) for (const j of h) j.reset(); }
  update(dt) {
    if (!this.chains.length) return; this.acc = Math.min(this.acc + dt, .06); let did = false;
    while (this.acc >= 1 / 60) { this.acc -= 1 / 60; did = true; for (const k of this.cols) k.sync(); for (const h of this.chains) { if (h[0]) h[0].node.parent.updateWorldMatrix(true, false); for (const j of h) { j.node.parent.matrixWorldNeedsUpdate = false; j.step(1 / 60, this.gain); } } }
    if (!did) for (const h of this.chains) for (const j of h) { j.node.parent.matrixWorld.decompose(d, q, sc); const p = a.copy(j.node.position).applyMatrix4(j.node.parent.matrixWorld); j.apply(q, p); }
    for (const h of this.chains) h[0]?.node.updateMatrixWorld(true);
  }
}
