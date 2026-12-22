// 추적 결과 → 아바타 자세. 모든 회전은 '정면(+Z)을 보는 T포즈' 정규화 공간에서 계산한다.
import * as THREE from 'three';
const V3 = THREE.Vector3, Q = THREE.Quaternion, E = THREE.Euler, ID = new Q(), rm = (v, a, b) => Math.min(1, Math.max(0, (v - a) / (b - a))), clamp = (v, m) => Math.min(m, Math.max(-m, v));
const eu = (x, y, z) => new Q().setFromEuler(new E(x, y, z, 'YXZ')), SIDES = ['left', 'right'], FN = ['Index', 'Middle', 'Ring', 'Little'], FP = ['Proximal', 'Intermediate', 'Distal'];
const mirQ = q => q.set(q.x, -q.y, -q.z, q.w);
export class Solver {
  constructor() {
    this.opt = { mirror: true, head: 1, blink: 1, mouth: 1, smooth: .5, body: 1 }; this.cal = null; this.head = new Q(); this.tHead = new Q(); this.pos = new V3(); this.tPos = new V3(); this.f = {}; this.t = {}; this.cur = {}; this.seen = 0; this.arm = { left: { on: 0 }, right: { on: 0 } }; this.time = 0; this.nextBlink = 2; this.blinkT = -1; this.dance = null; this.danceT = 0; this.emo = null; this.emoW = {};
  }
  calibrate() { this.wantCal = true; }
  /** 카메라 프레임이 들어올 때마다 목표값 갱신 */
  feed(res) {
    const F = res.face, M = this.opt.mirror; this.hasFace = !!F; if (F) {
      if (F.m) {
        const m = new THREE.Matrix4().fromArray(F.m), p = new V3(), q = new Q(), s = new V3(); m.decompose(p, q, s);
        if (this.wantCal) { this.cal = { q: q.clone().invert(), p: p.clone() }; this.wantCal = false; } else this.cal ??= { q: new Q(), p: p.clone() };   // 버튼을 누르기 전에는 카메라 정면이 기준
        q.multiply(this.cal.q); p.sub(this.cal.p); if (M) { mirQ(q); p.x *= -1; } this.tHead.copy(q); this.tPos.set(clamp(p.x, 20), clamp(p.y, 14), clamp(p.z, 25));
      }
      const b = F.bs, g = k => b[k] || 0, o = this.opt, t = this.t, L = M ? 'Right' : 'Left', R = M ? 'Left' : 'Right';
      const bl = s => rm(g('eyeBlink' + s) * (.6 + .4 * o.blink), .18, .52); let l = bl(L), r = bl(R); if (Math.abs(l - r) < .45) l = r = (l + r) / 2; t.blinkLeft = l; t.blinkRight = r;
      const jaw = rm(g('jawOpen') * o.mouth, .04, .5), puck = rm(g('mouthPucker') * o.mouth, .45, .95), fun = rm(g('mouthFunnel') * o.mouth, .12, .5), str = rm((g('mouthStretchLeft') + g('mouthStretchRight')) / 2, .15, .6), sm = rm((g('mouthSmileLeft') + g('mouthSmileRight')) / 2, .22, .75), fr = rm((g('mouthFrownLeft') + g('mouthFrownRight')) / 2, .2, .6), low = rm((g('mouthLowerDownLeft') + g('mouthLowerDownRight') + g('mouthUpperUpLeft') + g('mouthUpperUpRight')) / 4 * o.mouth, .1, .5);
      t.ou = puck * (1 - jaw * .8); t.oh = Math.min(jaw, fun) * (1 - t.ou); t.aa = Math.max(0, jaw - t.oh) * (1 - t.ou); t.ee = Math.max(str * jaw, low * .8) * (1 - t.aa) * (1 - t.ou) * (1 - t.oh); t.ih = 0;
      const open = Math.min(1, t.aa + t.oh + t.ee + t.ou); t.smile = sm * (1 - open); t.frown = fr * (1 - open) * (1 - sm); t.wide = rm(Math.max((g('eyeWideLeft') + g('eyeWideRight')) / 2, g('browInnerUp') * .8), .35, .8) * (1 - Math.max(l, r)); t.joy = rm(sm, .5, .9) * rm(Math.min(l, r), .55, .9);
      let lx = (g('eyeLookOutLeft') + g('eyeLookInRight') - g('eyeLookInLeft') - g('eyeLookOutRight')) / 2, ly = (g('eyeLookUpLeft') + g('eyeLookUpRight') - g('eyeLookDownLeft') - g('eyeLookDownRight')) / 2; if (M) lx *= -1; t.lx = clamp(lx * 1.7, 1); t.ly = clamp(ly * 1.5, 1); this.raw = b;
    }
    this._arms(res);
  }
  _arms(res) {
    const M = this.opt.mirror, P = res.pose, v = p => new V3(M ? -p.x : p.x, -p.y, -p.z);
    for (const s of SIDES) {
      const a = this.arm[s], u = (s === 'left') !== M, i = u ? 11 : 12; a.vis = false; if (!P) continue;                // MediaPipe 11/13/15 = 사용자의 왼팔
      const sh = P.w[i], el = P.w[i + 2], wr = P.w[i + 4], S = P.s; if ((S[i + 2].visibility ?? 1) < .5 || (S[i + 4].visibility ?? 1) < .45 || S[i + 4].y > 1.03) continue;
      const ls = v(P.w[11]), rs = v(P.w[12]), ax = (M ? rs.clone().sub(ls) : ls.clone().sub(rs)).setY(0).normalize(); a.vis = true;   // 어깨선 기준으로 몸통 회전 제거
      const un = new Q().setFromUnitVectors(ax, new V3(1, 0, 0)); const U = v(el).sub(v(sh)).applyQuaternion(un).normalize(), W = v(wr).sub(v(el)).applyQuaternion(un).normalize(), T = new V3(s === 'left' ? 1 : -1, 0, 0); this._clear(s, U, W);
      const qu = new Q().setFromUnitVectors(T, U), Dl = new Q().setFromUnitVectors(U, W).multiply(qu); a.tu = qu; a.tl = qu.clone().invert().multiply(Dl); a.th = ID.clone(); a.curl = null;
      let best = null, bd = .16; for (const h of res.hands || []) { const d = Math.hypot(h.s[0].x - S[i + 4].x, h.s[0].y - S[i + 4].y); if (d < bd) { bd = d; best = h; } }
      if (best) {
        const w = best.w.map(p => v(p).applyQuaternion(un)), m = s === 'left' ? 1 : -1, X = w[9].clone().sub(w[0]).normalize().multiplyScalar(m), Z = w[5].clone().sub(w[17]).normalize(); const Y = Z.clone().cross(X).normalize(); Z.crossVectors(X, Y).normalize();
        const Dh = new Q().setFromRotationMatrix(new THREE.Matrix4().makeBasis(X, Y, Z)); let q = Dl.clone().invert().multiply(Dh);
        const tw = new Q(q.x, 0, 0, q.w).normalize(), half = ID.clone().slerp(tw, .5); a.tl.multiply(half); a.th = half.clone().invert().multiply(q);    // 손목 비틀림의 절반은 아래팔이 나눠 가짐
        const ang = (i, j, k) => w[j].clone().sub(w[i]).angleTo(w[k].clone().sub(w[j])); a.curl = FN.map((_, f) => { const b = 5 + f * 4; return [ang(0, b, b + 1), ang(b, b + 1, b + 2), ang(b + 1, b + 2, b + 3)].map(x => Math.min(1.6, x)); }); a.curl.push([ang(1, 2, 3), ang(2, 3, 4)].map(x => Math.min(1.2, x)));
      }
    }
  }
  /** 카메라는 깊이를 잘 모른다: 팔이 머리나 몸통 속·뒤로 들어가면 앞으로 밀어낸다 */
  _clear(s, U, W) {
    const g = this.geo, a = g?.[s]; if (!a) return; const { hc, hr, hf, hw } = g, sw = Math.abs(a.s.x), p = new V3();
    const inv = this.tHead.clone().invert(), h = new V3(), piv = g.hd;   // 기울인 머리 기준으로 판정
    const need = p => { let z = -9; h.copy(p).sub(piv).applyQuaternion(inv).add(piv); const hx = (h.x - hc.x) / (hw * 1.1), hy = (h.y - hc.y) / (hr * 1.6), r = hx * hx + hy * hy; if (r < 1) z = p.z + (hc.z + hf * Math.pow(1 - r, .3) + .055 - h.z); const bx = (p.x - hc.x) / (sw * 1.25); if (p.y < a.s.y && bx * bx < 1) z = Math.max(z, a.s.z + hr * .85 * Math.sqrt(1 - bx * bx) + .03); return z; };
    for (let n = 0; n < 14; n++) {
      let v = 0, at = 1; for (const t of [.35, .7, 1, 1.3]) { p.copy(a.s).addScaledVector(U, a.u).addScaledVector(W, a.l * t); const d = need(p) - p.z; if (d > v) { v = d; at = t; } }
      if (v < .004) break; W.z += v / (a.l * at) * .8; U.z += v / a.u * .5; W.normalize(); U.normalize();
    }
  }
  setDance(d) { this.dance = d; this.danceT = 0; }
  apply(A, dt, live) {
    this.time += dt; const T = this.time, o = this.opt, k = 1 - Math.exp(-dt * (34 - 26 * o.smooth)), kf = 1 - Math.exp(-dt * (52 - 26 * o.smooth)), on = live && this.hasFace; this.seen += ((on ? 1 : 0) - this.seen) * (1 - Math.exp(-dt * 5)); const s = this.seen;
    this.head.slerp(on ? this.tHead : ID, on ? k : k * .3); this.pos.lerp(on ? this.tPos : new V3(), on ? k * .7 : k * .2);
    if (T > this.nextBlink) { this.blinkT = T; this.nextBlink = T + 2 + Math.random() * 4; } const ab = Math.max(0, 1 - Math.abs((T - this.blinkT) / .09 - 1)), c = this.cur;
    for (const n of ['blinkLeft', 'blinkRight', 'aa', 'ih', 'ou', 'ee', 'oh', 'smile', 'frown', 'wide', 'joy', 'lx', 'ly']) { const tg = on ? (this.t[n] || 0) : /^blink/.test(n) ? ab : 0; c[n] = (c[n] || 0) + (tg - (c[n] || 0)) * (/^l[xy]/.test(n) ? k : on ? kf : /^blink/.test(n) ? 1 : k); }
    // ---- 표정 ----
    for (const n in A.weights) A.weights[n] = 0; const dn = this.dance;
    for (const n of ['happy', 'sad', 'surprised', 'relaxed', 'drunk', 'blush', 'angry']) { this.emoW[n] = (this.emoW[n] || 0) + ((this.emo === n ? 1 : 0) - (this.emoW[n] || 0)) * (1 - Math.exp(-dt * 14)); if (this.emoW[n] > .002) A.set(n, this.emoW[n]); }
    const eb = Math.max(this.emoW.happy, this.emoW.drunk), hb = this.emoW.relaxed * .55 + this.emoW.sad * .45, hj = A.has('joy'); const jy = hj ? c.joy * (1 - eb) : 0;
    if (A.arkit && on && !dn) for (const n in this.raw) { const m = o.mirror ? n.replace(/Left$|Right$/, x => x === 'Left' ? 'Right' : 'Left') : n; if (A.has(m)) A.set(m, this.raw[n]); }
    else {
      A.set('blinkLeft', c.blinkLeft * (1 - jy) * (1 - eb) * (1 - hb)); A.set('blinkRight', c.blinkRight * (1 - jy) * (1 - eb) * (1 - hb)); if (hj) A.set('joy', jy);
      const mo = 1 - this.emoW.surprised * .45; for (const n of ['aa', 'ih', 'ou', 'ee', 'oh']) A.set(n, c[n] * mo); const cl = 1 - Math.max(...['happy', 'sad', 'surprised', 'relaxed'].map(n => this.emoW[n])); A.set('smile', c.smile * cl); A.set('frown', c.frown * cl); A.set('wide', c.wide * (1 - this.emoW.surprised)); if (dn && !on) { A.set('drunk', 1); A.set('aa', .9); }
    }
    A.look(c.lx * (1 - c.blinkLeft) + (1 - s) * .15 * Math.sin(T * .7), c.ly * (1 - c.blinkLeft));
    // ---- 몸 ----
    if (dn) {
      this.danceT += dt * dn.fps; const n = dn.frames.length, x = this.danceT % n, i = Math.floor(x), f0 = dn.frames[i], f1 = dn.frames[(i + 1) % n], u = x - i, q0 = new Q(), q1 = new Q(); for (const b in f0.r) { q0.fromArray(f0.r[b]).slerp(q1.fromArray(f1.r[b]), u); if (b === 'head') q0.multiply(ID.clone().slerp(this.head, .7)); A.pose(b, q0); }
      A.hips(new V3().fromArray(f0.p).lerp(q1.set(...f1.p, 0), u)); return;
    }
    const h = new Q().slerpQuaternions(ID, this.head, 1); if (o.head !== 1) { const e = new E().setFromQuaternion(h, 'YXZ'); h.setFromEuler(new E(e.x * o.head, e.y * o.head, e.z * o.head, 'YXZ')); }
    const id = 1 - s, br = Math.sin(T * 1.7), B = o.body, e = new E().setFromQuaternion(h, 'YXZ'); const sx = clamp(this.pos.x / 20, 1) * B, sz = clamp(this.pos.z / 25, 1) * B;
    const chest = eu(e.x * .12 * B + sz * .10 + br * .010, e.y * .22 * B + id * .03 * Math.sin(T * .6), e.z * .16 * B - sx * .10 + id * .02 * Math.sin(T * .8)), spine = eu(sz * .10, e.y * .10 * B, -sx * .12);
    A.hips(new V3(sx * .05 + id * .006 * Math.sin(T * .8), clamp(this.pos.y / 100, .1) * .12 * B - .002 + .002 * br, sz * .03)); A.pose('hips', eu(0, e.y * .05 * B, -sx * .03)); A.pose('spine', spine); A.pose('chest', chest);
    const up = eu(0, e.y * .05 * B, -sx * .03).multiply(spine).multiply(chest).invert(), want = eu(id * (.02 + .02 * Math.sin(T * .9)), id * .05 * Math.sin(T * .5), id * .035 * Math.sin(T * .65)).multiply(h), rel = up.multiply(want), nk = ID.clone().slerp(rel, .4); A.pose('neck', nk); A.pose('head', nk.clone().invert().multiply(rel));
    const ks = 1 - Math.exp(-dt * (22 - 14 * o.smooth));
    for (const side of SIDES) {
      const a = this.arm[side], m = side === 'left' ? 1 : -1; a.on += ((live && a.vis ? 1 : 0) - a.on) * (1 - Math.exp(-dt * 6)); a.u ??= new Q(); a.l ??= new Q(); a.h ??= new Q(); a.c ??= [...FN.map(() => [0, 0, 0]), [0, 0]]; if (a.vis) { a.u.slerp(a.tu, ks); a.l.slerp(a.tl, ks); a.h.slerp(a.th, ks); }
      const ru = eu(0, 0, 0).setFromEuler(new E(.10, -m * .12, -m * (1.10 + .012 * br), 'YZX')), rl = eu(0, -m * .28, 0), w = a.on * a.on * (3 - 2 * a.on); A.pose(side + 'UpperArm', ru.slerp(a.u, w)); A.pose(side + 'LowerArm', rl.slerp(a.l, w)); A.pose(side + 'Hand', eu(0, 0, -m * .08).slerp(a.h, w));
      const idle = [.18, .24, .30, .36]; FN.forEach((f, i) => FP.forEach((p, j) => { const tg = a.vis && a.curl ? a.curl[i][j] : idle[i] * (j ? 1 : .8); a.c[i][j] += (tg - a.c[i][j]) * ks; A.pose(side + f + p, eu(0, 0, -m * a.c[i][j])); })); ['Proximal', 'Distal'].forEach((p, j) => { const tg = a.vis && a.curl ? a.curl[4][j] : .12; a.c[4][j] += (tg - a.c[4][j]) * ks; A.pose(side + 'Thumb' + p, eu(0, m * a.c[4][j], 0)); });
    }
  }
}
