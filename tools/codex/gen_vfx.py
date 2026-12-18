"""픽셀 VFX 절차 생성 (Codex 이미지 한도 소진 시 대체). 8프레임 × 64px, 검은 배경(가산 합성).
출력: godot/assets/vfx/{id}.png + json
"""
import os, json, math, random
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '../../godot/assets/vfx')
os.makedirs(OUT, exist_ok=True)
S, NF = 64, 8

def hexc(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)

def put(f, x, y, c, a=1.0):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < S and 0 <= y < S:
        f[y, x] = np.maximum(f[y, x], c * a)

def disc(f, cx, cy, r, c, a=1.0):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r: put(f, x, y, c, a)

def ring(f, cx, cy, r, w, c, a=1.0):
    for y in range(S):
        for x in range(S):
            d = math.hypot(x - cx, y - cy)
            if r - w <= d <= r: put(f, x, y, c, a)

def arc(f, cx, cy, r, w, a0, a1, cin, cout, a=1.0):
    for y in range(S):
        for x in range(S):
            d = math.hypot(x - cx, y - cy)
            ang = math.atan2(y - cy, x - cx)
            if not (a0 <= ang <= a1): continue
            t = (ang - a0) / (a1 - a0)
            ww = w * math.sin(t * math.pi)          # 초승달: 가운데 두껍게
            if r - ww <= d <= r:
                put(f, x, y, cin if d > r - ww * 0.45 else cout, a)

def sparks(f, rnd, cx, cy, n, rad, c, a=1.0):
    for _ in range(n):
        an = rnd.uniform(0, math.tau); rr = rad * rnd.uniform(0.5, 1.0)
        x, y = cx + math.cos(an) * rr, cy + math.sin(an) * rr
        put(f, x, y, c, a)
        if rnd.random() < 0.4: put(f, x + 1, y, c, a * 0.6); put(f, x, y + 1, c, a * 0.6)

def make(id_, draw):
    frames = []
    for i in range(NF):
        f = np.zeros((S, S, 3), np.float32)
        draw(f, i / (NF - 1), random.Random(i * 31 + len(id_)))
        frames.append(f)
    sheet = np.clip(np.concatenate(frames, axis=1), 0, 255).astype(np.uint8)
    # 색 단계를 줄여 도트 느낌 (4단계)
    sheet = (sheet // 48 * 48 + (sheet > 0) * 15).clip(0, 255).astype(np.uint8)
    al = sheet.max(axis=2).astype(np.float32)
    rgba = np.zeros(sheet.shape[:2] + (4,), np.uint8)
    nz = al > 0
    rgba[..., :3][nz] = (sheet[nz].astype(np.float32) / al[nz][:, None] * 255).clip(0, 255)
    rgba[..., 3] = np.where(nz, np.clip(al * 1.4, 90, 255), 0)
    Image.fromarray(rgba, 'RGBA').save(f'{OUT}/{id_}.png')
    json.dump({'frames': NF, 'w': S, 'h': S}, open(f'{OUT}/{id_}.json', 'w'))
    print('vfx', id_)

W = hexc('#ffffff')

def slash(c1, c2):
    def d(f, t, rnd):
        a = 1 - max(0, t - 0.5) * 2
        span = min(1, t * 2.2)
        a0 = -2.4; a1 = a0 + 3.4 * span
        arc(f, 30, 34, 26, 9 * (1 - t * 0.5), a0, a1, W, c1, a)
        arc(f, 30, 34, 21, 4, a0 + 0.3, a1 - 0.2, c1, c2, a * 0.7)
        sparks(f, rnd, 30, 34, int(14 * t), 30, c1, a)
    return d

def burst(c1, c2, n=24):
    def d(f, t, rnd):
        a = 1 - max(0, t - 0.4) / 0.6
        r = 6 + t * 26
        ring(f, 32, 32, r, 3 + (1 - t) * 4, c1, a)
        if t < 0.35: disc(f, 32, 32, 10 * (1 - t * 2), W, 1)
        for k in range(n):
            an = k / n * math.tau + rnd.uniform(-.1, .1)
            for j in range(4):
                rr = r * (0.6 + j * 0.15) + rnd.uniform(-2, 2)
                put(f, 32 + math.cos(an) * rr, 32 + math.sin(an) * rr, c2 if j % 2 else c1, a)
    return d

def hit(f, t, rnd):
    a = 1 - t
    L = 6 + t * 22
    for k in range(8):
        an = k / 8 * math.tau + 0.2
        for j in range(int(L)):
            if j < L * 0.35: continue
            put(f, 32 + math.cos(an) * j, 32 + math.sin(an) * j, W if j < L * 0.6 else hexc('#ffd860'), a)
    if t < 0.4: disc(f, 32, 32, 7 * (1 - t), hexc('#fff4b0'), 1)
    sparks(f, rnd, 32, 32, 12, L + 4, hexc('#ffb040'), a)

def petal(f, t, rnd):
    a = 1 - max(0, t - 0.55) / 0.45
    pk, pd = hexc('#ff9ac0'), hexc('#e0507a')
    r0 = random.Random(5)
    for k in range(22):
        an = r0.uniform(0, math.tau); sp = r0.uniform(10, 30)
        x = 32 + math.cos(an) * sp * t; y = 32 + math.sin(an) * sp * t + t * t * 8
        rot = r0.uniform(0, 3) + t * 6
        for j in range(3):
            put(f, x + math.cos(rot) * j * 0.8, y + math.sin(rot) * j * 0.8, pk if j else W, a)
            put(f, x + math.cos(rot) * j * 0.8 + 1, y + math.sin(rot) * j * 0.8, pd, a * 0.8)
    if t < 0.3: ring(f, 32, 32, 6 + t * 40, 3, pk, 1)

def heal(f, t, rnd):
    a = math.sin(t * math.pi)
    g, g2 = hexc('#7dff9a'), hexc('#d8ffd8')
    r0 = random.Random(9)
    for k in range(16):
        x = 32 + r0.uniform(-20, 20); y = 58 - (r0.uniform(0, 30) + t * 30)
        if r0.random() < 0.3:
            for dd in (-2, -1, 0, 1, 2): put(f, x + dd, y, g2, a); put(f, x, y + dd, g2, a)
        else: put(f, x, y, g, a); put(f, x, y + 1, g, a * 0.6)
    ring(f, 32, 52, 10 + t * 14, 2, g, a * 0.8)

def gold(f, t, rnd):
    burst(hexc('#ffd040'), hexc('#fff0a0'), 16)(f, t, rnd)
    if t > 0.2: ring(f, 32, 32, 8 + t * 18, 2, hexc('#ffb020'), 1 - t)

FX = {
    'slash': slash(hexc('#9ad8ff'), hexc('#3a7ad0')),
    'ice': slash(hexc('#b0fff8'), hexc('#3ac0c8')),
    'hit': hit,
    'blood': burst(hexc('#ff3030'), hexc('#8a0a14')),
    'fire': burst(hexc('#ff9a30'), hexc('#ff4a10')),
    'gold': gold,
    'petal': petal,
    'heal': heal,
}
for k, fn in FX.items():
    make(k, fn)
