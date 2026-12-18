"""AI가 그린 도트 시트(마젠타 배경, 가로 1줄 N포즈)를 진짜 픽셀 해상도의 게임용 시트로 변환.

1) 마젠타 키잉  2) 픽셀 격자 크기/위상 추정 → 블록 대표색으로 축소(진짜 도트)
3) 열 투영으로 포즈 분리  4) 머리 중심 x·발끝 y 기준 정렬 → 같은 크기 셀에 배치
사용: python3 process_sheet.py in.png out.png [포즈수=6]
출력: out.png (가로 N칸) + out.json {w,h,frames}
"""
import sys, json
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
NP = int(sys.argv[3]) if len(sys.argv) > 3 else 6

im = np.asarray(Image.open(src).convert('RGB')).astype(np.int16)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
# 마젠타 판정: R,B 높고 G 낮음 (+ 경계 번짐 포함)
mag = (r > 150) & (b > 150) & (g < 110) & (np.abs(r - b) < 90)
alpha = ~mag

# ---- 픽셀 격자 추정 ----
def score(s, ox, oy, sub):
    a = sub[oy:, ox:]
    h, w = a.shape[0] // s * s, a.shape[1] // s * s
    a = a[:h, :w].reshape(h // s, s, w // s, s, 3)
    return np.abs(a - a.mean(axis=(1, 3), keepdims=True)).mean()

ys, xs = np.nonzero(alpha)
def period(axis):
    d = np.abs(np.diff(im.astype(np.float32), axis=axis)).sum(axis=2)
    d = (d > 40).astype(np.float32)
    sig = d.sum(axis=1 - axis)
    sig = sig - sig.mean()
    best, bs = -1e9, 8
    for s_ in range(5, 17):
        # 위상별 합: 진짜 격자면 한 위상에 경계가 몰림
        ph = np.array([sig[o::s_].sum() for o in range(s_)])
        v = (ph.max() - np.median(ph)) / s_ ** 0.15
        if v > best: best, bs = v, s_
    ph = np.array([sig[o::bs].sum() for o in range(bs)])
    return bs, int(np.argmax(ph))
sx, px = period(1)
sy, py = period(0)
S = int(round((sx + sy) / 2)) if abs(sx - sy) <= 1 else sx
OX, OY = (px + 1) % S, (py + 1) % S
E = 0
print(f'grid {S}px offset ({OX},{OY}) err {E:.2f}')

H, W = (im.shape[0] - OY) // S, (im.shape[1] - OX) // S
blk = im[OY:OY + H * S, OX:OX + W * S].reshape(H, S, W, S, 3)
ablk = alpha[OY:OY + H * S, OX:OX + W * S].reshape(H, S, W, S)
# 블록 중앙부의 중앙값 색 (경계 번짐 제외)
m = max(1, S // 4)
core = blk[:, m:S - m, :, m:S - m, :]
col = np.median(core.reshape(H, -1, W, 3) if False else core.transpose(0, 2, 1, 3, 4).reshape(H, W, -1, 3), axis=2)
acov = ablk[:, m:S - m, :, m:S - m].mean(axis=(1, 3))
small_a = acov > 0.5
cr, cg, cb = col[..., 0], col[..., 1], col[..., 2]
pinkish = (cr > cg + 45) & (cb > cg + 45)
small_a &= ~(pinkish & (cr > 140) & (cb > 140))   # 거의 마젠타 → 배경
small = np.zeros((H, W, 4), np.uint8)
small[..., :3] = np.clip(col, 0, 255)
small[..., 3] = np.where(small_a, 255, 0)

# 작은 고립 점 제거
def clean(a):
    n = np.zeros_like(a, int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy or dx: n += np.roll(np.roll(a, dy, 0), dx, 1)
    return a & (n >= 2)
small_a = clean(small_a); small[..., 3] = np.where(small_a, 255, 0)
# 가장자리의 보랏빛 번짐 → 외곽선 색
edge = small_a & ~(np.roll(small_a, 1, 0) & np.roll(small_a, -1, 0) & np.roll(small_a, 1, 1) & np.roll(small_a, -1, 1))
fr = edge & pinkish
small[fr, :3] = (42, 26, 32)

# ---- 포즈 분리: 열 투영 ----
colsum = small_a.sum(axis=0)
segs, inside = [], False
for x, v in enumerate(colsum):
    if v > 0 and not inside: st = x; inside = True
    if v == 0 and inside: segs.append([st, x]); inside = False
if inside: segs.append([st, len(colsum)])
# 너무 가까운(무기 끝 등) 조각 병합 → NP개가 될 때까지 가장 좁은 틈을 합침
while len(segs) > NP:
    gaps = [segs[i + 1][0] - segs[i][1] for i in range(len(segs) - 1)]
    i = int(np.argmin(gaps)); segs[i] = [segs[i][0], segs[i + 1][1]]; del segs[i + 1]
print('poses', len(segs))

frames = []
for x0, x1 in segs:
    a = small_a[:, x0:x1]
    rows = np.nonzero(a.any(axis=1))[0]
    y0, y1 = rows.min(), rows.max() + 1
    f = small[y0:y1, x0:x1]
    fa = f[..., 3] > 0
    # 머리 중심: 위쪽 30% 영역의 x 평균
    top = fa[: max(1, int(fa.shape[0] * 0.3))]
    hx = np.nonzero(top)[1].mean()
    frames.append((f, hx))

up = max(f.shape[0] for f, _ in frames)
left = max(int(np.ceil(hx)) for f, hx in frames) + 2
right = max(f.shape[1] - int(np.floor(hx)) for f, hx in frames) + 2
CW, CH = left + right, up + 2
CW += CW % 2
sheet = np.zeros((CH, CW * len(frames), 4), np.uint8)
for i, (f, hx) in enumerate(frames):
    ox = i * CW + left - int(round(hx))
    oy = CH - 1 - f.shape[0]
    reg = sheet[oy:oy + f.shape[0], ox:ox + f.shape[1]]
    msk = f[..., 3] > 0
    reg[msk] = f[msk]
Image.fromarray(sheet, 'RGBA').save(dst)
json.dump({'w': CW, 'h': CH, 'frames': len(frames), 'head_x': left, 'grid': S, 'body_h': int(frames[0][0].shape[0])}, open(dst.rsplit('.', 1)[0] + '.json', 'w'))
print('cell', CW, CH)
