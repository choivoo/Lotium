// 2D 도트 캐릭터 시트 생성기 (64x64, 4프레임: 대기0 · 대기1 · 공격 · 피격)
// 실행: node tools/sprites/build.js  (Chromium에서 이 파일을 돌려 PNG로 저장)
const FW = 64, FH = 64;
const hx2 = c => [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16));
const sh = (c, f) => '#' + hx2(c).map(v => Math.max(0, Math.min(255, Math.round(f > 0 ? v + (255 - v) * f : v * (1 + f)))).toString(16).padStart(2, '0')).join('');

function frame(o, pose) {
  const G = [...Array(FH)].map(() => Array(FW).fill(null));
  let ox = 0, oy = 0;
  const P = (x, y, c) => { x = Math.round(x + ox); y = Math.round(y + oy); if (x >= 0 && y >= 0 && x < FW && y < FH) G[y][x] = c; };
  const R = (x0, y0, x1, y1, c) => { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) P(x, y, c); };
  const E = (cx, cy, rx, ry, c, f) => { for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) if (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1 && (!f || f(x, y))) P(x, y, c); };
  const L = (x0, y0, x1, y1, c, w = 1) => { const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)) || 1; for (let i = 0; i <= n; i++) { const x = x0 + (x1 - x0) * i / n, y = y0 + (y1 - y0) * i / n; P(x, y, c); if (w > 1) P(x + 1, y, c); } };
  const b = o.bulk || 0, cx = 24, rd = sh(o.robe, -.3), rl = sh(o.robe, .15);
  const up = pose === 'idle1' ? [0, 1] : pose === 'attack' ? [3, 0] : pose === 'hurt' ? [-2, 1] : [0, 0];

  // ---- 하체 (고정) ----
  const legA = pose === 'attack' ? 2 : 0;
  R(cx - 6, 58, cx - 2, 59, o.pants); R(cx + 3 + legA, 58, cx + 7 + legA, 59, o.pants);
  R(cx - 7, 60, cx - 2, 62, o.boots); R(cx + 3 + legA, 60, cx + 9 + legA, 62, o.boots);
  P(cx - 7, 60, sh(o.boots, .35)); P(cx + 3 + legA, 60, sh(o.boots, .35)); R(cx - 7, 62, cx - 2, 62, sh(o.boots, -.4)); R(cx + 3 + legA, 62, cx + 9 + legA, 62, sh(o.boots, -.4));
  for (let y = 45; y <= 57; y++) { const hw = 8 + b + (y - 45) * .45; R(Math.round(cx - hw), y, Math.round(cx + hw + 1 + (pose === 'attack' ? (y - 45) * .2 : 0)), y, o.robe); }
  for (let y = 46; y <= 57; y++) { P(cx + 3, y, rd); P(cx + 4, y, sh(o.robe, -.12)); if (y > 48) { P(cx - 4, y, sh(o.robe, -.16)); P(cx + 9 + b, y, sh(o.robe, -.16)); } if (y > 51) P(cx - 9 - b, y, sh(o.robe, -.1)); }
  for (let x = cx - 14 - b; x <= cx + 16 + b; x++) { P(x, 56, o.trim); P(x, 57, sh(o.trim, -.3)); if ((x + 1) % 4 === 0) P(x, 56, sh(o.trim, .35)); }
  // 치마 위 구름무늬
  [[cx - 6, 52], [cx + 7, 53]].forEach(([x, y]) => { P(x, y, rl); P(x + 1, y - 1, rl); P(x + 2, y, rl); });

  // ---- 상체 ----
  ox = up[0]; oy = up[1];
  if (o.long) R(cx - 9, 16, cx - 5, o.long > 1 ? 44 : 36, o.hair);
  // 뒤쪽 팔
  R(cx - 11 - b, 29, cx - 7 - b, 40, rd); R(cx - 12 - b, 40, cx - 7 - b, 42, sh(o.trim, -.2)); E(cx - 9 - b, 45, 2, 2, sh(o.skin, -.15));
  // 몸통
  for (let y = 28; y <= 45; y++) { const hw = 7 + b + (y - 28) * .15; R(Math.round(cx - hw), y, Math.round(cx + hw + 1), y, o.robe); }
  // 교차 깃
  for (let y = 28; y <= 38; y++) { const l = cx - 4 + (y - 28) * .55, r = cx + 5 - (y - 28) * .6; for (let x = Math.ceil(l); x <= Math.floor(r); x++) P(x, y, o.inner); P(Math.floor(l), y, o.trim); P(Math.floor(l) - 1, y, sh(o.trim, -.25)); P(Math.ceil(r) + 1, y, o.trim); }
  P(cx + 1, 31, sh(o.inner, -.15)); P(cx + 1, 32, sh(o.inner, -.15));
  R(cx - 8 - b, 28, cx - 5 - b, 29, rl); // 어깨 하이라이트
  for (let y = 33; y < 42; y += 3) P(cx + 6 + b, y, rd); // 옷 주름
  // 허리띠
  R(cx - 8 - b, 41, cx + 9 + b, 44, o.sash); R(cx - 8 - b, 44, cx + 9 + b, 44, sh(o.sash, -.35)); R(cx - 8 - b, 41, cx + 9 + b, 41, sh(o.sash, .2));
  R(cx - 1, 41, cx + 2, 44, sh(o.sash, .3)); P(cx, 42, sh(o.sash, -.2)); P(cx + 1, 43, sh(o.sash, -.2));
  L(cx - 3, 45, cx - 4, 52, sh(o.sash, -.1), 2); L(cx - 1, 45, cx - 1, 50, o.sash);
  if (o.jade) { R(cx + 5, 45, cx + 6, 47, '#6fd0a0'); P(cx + 5, 48, '#c0302a'); }
  // 앞팔
  let hx, hy;
  if (pose === 'attack') { R(cx + 8 + b, 30, cx + 17 + b, 35, o.robe); R(cx + 8 + b, 35, cx + 17 + b, 35, rd); R(cx + 16 + b, 30, cx + 17 + b, 35, o.trim); hx = cx + 19 + b; hy = 33; }
  else { R(cx + 8 + b, 29, cx + 12 + b, 38, o.robe); R(cx + 9 + b, 38, cx + 13 + b, 39, o.robe); R(cx + 9 + b, 40, cx + 13 + b, 41, o.trim); P(cx + 9 + b, 33, rd); P(cx + 10 + b, 36, rd); hx = cx + 12 + b; hy = 44; if (pose === 'hurt') hy = 46; }
  // 목·얼굴
  R(cx - 2, 23, cx + 2, 28, sh(o.skin, -.2));
  E(cx + 1, 17, 7, 7.5, o.skin);
  E(cx - 5, 18, 1.5, 2, sh(o.skin, -.12)); P(cx - 5, 18, sh(o.skin, -.3));
  // 머리카락
  E(cx + .5, 13.5, 8.3, 7, o.hair, (x, y) => y <= 13 || x < cx - 3);
  R(cx - 7, 14, cx - 4, 23, o.hair);
  [[cx + 2, 14], [cx + 3, 14], [cx + 3, 15], [cx + 6, 14], [cx + 7, 14], [cx + 7, 15], [cx + 8, 15], [cx + 8, 16], [cx - 1, 14], [cx, 15]].forEach(([x, y]) => P(x, y, o.hair));
  E(cx - .5, 5.5, 4, 3.4, o.hair); R(cx - 4, 8, cx + 3, 9, o.band); P(cx - 5, 9, o.band); L(cx - 6, 10, cx - 8, 15, sh(o.band, -.2)); L(cx - 5, 10, cx - 7, 14, o.band);
  // 머리결 하이라이트
  [[cx - 2, 4], [cx - 1, 3], [cx, 3], [cx + 3, 9], [cx + 4, 10], [cx + 5, 10], [cx - 4, 11], [cx - 5, 12]].forEach(([x, y]) => P(x, y, sh(o.hair, .32)));
  [[cx - 6, 17], [cx - 6, 20], [cx - 5, 22]].forEach(([x, y]) => P(x, y, sh(o.hair, -.3)));
  if (o.headband) R(cx - 7, 12, cx + 9, 13, o.headband);
  // 얼굴
  const eye = o.eye || '#1a1418';
  if (pose === 'hurt') { R(cx + 1, 18, cx + 3, 18, eye); R(cx + 6, 18, cx + 8, 18, eye); }
  else {
    R(cx + 2, 17, cx + 3, 19, eye); R(cx + 7, 17, cx + 8, 19, eye);
    P(cx + 2, 17, '#ffffff'); P(cx + 7, 17, '#ffffff'); P(cx + 3, 19, sh(eye, .4)); P(cx + 8, 19, sh(eye, .4));
  }
  R(cx + 1, 15, cx + 3, 15, sh(o.hair, -.1)); R(cx + 6, 15, cx + 8, 15, sh(o.hair, -.1));
  if (o.fierce) { P(cx + 3, 16, sh(o.hair, -.1)); P(cx + 6, 16, sh(o.hair, -.1)); }
  P(cx + 9, 20, sh(o.skin, -.22)); P(cx + 9, 21, sh(o.skin, -.12));
  if (pose === 'hurt') R(cx + 5, 23, cx + 7, 23, sh(o.skin, -.45)); else { P(cx + 5, 23, sh(o.skin, -.35)); P(cx + 6, 23, sh(o.skin, -.3)); }
  P(cx - 1, 19, sh(o.skin, .3)); P(cx, 18, sh(o.skin, .3));
  if (o.blush) { P(cx + 1, 21, o.blush); P(cx + 2, 21, o.blush); P(cx + 8, 21, o.blush); }
  if (o.beard) { E(cx + 3, 23.5, 5.5, 3.4, o.beard, (x, y) => y >= 21); P(cx + 5, 23, sh(o.skin, -.45)); P(cx + 6, 23, sh(o.skin, -.45)); R(cx + 3, 21, cx + 8, 21, o.beard); }
  if (o.mask) { R(cx - 2, 14, cx + 10, 20, o.mask); [[cx + 2, 17], [cx + 3, 17], [cx + 7, 17], [cx + 8, 17]].forEach(([x, y]) => P(x, y, '#ffe6a0')); R(cx + 4, 13, cx + 6, 13, sh(o.mask, .25)); P(cx + 10, 14, sh(o.mask, -.3)); P(cx - 2, 13, sh(o.mask, .2)); P(cx + 9, 13, sh(o.mask, .2)); L(cx + 1, 19, cx + 9, 19, sh(o.mask, -.35)); }
  if (o.scar) L(cx + 3, 14, cx + 7, 21, '#b85a50');
  // ---- 무기 ----
  const w = o.w, atk = pose === 'attack';
  if (w === 'sword') {
    if (atk) { L(hx + 1, hy - 1, hx + 15, hy - 3, '#eef4f8'); L(hx + 1, hy, hx + 15, hy - 2, '#8c9aa8'); P(hx + 16, hy - 3, '#fff'); R(hx, hy - 3, hx, hy + 2, '#d4a64a'); }
    else { L(hx + 1, hy - 4, hx + 11, hy - 29, '#eef4f8'); L(hx + 2, hy - 4, hx + 12, hy - 29, '#8c9aa8'); P(hx + 11, hy - 30, '#fff'); R(hx - 2, hy - 3, hx + 4, hy - 2, '#d4a64a'); P(hx + 1, hy - 4, '#f0d080'); L(hx, hy, hx - 2, hy + 4, '#4a2a18', 2); L(hx - 3, hy + 5, hx - 4, hy + 9, '#c0302a'); }
  }
  if (w === 'dagger') {
    if (atk) { L(hx + 1, hy, hx + 8, hy - 1, '#eef4f8'); L(hx + 1, hy + 1, hx + 8, hy, '#8c9aa8'); for (let i = 0; i < 3; i++) L(hx + 12 + i * 5, hy - 4 + i * 3, hx + 15 + i * 5, hy - 4 + i * 3, '#dfe8ee'); }
    else { L(hx + 1, hy - 2, hx + 6, hy - 9, '#eef4f8'); L(hx + 2, hy - 2, hx + 7, hy - 9, '#8c9aa8'); R(hx, hy - 1, hx + 2, hy - 1, '#d4a64a'); }
    L(cx - 11 - b, 46, cx - 14 - b, 40, '#c8d0d8');
  }
  if (w === 'bow') {
    const bx = atk ? hx + 1 : hx + 2;
    for (let y = hy - 22; y <= hy + 12; y++) { const t = (y - (hy - 5)) / 17; P(bx + Math.round(5 * (1 - t * t)), y, '#7a4a24'); P(bx + 1 + Math.round(5 * (1 - t * t)), y, '#a06a3a'); }
    L(bx, hy - 22, atk ? bx - 6 : bx, hy - 5, '#e8e0c8'); L(atk ? bx - 6 : bx, hy - 5, bx, hy + 12, '#e8e0c8');
    if (atk) L(bx - 6, hy - 5, bx + 14, hy - 5, '#d8c8a8');
    R(cx - 13 - b, 26, cx - 10 - b, 36, '#5a3a20'); R(cx - 13 - b, 26, cx - 10 - b, 26, '#7a5230'); P(cx - 12 - b, 24, '#e0e0e0'); P(cx - 11 - b, 23, '#e0e0e0'); P(cx - 10 - b, 24, '#c03030');
  }
  if (w === 'axe') {
    if (atk) { L(hx - 2, hy + 2, hx + 12, hy - 1, '#5a3a20', 2); E(hx + 13, hy - 1, 4, 6, '#9aa4ac', (x, y) => x >= hx + 11); L(hx + 17, hy - 6, hx + 17, hy + 4, '#e8eef2'); }
    else { L(hx + 1, hy + 13, hx + 4, hy - 20, '#5a3a20', 2); E(hx + 9, hy - 15, 5, 7, '#9aa4ac', (x, y) => x >= hx + 5); L(hx + 14, hy - 21, hx + 14, hy - 9, '#e8eef2'); R(hx + 4, hy - 18, hx + 6, hy - 12, '#4a4a4a'); }
  }
  if (w === 'fist') { R(hx - 2, hy - 2, hx + 2, hy + 2, '#e8e0c8'); P(hx, hy, '#b8ae94'); P(hx - 1, hy + 1, '#b8ae94'); R(cx - 12 - b, 43, cx - 8 - b, 46, '#e8e0c8');
    if (atk) { for (let i = 0; i < 3; i++) L(hx + 4 + i * 3, hy - 4 + i * 4, hx + 10 + i * 3, hy - 4 + i * 4, 'rgba'.length ? '#fff2c0' : ''); } }
  if (w !== 'fist') E(hx, hy, 2, 2, o.skin);

  // ---- 명암 (왼쪽 위 광원) ----
  const out = G.map(r => r.slice());
  for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
    const c = G[y][x]; if (!c) continue;
    const e = (dx, dy) => !(G[y + dy] && G[y + dy][x + dx]);
    if (e(1, 0) || e(0, 1)) out[y][x] = sh(c, -.3);
    else if (e(2, 0) && x > cx) out[y][x] = sh(c, -.13);
    else if (e(-1, 0) || e(0, -1)) out[y][x] = sh(c, .2);
  }
  // ---- 선택적 외곽선 (이웃 색의 어두운 톤) ----
  const fin = out.map(r => r.slice());
  for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
    if (out[y][x]) continue;
    const n = [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([a, d]) => out[y + d] && out[y + d][x + a]).find(Boolean);
    if (n) fin[y][x] = sh(n, -.72);
  }
  return fin;
}

function sheet(o) {
  const c = document.createElement('canvas'); c.width = FW * 4; c.height = FH; const g = c.getContext('2d');
  ['idle0', 'idle1', 'attack', 'hurt'].forEach((p, i) => {
    const F = frame(o, p);
    F.forEach((r, y) => r.forEach((col, x) => { if (col) { g.fillStyle = col; g.fillRect(i * FW + x, y, 1, 1); } }));
  });
  return c.toDataURL();
}

const CHARS = {
  jin: { hair: '#1c1f26', skin: '#f0c8a0', robe: '#e4eaee', inner: '#9fb9cc', trim: '#3d6f9e', sash: '#2f5f8e', pants: '#bcc6d0', boots: '#2a2a32', band: '#3d6f9e', jade: 1, w: 'sword' },
  ye: { hair: '#1a1220', skin: '#f6d0ac', robe: '#4fa392', inner: '#f3efe0', trim: '#e9e2c8', sash: '#c8a05a', pants: '#2f6b60', boots: '#3a2a24', band: '#d14a5a', long: 2, blush: '#f0a890', w: 'dagger' },
  baek: { hair: '#2a2018', skin: '#d9a878', robe: '#3b4f86', inner: '#e0d6b8', trim: '#d9c58a', sash: '#8a2f2f', pants: '#263457', boots: '#1e1e22', band: '#8a2f2f', beard: '#2a2018', bulk: 1, fierce: 1, w: 'fist' },
  blade: { hair: '#141414', skin: '#d9a878', robe: '#9a2f2a', inner: '#2a2a2a', trim: '#d4a64a', sash: '#1e1e1e', pants: '#3a1a18', boots: '#1a1a1a', band: '#d4a64a', headband: '#2a2a2a', scar: 1, fierce: 1, w: 'sword' },
  archer: { hair: '#2a1e14', skin: '#e0b890', robe: '#7a4a8c', inner: '#d9c58a', trim: '#d9c58a', sash: '#2a2a2a', pants: '#3a2848', boots: '#1a1a1a', band: '#d4a64a', w: 'bow' },
  bear: { hair: '#140e0a', skin: '#c48858', robe: '#6b4a2a', inner: '#a83a2a', trim: '#a83a2a', sash: '#1a1a1a', pants: '#3e2a16', boots: '#141414', band: '#a83a2a', beard: '#140e0a', bulk: 3, fierce: 1, w: 'axe' },
  wolf: { hair: '#0a0a0a', skin: '#e0c8b0', robe: '#3a1418', inner: '#1a0a0a', trim: '#9a2a2a', sash: '#c0a050', pants: '#1e080a', boots: '#0e0e0e', band: '#9a2a2a', mask: '#7a1a1a', w: 'dagger' },
  boss: { hair: '#e6e6e6', skin: '#e0c8b0', robe: '#5a0e12', inner: '#1a0406', trim: '#d4a64a', sash: '#d4a64a', pants: '#2a0508', boots: '#111111', band: '#d4a64a', mask: '#b02020', bulk: 2, long: 2, w: 'sword' },
};
window.SHEETS = Object.fromEntries(Object.entries(CHARS).map(([k, o]) => [k, sheet(o)]));
