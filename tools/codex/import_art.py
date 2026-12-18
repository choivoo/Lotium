"""art/ (Codex 생성 원본) → godot/assets/ 로 가공.
  sprites/*.png  → px/{id}.png+json   (process_sheet.py)
  portraits/*.png (2x2) → portraits/{id}_{neutral,smile,angry,sad}.png
  cutins/*.png, cg/*.png → 리사이즈(webp 대신 png, 최대 1600px)
  vfx/*.png (검은 배경 8프레임) → vfx/{id}.png + json (가로 N칸, 가산 합성용)
"""
import os, sys, json, subprocess
import numpy as np
from PIL import Image
A = os.path.join(os.path.dirname(__file__), '../../art')
G = os.path.join(os.path.dirname(__file__), '../../godot/assets')
only = set(sys.argv[1:])

def want(kind, f):
    return not only or kind in only

def newer(src, dst):
    return not os.path.exists(dst) or os.path.getmtime(src) > os.path.getmtime(dst)

def key_magenta(im):
    a = np.asarray(im.convert('RGB')).astype(np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = (r > 150) & (b > 150) & (g < 120) & (np.abs(r - b) < 90)
    soft = (r > g + 60) & (b > g + 60) & ~m      # 경계 번짐: 반투명 + 색 보정
    al = np.where(m, 0, 255).astype(np.uint8)
    al[soft] = 140
    rgb = a.copy()
    rgb[soft] = np.stack([np.minimum(r, g + 40), g, np.minimum(b, g + 40)], -1)[soft]
    return np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), al])

def segments(mask, axis, n):
    pr = mask.sum(axis=axis)
    segs, inside = [], False
    for i, v in enumerate(pr):
        if v > 0 and not inside: st = i; inside = True
        if v == 0 and inside: segs.append([st, i]); inside = False
    if inside: segs.append([st, len(pr)])
    segs = [s_ for s_ in segs if s_[1] - s_[0] > 4]
    while len(segs) > n:
        gaps = [segs[i + 1][0] - segs[i][1] for i in range(len(segs) - 1)]
        i = int(np.argmin(gaps)); segs[i] = [segs[i][0], segs[i + 1][1]]; del segs[i + 1]
    return segs

# ---- 스프라이트 ----
if want('sprites', 0):
    os.makedirs(f'{G}/px', exist_ok=True)
    for f in sorted(os.listdir(f'{A}/sprites')):
        if not f.endswith('.png') or 'old' in f: continue
        src, dst = f'{A}/sprites/{f}', f'{G}/px/{f}'
        if newer(src, dst):
            n = '6'
            print('sprite', f, subprocess.run(['python3', os.path.join(os.path.dirname(__file__), 'process_sheet.py'), src, dst, n], capture_output=True, text=True).stdout.replace('\n', ' '))

# ---- 초상화 2x2 ----
if want('portraits', 0) and os.path.isdir(f'{A}/portraits'):
    os.makedirs(f'{G}/portraits', exist_ok=True)
    for f in sorted(os.listdir(f'{A}/portraits')):
        if not f.endswith('.png'): continue
        id_ = f[:-4]; src = f'{A}/portraits/{f}'
        if not newer(src, f'{G}/portraits/{id_}_neutral.png'): continue
        rgba = key_magenta(Image.open(src))
        H, W = rgba.shape[:2]
        rgba[int(H * 0.86):, int(W * 0.9):, 3] = 0   # 생성기 워터마크(✦) 제거
        names = ['neutral', 'smile', 'angry', 'sad']
        cells = [(0, H // 2, 0, W // 2), (0, H // 2, W // 2, W), (H // 2, H, 0, W // 2), (H // 2, H, W // 2, W)]
        for nm, (y0, y1, x0, x1) in zip(names, cells):
            c = rgba[y0:y1, x0:x1]
            al = c[..., 3] > 0
            ys, xs = np.nonzero(al)
            if len(ys) == 0: continue
            c = c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            im = Image.fromarray(c, 'RGBA')
            if im.height > 720: im = im.resize((int(im.width * 720 / im.height), 720), Image.LANCZOS)
            im.save(f'{G}/portraits/{id_}_{nm}.png')
        print('portrait', id_)

# ---- 컷인 / CG ----
for kind, mx in (('cutins', 1600), ('cg', 1600)):
    if not want(kind, 0) or not os.path.isdir(f'{A}/{kind}'): continue
    os.makedirs(f'{G}/{kind}', exist_ok=True)
    for f in sorted(os.listdir(f'{A}/{kind}')):
        if not f.endswith('.png'): continue
        src, dst = f'{A}/{kind}/{f}', f'{G}/{kind}/{f[:-4]}.jpg'
        if not newer(src, dst): continue
        im = Image.open(src).convert('RGB')
        if im.width > mx: im = im.resize((mx, int(im.height * mx / im.width)), Image.LANCZOS)
        im.save(dst, quality=88)
        print(kind, f)

# ---- VFX ----
if want('vfx', 0) and os.path.isdir(f'{A}/vfx'):
    os.makedirs(f'{G}/vfx', exist_ok=True)
    for f in sorted(os.listdir(f'{A}/vfx')):
        if not f.endswith('.png'): continue
        src, dst = f'{A}/vfx/{f}', f'{G}/vfx/{f}'
        if not newer(src, dst): continue
        a = np.asarray(Image.open(src).convert('RGB'))
        lum = a.max(axis=2)
        mask = lum > 28
        segs = segments(mask, 0, 8)
        rows = np.nonzero(mask.any(axis=1))[0]
        y0, y1 = rows.min(), rows.max() + 1
        cw = max(s1 - s0 for s0, s1 in segs)
        frames = []
        for s0, s1 in segs:
            fr = np.zeros((y1 - y0, cw, 3), np.uint8)
            off = (cw - (s1 - s0)) // 2
            fr[:, off:off + s1 - s0] = a[y0:y1, s0:s1]
            fr[lum[y0:y1, :][:, :0].shape[0]:0] = 0
            frames.append(fr)
        sheet = np.concatenate(frames, axis=1)
        sheet[sheet.max(axis=2) <= 28] = 0
        im = Image.fromarray(sheet)
        # 도트 크기 유지하며 축소 (최대 프레임 높이 160)
        k = max(1, int(np.ceil((y1 - y0) / 160)))
        im = im.resize((im.width // k, im.height // k), Image.NEAREST)
        im.save(dst)
        json.dump({'frames': len(frames), 'w': im.width // len(frames), 'h': im.height}, open(dst[:-4] + '.json', 'w'))
        print('vfx', f, len(frames))
