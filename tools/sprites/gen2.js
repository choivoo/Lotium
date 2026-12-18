// 고전풍 도트 캐릭터 생성기 v2 — 관절 애니메이션, 24fps
// 프레임 48x56, 시트 행: 0 대기(24) · 1 걷기(12) · 2 공격(12) · 3 피격(6)
const FW = 48, FH = 56, GY = 54;
const ROWS = [['idle', 24], ['walk', 12], ['attack', 12], ['hurt', 6]];
const hx2 = c => [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16));
const sh = (c, f) => '#' + hx2(c).map(v => Math.max(0, Math.min(255, Math.round(f > 0 ? v + (255 - v) * f : v * (1 + f))))).map(v => v.toString(16).padStart(2, '0')).join('');
const mix = (a, b, t) => { const A = hx2(a), B = hx2(b); return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join(''); };
const rad = d => d * Math.PI / 180;

function draw(o, pose) {
  const G = [...Array(FH)].map(() => Array(FW).fill(null));
  const P = (x, y, c, keep) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < FW && y < FH && c) G[y][x] = { c, k: keep }; };
  const disc = (cx, cy, r, c, f, keep) => { for (let y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++) for (let x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++) if ((x - cx) ** 2 + (y - cy) ** 2 <= r * r && (!f || f(x, y))) P(x, y, c, keep); };
  const ell = (cx, cy, rx, ry, c, f, keep) => { for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) if (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1 && (!f || f(x, y))) P(x, y, c, keep); };
  const cap = (x0, y0, x1, y1, r, c, keep) => { const minx = Math.floor(Math.min(x0, x1) - r), maxx = Math.ceil(Math.max(x0, x1) + r), miny = Math.floor(Math.min(y0, y1) - r), maxy = Math.ceil(Math.max(y0, y1) + r);
    const dx = x1 - x0, dy = y1 - y0, L2 = dx * dx + dy * dy || 1;
    for (let y = miny; y <= maxy; y++) for (let x = minx; x <= maxx; x++) { const t = Math.max(0, Math.min(1, ((x - x0) * dx + (y - y0) * dy) / L2)); const px = x0 + dx * t - x, py = y0 + dy * t - y; if (px * px + py * py <= r * r) P(x, y, c, keep); } };
  const line = (x0, y0, x1, y1, c, keep) => { const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)) || 1; for (let i = 0; i <= n; i++) P(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, c, keep); };
  const poly = (pts, c) => { const ys = pts.map(p => p[1]); for (let y = Math.floor(Math.min(...ys)); y <= Math.ceil(Math.max(...ys)); y++) { const xs = []; for (let i = 0; i < pts.length; i++) { const [ax, ay] = pts[i], [bx, by] = pts[(i + 1) % pts.length]; if ((ay <= y + .5 && by > y + .5) || (by <= y + .5 && ay > y + .5)) xs.push(ax + (y + .5 - ay) / (by - ay) * (bx - ax)); } xs.sort((a, b) => a - b); for (let i = 0; i + 1 < xs.length; i += 2) for (let x = Math.round(xs[i]); x < Math.round(xs[i + 1]); x++) P(x, y, c); } };

  const p = pose, s = o.size || 0, cx = 23;
  const bob = p.bob || 0, lean = p.lean || 0;
  const hair = o.hair, hairD = sh(hair, -.35), hairL = sh(hair, .35), hairS = sh(hair, .55);
  const skin = o.skin, skinD = sh(skin, -.18);
  const robe = o.robe, robeD = sh(robe, -.28), robeL = sh(robe, .2);
  const pants = o.pants, boots = o.boots;
  const hipY = 42 + bob, shY = 27 + bob;
  const bx = cx + lean; // 상체 기준 x

  // ---------- 뒤 머리카락(몸 뒤) ----------
  const sway = p.sway || 0;
  if (o.hs === 'ponytail') { for (let i = 0; i < 16; i++) { const t = i / 15; const x = bx - 4 - t * 7 - Math.sin(t * 3 + sway) * 2 * t; const y = 11 + bob + t * 20; disc(x, y, 3.2 - t * 1.6, i % 4 === 0 ? hairD : hair); } }
  if (o.hs === 'long') { for (let y = 12; y <= 38; y++) { const t = (y - 12) / 26; const w = 5 + t * 2; const xo = Math.sin(t * 2 + sway) * 1.5 * t; for (let x = 0; x < w; x++) P(bx - 9 + x + xo, y + bob, x === 0 || (x + y) % 5 === 0 ? hairD : hair); } }
  if (o.cape) { poly([[bx - 5, shY], [bx + 3, shY], [bx + 2 - sway * 2, 47 + bob], [bx - 11 - sway * 3, 47 + bob]], o.cape); for (let y = shY + 3; y < 46 + bob; y += 4) P(bx - 6 - (y - shY) * .2, y, sh(o.cape, -.3)); }

  // ---------- 다리 ----------
  const leg = (hx, a, k, dark) => {
    const A = rad(a), K = rad(a - k);
    const kx = hx + Math.sin(A) * 6, ky = hipY + Math.cos(A) * 6;
    const fx = kx + Math.sin(K) * 6, fy = Math.min(GY - 1, ky + Math.cos(K) * 6);
    const pc = dark ? sh(pants, -.25) : pants, bc = dark ? sh(boots, -.25) : boots;
    cap(hx, hipY, kx, ky, 1.9, pc); cap(kx, ky, fx, fy - 1, 1.7, bc);
    for (let x = -1; x <= 3; x++) { P(fx + x, fy, bc); P(fx + x, fy - 1, x > 2 ? null : bc); }
    P(fx + 3, fy, sh(bc, -.3)); P(fx - 1, fy - 2, sh(bc, .3));
  };
  leg(bx - 2, p.legB || 0, p.kneeB || 0, true);

  // ---------- 뒤 팔 ----------
  const arm = (sx, a, e, dark, holdW) => {
    const A = rad(a), E = rad(a + e);
    const ex = sx + Math.sin(A) * 5, ey = shY + 1 + Math.cos(A) * 5;
    const hx = ex + Math.sin(E) * 5, hy = ey + Math.cos(E) * 5;
    const c = dark ? robeD : robe;
    cap(sx, shY + 1, ex, ey, 2.3, c); cap(ex, ey, hx, hy, 2.4, c);
    disc(hx + Math.sin(E) * .6, hy + Math.cos(E) * .6, 2.2, dark ? sh(o.trim, -.25) : o.trim);
    disc(hx + Math.sin(E) * 2, hy + Math.cos(E) * 2, 1.5, dark ? skinD : skin, null, 0);
    return [hx + Math.sin(E) * 2, hy + Math.cos(E) * 2, a + e];
  };
  arm(bx - 4, p.armB || 0, p.elbB || 0, true);

  // ---------- 몸통·도포 ----------
  const sk = p.skirt || 0;
  poly([[bx - 5 - s, shY], [bx + 5 + s, shY], [bx + 6 + s, 37 + bob], [bx - 6 - s, 37 + bob]], robe);
  poly([[bx - 6 - s, 36 + bob], [bx + 6 + s, 36 + bob], [bx + 8 + s + sk, 47 + bob], [bx - 8 - s + sk * .5, 47 + bob]], robe);
  for (let y = 38; y <= 46; y++) { P(bx + 2 + (y - 38) * .25 + sk * (y - 38) / 9, y + bob, robeD); }
  for (let x = bx - 8 - s + Math.round(sk * .5); x <= bx + 8 + s + sk; x++) { P(x, 46 + bob, o.trim); P(x, 47 + bob, sh(o.trim, -.3)); }
  // 깃
  for (let y = 0; y < 7; y++) { const l = bx - 3 + y * .5, r = bx + 3 - y * .45; for (let x = Math.ceil(l); x <= Math.floor(r); x++) P(x, shY + y, o.inner); P(Math.floor(l) - 0, shY + y, o.trim); P(Math.ceil(r) + 1, shY + y, o.trim); }
  // 허리띠
  for (let x = bx - 6 - s; x <= bx + 6 + s; x++) { P(x, 35 + bob, o.sash); P(x, 36 + bob, sh(o.sash, -.3)); }
  P(bx + 1, 35 + bob, sh(o.sash, .35)); line(bx - 1, 37 + bob, bx - 2 - sway * .7, 41 + bob, sh(o.sash, -.15)); line(bx, 37 + bob, bx - sway * .5, 40 + bob, o.sash);
  if (o.armor) { ell(bx - 4, shY + 1, 3, 2, o.armor); ell(bx + 4, shY + 1, 3, 2, o.armor); P(bx + 4, shY, sh(o.armor, .5)); P(bx - 4, shY, sh(o.armor, .5)); for (let x = bx - 4; x <= bx + 4; x += 2) P(x, 31 + bob, sh(o.armor, .2)); }
  if (o.jade) { P(bx + 4, 37 + bob, '#6fe0a8', 1); P(bx + 4, 38 + bob, '#3a9a70', 1); P(bx + 4, 39 + bob, '#c03030', 1); }

  // ---------- 앞 다리 ----------
  leg(bx + 2, p.legF || 0, p.kneeF || 0, false);

  // ---------- 머리 ----------
  const hy = 16 + bob + (p.headDy || 0), hxc = bx + 1 + (p.headDx || 0);
  cap(bx + 1, hy + 6, bx + 1, shY, 1.8, skinD);
  ell(hxc, hy + 1, 7, 7.2, skin);
  ell(hxc - 6, hy + 2, 1.3, 1.8, skinD); // 귀
  // 머리카락 덩어리
  const capF = (x, y) => y <= hy - 1 || x < hxc - 3 || (x < hxc && y < hy + 3);
  ell(hxc - .5, hy - 1.5, 8.6, 7.6, hair, capF);
  if (o.hs === 'bald') { ell(hxc - .5, hy - 1.5, 8.6, 7.6, sh(skin, .05), capF); [[hxc - 2, hy - 5], [hxc + 1, hy - 6], [hxc + 4, hy - 5]].forEach(([x, y]) => P(x, y, skinD, 1)); }
  else {
    // 앞머리 가닥
    const bangs = [[hxc + 1, 3], [hxc + 3, 4], [hxc + 5, 3], [hxc + 7, 2], [hxc - 1, 2]];
    bangs.forEach(([x, l]) => { for (let i = 0; i < l; i++) { P(x, hy - 1 + i, hair); P(x + 1, hy - 1 + i - 1, hair); } P(x, hy - 1 + l, hairD); });
    // 옆머리
    for (let y = hy; y <= hy + 8; y++) { P(hxc - 4, y, hair); P(hxc - 5, y, hairD); if (y > hy + 3) P(hxc - 3, y, hairD); }
    // 광택
    for (let x = hxc - 4; x <= hxc + 3; x++) P(x, hy - 6 + Math.round(Math.abs(x - hxc) * .3), hairL);
    P(hxc - 2, hy - 7, hairS, 1); P(hxc - 1, hy - 7, hairS, 1);
    // 가닥 음영
    [[hxc - 6, hy - 3], [hxc - 7, hy], [hxc - 3, hy - 4], [hxc + 2, hy - 4]].forEach(([x, y]) => { P(x, y, hairD); P(x + 1, y + 1, hairD); });
    if (o.hs === 'topknot' || o.hs === 'ponytail') { ell(hxc - 1, hy - 9, 3.4, 2.8, hair); P(hxc - 2, hy - 10, hairL); P(hxc - 1, hy - 11, hairS, 1); for (let x = hxc - 3; x <= hxc + 1; x++) P(x, hy - 7, o.band); }
    if (o.hs === 'wild') [[hxc - 6, hy - 8], [hxc - 2, hy - 10], [hxc + 3, hy - 9], [hxc + 7, hy - 6], [hxc - 9, hy - 4]].forEach(([x, y]) => cap(hxc, hy - 3, x, y, 1.2, hair));
    if (o.hs === 'bun') { disc(hxc - 6, hy - 6, 3.2, hair); P(hxc - 7, hy - 8, hairL); line(hxc - 9, hy - 9, hxc - 3, hy - 4, '#d4b060', 1); }
  }
  // 리본·띠
  if (o.ribbon) { for (let i = 0; i < 7; i++) { const t = i / 6; P(hxc - 4 - t * 5 - sway * t * 1.5, hy - 7 + t * 4, o.ribbon); P(hxc - 4 - t * 5 - sway * t * 1.5, hy - 6 + t * 4, sh(o.ribbon, -.3)); } }
  if (o.headband) for (let x = hxc - 7; x <= hxc + 7; x++) P(x, hy - 3, o.headband);
  if (o.hat) { ell(hxc, hy - 5, 13, 2.5, o.hat); ell(hxc, hy - 8, 6, 3.5, o.hat); for (let x = hxc - 12; x <= hxc + 12; x += 3) P(x, hy - 4, sh(o.hat, -.3)); P(hxc - 2, hy - 10, sh(o.hat, .3)); }
  // 얼굴
  if (!o.mask) {
    const ey = hy + 1;
    if (p.blink || p.hurt) { line(hxc + 3, ey + 2, hxc + 6, ey + 2, '#2a1a1a', 1); line(hxc - 1, ey + 2, hxc, ey + 2, '#2a1a1a', 1); }
    else {
      const iris = o.eye || '#3a2a20';
      for (let x = hxc + 3; x <= hxc + 6; x++) P(x, ey, '#1a1010', 1);
      for (let y = ey + 1; y <= ey + 3; y++) for (let x = hxc + 3; x <= hxc + 5; x++) P(x, y, y === ey + 3 ? sh(iris, .35) : iris, 1);
      P(hxc + 4, ey + 1, '#120a0a', 1); P(hxc + 3, ey + 1, '#ffffff', 1); P(hxc + 5, ey + 3, '#ffffff', 1);
      P(hxc + 6, ey + 1, '#f8f0e8', 1);
      for (let y = ey; y <= ey + 3; y++) P(hxc - 1, y, y === ey ? '#1a1010' : iris, 1); P(hxc, ey, '#1a1010', 1); P(hxc, ey + 1, iris, 1); P(hxc - 1, ey + 1, '#fff', 1);
    }
    if (o.fierce) { line(hxc + 2, ey - 2, hxc + 6, ey - 1, hairD, 1); line(hxc - 2, ey - 1, hxc, ey - 2, hairD, 1); }
    else { line(hxc + 3, ey - 2, hxc + 6, ey - 2, hairD, 1); }
    P(hxc + 7, ey + 4, skinD, 1);
    if (p.mouth) { P(hxc + 4, ey + 6, '#7a2a2a', 1); P(hxc + 5, ey + 6, '#7a2a2a', 1); P(hxc + 4, ey + 7, '#5a1a1a', 1); }
    else { P(hxc + 4, ey + 6, sh(skin, -.4), 1); P(hxc + 5, ey + 6, sh(skin, -.3), 1); }
    if (o.blush) { P(hxc + 2, ey + 5, o.blush, 1); P(hxc + 6, ey + 5, o.blush, 1); }
    if (o.beard) { ell(hxc + 3, hy + 7.5, 5, 2.6, o.beard, (x, y) => y >= hy + 6); P(hxc + 4, hy + 7, sh(skin, -.45), 1); }
    if (o.scar) line(hxc + 5, ey - 2, hxc + 7, ey + 4, '#b04a40', 1);
  } else {
    ell(hxc + 2, hy + 1, 6.5, 4, o.mask, (x, y) => y < hy + 4);
    P(hxc + 3, hy + 1, '#ffe090', 1); P(hxc + 4, hy + 1, '#ffe090', 1); P(hxc - 1, hy + 1, '#ffe090', 1);
    line(hxc - 3, hy - 2, hxc + 7, hy - 2, sh(o.mask, .3), 1); P(hxc + 8, hy - 3, sh(o.mask, -.2)); P(hxc - 4, hy - 4, sh(o.mask, -.2));
    P(hxc + 4, hy + 6, sh(skin, -.4), 1);
  }

  // ---------- 앞 팔 + 무기 ----------
  const [wx, wy, wa] = arm(bx + 4, p.armF || 0, p.elbF || 0, false);
  const W = o.w, ang = rad(p.wAng != null ? p.wAng : wa);
  const blade = (len, c1, c2, w2) => { const dx = Math.sin(ang), dy = Math.cos(ang); for (let i = 2; i <= len; i++) { P(wx + dx * i, wy + dy * i, c1, 1); P(wx + dx * i + (dy > 0 ? 1 : -1) * .7, wy + dy * i, c2, 1); if (w2) P(wx + dx * i - .7, wy + dy * i + .7, c2, 1); } P(wx + dx * (len + 1), wy + dy * (len + 1), '#ffffff', 1); };
  const guard = () => { const dx = Math.cos(ang), dy = -Math.sin(ang); for (let i = -2; i <= 2; i++) P(wx + Math.sin(ang) * 1.5 + dx * i, wy + Math.cos(ang) * 1.5 + dy * i, '#d4a64a', 1); P(wx - Math.sin(ang) * 2, wy - Math.cos(ang) * 2, '#5a3020', 1); };
  if (W === 'sword') { blade(16, '#eef4f8', '#8c9cac'); guard(); if (o.tassel) { P(wx - Math.sin(ang) * 3, wy - Math.cos(ang) * 3 + 1, '#c0302a'); P(wx - Math.sin(ang) * 3 - 1, wy - Math.cos(ang) * 3 + 2, '#c0302a'); } }
  if (W === 'saber') { const dx = Math.sin(ang), dy = Math.cos(ang); for (let i = 2; i <= 14; i++) { const c = i * i * .012; P(wx + dx * i - dy * c, wy + dy * i + dx * c, '#e8eef2', 1); P(wx + dx * i - dy * (c + 1), wy + dy * i + dx * (c + 1), '#8c9aa8', 1); } guard(); }
  if (W === 'spear') { const dx = Math.sin(ang), dy = Math.cos(ang); for (let i = -8; i <= 18; i++) P(wx + dx * i, wy + dy * i, '#6a4426', 1); for (let i = 19; i <= 23; i++) { P(wx + dx * i, wy + dy * i, '#e8eef2', 1); P(wx + dx * i + .8, wy + dy * i, '#9aa8b4', 1); } P(wx + dx * 18, wy + dy * 18 + 1, '#c0302a'); }
  if (W === 'staff') { const dx = Math.sin(ang), dy = Math.cos(ang); for (let i = -10; i <= 14; i++) P(wx + dx * i, wy + dy * i, i % 6 === 0 ? '#d4a64a' : '#8a5a2a', 1); disc(wx + dx * 15, wy + dy * 15, 1.8, '#d4a64a'); }
  if (W === 'axe') { const dx = Math.sin(ang), dy = Math.cos(ang); for (let i = -2; i <= 15; i++) { P(wx + dx * i, wy + dy * i, '#5a3a20', 1); P(wx + dx * i + 1, wy + dy * i, '#7a5030', 1); } ell(wx + dx * 13 - dy * 3, wy + dy * 13 + dx * 3, 3.5, 3.5, '#9aa4ac'); P(wx + dx * 13 - dy * 6, wy + dy * 13 + dx * 6, '#eef2f4', 1); }
  if (W === 'dagger') { blade(6, '#eef4f8', '#8c9cac'); }
  if (W === 'fan') { const dx = Math.sin(ang), dy = Math.cos(ang); for (let k = -3; k <= 3; k++) { const a2 = ang + k * .22; line(wx, wy, wx + Math.sin(a2) * 8, wy + Math.cos(a2) * 8, k % 2 ? '#e8e0c8' : '#c04040', 1); } }
  if (W === 'bow') { const dx = Math.sin(ang), dy = Math.cos(ang), nx = dy, ny = -dx; for (let i = -12; i <= 12; i++) { const t = i / 12; const bend = (1 - t * t) * 4; P(wx + nx * i + dx * bend, wy + ny * i + dy * bend, '#7a4a24', 1); P(wx + nx * i + dx * (bend + 1), wy + ny * i + dy * (bend + 1), '#a06a3a', 1); } const pull = p.pull || 0; line(wx + nx * -12, wy + ny * -12, wx - dx * pull, wy - dy * pull, '#e8e0c8', 1); line(wx - dx * pull, wy - dy * pull, wx + nx * 12, wy + ny * 12, '#e8e0c8', 1); if (pull) line(wx - dx * pull, wy - dy * pull, wx + dx * 14, wy + dy * 14, '#d8c8a0', 1); }
  if (W === 'fist') { disc(wx, wy, 2.2, '#e8e0c8'); P(wx, wy, '#b8ae94', 1); }
  // 베기 궤적
  if (p.arc) { for (let a = p.arc[0]; a <= p.arc[1]; a += 4) { const r = 15; const ax = bx + 9; P(ax + Math.sin(rad(a)) * r, shY + 1 + Math.cos(rad(a)) * r, a % 8 ? '#ffffff' : '#bfe8ff', 1); P(ax + Math.sin(rad(a)) * (r - 1), shY + 1 + Math.cos(rad(a)) * (r - 1), '#dff4ff', 1); } }

  // ---------- 명암 · 외곽선 ----------
  const out = G.map(r => r.map(v => v && v.c));
  for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
    const v = G[y][x]; if (!v || v.k) continue;
    const e = (dx, dy) => !(G[y + dy] && G[y + dy][x + dx]);
    const diff = (dx, dy) => { const n = G[y + dy] && G[y + dy][x + dx]; return n && n.c !== v.c && !n.k; };
    if (e(1, 0) || e(0, 1) || e(1, 1)) out[y][x] = sh(v.c, -.3);
    else if (e(-1, 0) || e(0, -1)) out[y][x] = sh(v.c, .22);
    else if (diff(0, -1)) out[y][x] = sh(v.c, -.12); // 겹침 아래 그림자
  }
  const fin = out.map(r => r.slice());
  for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
    if (out[y][x]) continue;
    const n = [[0, 1], [1, 0], [-1, 0], [0, -1]].map(([a, d]) => out[y + d] && out[y + d][x + a]).find(Boolean);
    if (n) fin[y][x] = mix(sh(n, -.7), '#1a0e14', .35);
  }
  if (p.flash) for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) if (fin[y][x]) fin[y][x] = mix(fin[y][x], '#ffffff', p.flash);
  return fin;
}

function poses(o, row, i, n) {
  const t = i / n, ph = t * Math.PI * 2;
  if (row === 'idle') {
    const br = Math.sin(ph) > .3 ? 1 : 0;
    return { bob: br, sway: Math.sin(ph) * .8, armF: 8 + Math.sin(ph) * 3, elbF: o.w === 'bow' ? 0 : 35, armB: -6, elbB: 20, legF: 6, legB: -6, kneeF: 4, kneeB: 4, blink: i === 21 || i === 22, skirt: Math.sin(ph) * .6, wAng: o.w === 'bow' ? 90 : o.w === 'staff' || o.w === 'spear' ? 170 : o.w === 'sword' || o.w === 'saber' ? 28 : null };
  }
  if (row === 'walk') {
    const s = Math.sin(ph);
    return { bob: Math.abs(Math.cos(ph)) > .7 ? 0 : -1, legF: 28 * s, legB: -28 * s, kneeF: Math.max(0, -s) * 40 + 5, kneeB: Math.max(0, s) * 40 + 5, armF: -24 * s + 5, elbF: 25, armB: 24 * s, elbB: 20, sway: Math.cos(ph) * 1.5, skirt: s * 1.5, lean: 1, wAng: o.w === 'bow' ? 90 : o.w === 'staff' || o.w === 'spear' ? 160 : o.w === 'sword' || o.w === 'saber' ? 35 - 15 * s : null };
  }
  if (row === 'attack') {
    const k = [0, .2, .5, .8, 1, 1, 1, .9, .7, .5, .3, .1][i];
    const wind = i < 4 ? i / 3 : 0, strike = i >= 4 && i <= 6 ? (i - 3) / 3 : i > 6 ? 1 - (i - 6) / 6 : 0;
    if (o.w === 'bow') return { bob: 0, legF: 14, legB: -12, kneeF: 6, kneeB: 6, armF: 90, elbF: 0, armB: 80, elbB: 30, wAng: 90, pull: i < 6 ? i * 1.2 : 0, lean: i >= 6 && i < 8 ? -1 : 0, sway: -.5 };
    if (o.w === 'fist') return { bob: i >= 4 && i <= 6 ? 1 : 0, legF: 20 * k, legB: -18 * k, kneeF: 10, kneeB: 10, armF: -40 * wind + 95 * strike, elbF: 60 * (1 - strike), armB: -20, elbB: 60, lean: Math.round(3 * strike - wind), sway: -k, mouth: i >= 4 && i <= 6 };
    return { bob: i >= 4 && i <= 6 ? 1 : 0, legF: 22 * k, legB: -20 * k, kneeF: 10 * k, kneeB: 12 * k, armF: 160 * wind * (1 - strike) + (wind ? 0 : -10 + 100 * strike), elbF: 10, armB: -25 * k, elbB: 30, lean: Math.round(3 * strike - wind), sway: -k * 1.5, mouth: i >= 4 && i <= 6, arc: i === 4 ? [110, 160] : i === 5 ? [70, 150] : i === 6 ? [40, 110] : null };
  }
  // hurt
  return { bob: 1, lean: -Math.round(2 * Math.sin(t * Math.PI)), headDx: -1, legF: -8, legB: 10, kneeF: 10, kneeB: 10, armF: -30, elbF: 40, armB: -40, elbB: 30, hurt: 1, flash: i < 2 ? .7 - i * .3 : 0, sway: 1.5, mouth: 1 };
}

function sheet(o) {
  const c = document.createElement('canvas'); c.width = FW * 24; c.height = FH * 4; const g = c.getContext('2d');
  ROWS.forEach(([row, n], r) => { for (let i = 0; i < n; i++) { const F = draw(o, poses(o, row, i, n)); F.forEach((line, y) => line.forEach((col, x) => { if (col) { g.fillStyle = col; g.fillRect(i * FW + x, r * FH + y, 1, 1); } })); } });
  return c.toDataURL();
}

// ---------- 등장인물 ----------
const C = (hair, skin, robe, inner, trim, sash, pants, boots, w, ex = {}) => ({ hair, skin, robe, inner, trim, sash, pants, boots, w, band: ex.band || trim, ...ex });
const CHARS = {
  jin:    C('#2a2430', '#f4cca4', '#e8e4dc', '#a8c0d4', '#3a6a9c', '#2a527e', '#c8ccd0', '#3a3036', 'sword', { hs: 'topknot', band: '#3a6a9c', ribbon: '#3a6a9c', jade: 1, tassel: 1 }),
  ye:     C('#2a1c28', '#f8d4b0', '#4a9a88', '#f0ead8', '#e8dcb8', '#c8a050', '#2f6a5e', '#4a3028', 'dagger', { hs: 'ponytail', ribbon: '#d04a5a', blush: '#f0a08c', eye: '#5a2a3a' }),
  baek:   C('#2e241c', '#dcac80', '#3a4c80', '#e0d4b4', '#d8c088', '#8a2e2e', '#28345a', '#24222a', 'fist', { hs: 'topknot', band: '#8a2e2e', beard: '#2e241c', fierce: 1, size: 1 }),
  yeon:   C('#5a3020', '#f6d2b0', '#b84a3a', '#f4e8d0', '#e0b860', '#5a3020', '#6a2a20', '#3a2418', 'bow', { hs: 'long', ribbon: '#f0d070', blush: '#f0a08c', eye: '#6a3a20' }),
  hye:    C('#000000', '#e0b088', '#c88a30', '#f0e0b0', '#8a3020', '#8a3020', '#a07030', '#4a3020', 'staff', { hs: 'bald', size: 1 }),
  blade:  C('#1a1a1a', '#d8a878', '#9a2e28', '#2a2a2a', '#d4a64a', '#1e1e1e', '#3a1a18', '#1a1a1a', 'saber', { hs: 'wild', headband: '#2a2a2a', scar: 1, fierce: 1 }),
  archer: C('#3a2a1a', '#e0b890', '#6a7a3a', '#d8c890', '#a08a4a', '#3a2a1a', '#4a4a2a', '#2a2018', 'bow', { hs: 'topknot', hat: '#c8a868' }),
  bear:   C('#140e0a', '#c48858', '#6b4a2a', '#a83a2a', '#a83a2a', '#1a1a1a', '#3e2a16', '#141414', 'axe', { hs: 'wild', beard: '#140e0a', fierce: 1, size: 2, armor: '#5a5a5a' }),
  wolf:   C('#0e0a0e', '#e0c8b0', '#3a1418', '#1a0a0a', '#9a2a2a', '#c0a050', '#1e080a', '#0e0e0e', 'dagger', { hs: 'ponytail', mask: '#8a1a1a', ribbon: '#9a2a2a' }),
  soldier:C('#1a1416', '#dcb090', '#4a1a1e', '#2a2a2a', '#9a2a2a', '#2a2a2a', '#2a1a1a', '#1a1a1a', 'spear', { hs: 'topknot', armor: '#6a6a72', headband: '#9a2a2a', fierce: 1 }),
  boss:   C('#e8e8ee', '#e8d0b8', '#5a0e14', '#1a0406', '#d4a64a', '#d4a64a', '#2a0508', '#111111', 'sword', { hs: 'long', mask: '#b02020', size: 1, cape: '#2a0a0e' }),
  king:   C('#1a0a10', '#e0c0a0', '#2a0a12', '#d4a64a', '#d4a64a', '#d4a64a', '#1a0508', '#0a0a0a', 'saber', { hs: 'wild', armor: '#8a7a3a', cape: '#7a0a14', fierce: 1, size: 2, beard: '#1a0a10' }),
  traitor:C('#4a4a50', '#e8c8a8', '#e0e0d8', '#5a6a8a', '#8a9ab0', '#5a6a8a', '#c8c8c8', '#2a2a30', 'fan', { hs: 'topknot', band: '#8a9ab0', beard: '#6a6a70' }),
  elder:  C('#d8d8d8', '#e0c0a0', '#7a8a6a', '#e8e0c8', '#c8b880', '#5a4a2a', '#5a5a4a', '#3a3020', 'staff', { hs: 'bun', beard: '#e0e0e0' }),
  villager:C('#3a2a1a', '#e8c098', '#9a8a6a', '#e8dcc0', '#7a6a4a', '#5a4a3a', '#6a5a4a', '#3a2a1a', 'fist', { hs: 'bun' }),
};
window.SHEETS = Object.fromEntries(Object.entries(CHARS).map(([k, o]) => [k, sheet(o)]));
window.META = { FW, FH, ROWS };
