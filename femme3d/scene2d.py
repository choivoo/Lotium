"""2D 배경/전경을 그려 3D 렌더와 합성. 사용: scene2d.py 렌더폴더 출력폴더 [프레임...]   (64프레임 루프 = 춤 4박)"""
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
W, H_, S, NL = 1920, 1080, 1.5, 64
FONT = os.environ.get('FS_FONT_KO', 'Pretendard-ExtraBold.otf'); SERIF = '/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf'
q = lambda *a: [v*S if i % 2 == 0 else (v-40)*S for i, v in enumerate(a)]      # 원본 1280x800 좌표 → 출력 좌표
def noise(seed, beta, w=W, h=H_, ax=1.):
    r = np.random.default_rng(seed); f = np.fft.rfft2(r.standard_normal((h, w))); ky = np.fft.fftfreq(h)[:, None]*h; kx = np.fft.rfftfreq(w)[None]*w
    k = np.sqrt((kx*ax)**2+ky**2); k[0, 0] = 1; a = np.fft.irfft2(f/k**beta, (h, w)); a -= a.min(); return a/a.max()
def layer(): im = Image.new('RGBA', (W, H_)); return im, ImageDraw.Draw(im)
blur = lambda im, r: im.filter(ImageFilter.GaussianBlur(r))
def add(a, im, k=1.):                                                          # 스크린(발광) 합성
    x = np.asarray(im, float)/255; return 1-(1-a)*(1-x[..., :3]*x[..., 3:]*k)
def over(a, im):
    x = np.asarray(im, float)/255; return a*(1-x[..., 3:])+x[..., :3]*x[..., 3:]
def back():
    n = noise(1, 1.7); m = noise(2, 1.5, ax=.35); yy, xx = np.mgrid[0:H_, 0:W]; r = np.hypot((xx-960)/900, (yy-430)/620)
    a = np.zeros((H_, W, 3)); g = np.clip(1.25-r, 0, 1)[..., None]
    a += g*(np.array([.40, .02, .13])*(.35+1.0*n[..., None])+np.array([.10, .0, .06])*m[..., None])
    im, d = layer(); rng = np.random.default_rng(7); pink = (255, 196, 238, 255); hot = (255, 60, 165, 255)
    def win(x0, x1, y0, y1, bars):                                             # 아치형 창
        a0 = q(x0, y0, x1, y1); r = (a0[2]-a0[0])/2; d.pieslice([a0[0], a0[1], a0[2], a0[1]+2*r], 180, 360, fill=pink); d.rectangle([a0[0], a0[1]+r, a0[2], a0[3]], fill=pink)
        for i in range(1, bars): x = a0[0]+(a0[2]-a0[0])*i/bars; d.line([x, a0[1], x, a0[3]], fill=(70, 6, 38, 255), width=7)
    c = q(655, 218)                                                            # 중앙 장미창 + 양옆 창
    d.pieslice([c[0]-225, c[1]-190, c[0]+225, c[1]+190], 180, 360, fill=pink)
    d.arc([c[0]-150, c[1]-125, c[0]+150, c[1]+125], 180, 360, fill=(70, 6, 38, 255), width=16)
    for t in range(200, 350, 20): u = math.radians(t); d.line([c[0]+150*math.cos(u), c[1]+125*math.sin(u), c[0]+226*math.cos(u), c[1]+191*math.sin(u)], fill=(70, 6, 38, 255), width=10)
    d.line([c[0], c[1]-125, c[0], c[1]], fill=(70, 6, 38, 255), width=9)
    for x0, x1 in ((502, 552), (566, 644), (666, 744), (758, 808)):
        d.rectangle(q(x0, 230, x1, 612), fill=pink)
        for y in range(290, 612, 62): d.line(q(x0, y, x1, y), fill=(70, 6, 38, 255), width=8)
        d.line(q((x0+x1)/2, 230, (x0+x1)/2, 612), fill=(70, 6, 38, 255), width=6)
    for bx in (298, 875):                                                      # 책/병이 꽂힌 진열장
        win(bx, bx+107, 112, 616, 6)
        for k, y in enumerate((246, 346, 440, 532, 616)):
            x = bx+1
            while x < bx+104:
                w = rng.uniform(5, 12); h = rng.uniform(38, 68)*(1 if k else .75); col = tuple(int(v) for v in np.array([205, 20, 115])*rng.uniform(.45, 1.1))+(255,)
                d.rectangle(q(x, y-h, x+w-1, y), fill=col)
                if rng.random() < .5: d.rectangle(q(x+w*.3, y-h-10, x+w*.65, y-h), fill=col)
                x += w+.6
            d.rectangle(q(bx-4, y, bx+111, y+13), fill=(44, 3, 24, 255))
    a = over(a, blur(im, 2.2)); a = add(a, blur(im, 26), .55); a = add(a, blur(im, 90), .5)
    s, d = layer(); K = (10, 3, 9, 255)                                        # 왼쪽 탁자 실루엣
    d.ellipse(q(185, 482, 345, 502), fill=K); d.polygon(q(255, 495, 285, 495, 292, 580, 335, 575, 335, 640, 180, 640, 180, 575, 245, 580), fill=K)
    d.line(q(268, 485, 290, 380), fill=K, width=5)
    for i in range(14): u = i*2.4; x, y = 300+16*math.cos(u)*(i/14)**.5, 372+18*math.sin(u)*(i/14)**.5; d.ellipse(q(x-7, y-5, x+7, y+5), fill=(58, 14, 40, 255))
    return over(a, blur(s, 1.5)), a*0
def text(d, x, y, t, sz, fill=(255, 255, 255, 255), st=0, font=SERIF, sf=(12, 4, 10, 255)):
    p = q(x, y); d.text(p, t, font=ImageFont.truetype(font, int(sz*S)), fill=fill, anchor='mm', stroke_width=st, stroke_fill=sf)
def front():
    im, d = layer()
    d.polygon(q(0, 614, 1280, 614, 1280, 800, 0, 800), fill=(17, 6, 15, 255)); d.line(q(0, 616, 1280, 616), fill=(92, 30, 66, 255), width=3)
    rug = (424, 625, 868, 625, 896, 671, 384, 671); d.polygon(q(*rug), fill=(30, 16, 30, 255)); d.line(q(*rug, *rug[:2]), fill=(128, 92, 122, 255), width=2)
    d.line(q(436, 631, 857, 631, 880, 665, 400, 665, 436, 631), fill=(84, 56, 82, 255), width=2)
    for i in range(26): x = 446+16*i; d.arc(q(x-6, 657, x+6, 667), 180, 360, fill=(98, 66, 94, 255), width=2)
    # 점수판
    d.polygon(q(848, 298, 1052, 288, 1052, 512, 848, 502), fill=(9, 4, 9, 255)); d.line(q(848, 298, 1052, 288, 1052, 512, 848, 502, 848, 298), fill=(64, 22, 46, 255), width=3)
    d.ellipse(q(918, 258, 978, 318), fill=(9, 4, 9, 255))
    for s in (-1, 1): d.arc(q(948+s*34-22, 246, 948+s*34+22, 290), 150 if s < 0 else 200, 340 if s < 0 else 30, fill=(9, 4, 9, 255), width=16)
    w = (244, 236, 242, 255); text(d, 907, 333, 'FEMME', 15, w); text(d, 979, 330, 'YOU', 15, w); text(d, 907, 367, '34', 44, w); text(d, 979, 366, '15', 44, w); text(d, 907, 418, '78', 27, w); text(d, 979, 418, '37', 27, w)
    d.line(q(943, 322, 943, 432), fill=(190, 78, 112, 255), width=3)
    for x in (907, 979): d.line(q(x-22, 394, x+22, 394), fill=(150, 70, 96, 255), width=2)
    d.rectangle(q(858, 408, 867, 480), fill=(214, 112, 150, 255)); d.rectangle(q(1034, 416, 1044, 490), fill=(116, 204, 196, 255))
    d.polygon(q(884, 455, 921, 447, 929, 484, 891, 493), fill=(238, 226, 232, 255)); d.ellipse(q(892, 455, 920, 484), outline=(196, 40, 72, 255), width=4); d.line(q(896, 459, 916, 480), fill=(196, 40, 72, 255), width=4)
    for x, y0 in ((1002, 628), (1026, 645), (136, 602), (158, 608)): d.rectangle(q(x-9, y0, x+9, 674), fill=(70, 34, 56, 255)); d.rectangle(q(x-9, y0, x-4, 674), fill=(104, 54, 80, 255))
    # 잔
    for gx in (508, 640, 772):
        o = lambda t, y: (gx+t*(23.5-6*(y-583)/68), y); g = q(*o(-1, 583), *o(1, 583), *o(1, 651), *o(-1, 651)); d.polygon(g, fill=(255, 226, 240, 235))
        for y0, y1, c in ((596, 604, (255, 170, 212, 255)), (604, 622, (240, 42, 132, 255)), (622, 638, (255, 178, 214, 255))): d.polygon(q(*o(-.84, y0), *o(.84, y0), *o(.84, y1), *o(-.84, y1)), fill=c)
        for t in (-.5, -.1, .35, .7): d.line(q(*o(t, 634), *o(t, 648)), fill=(236, 168, 200, 255), width=3)
        d.line(q(*o(.62, 588), *o(.62, 628)), fill=(255, 255, 255, 255), width=4); d.line(g+g[:2], fill=(255, 255, 255, 255), width=4)
    for x, t in ((508, '?'), (640, '?'), (776, '5')): text(d, x, 520, t, 58, st=6)
    t = Image.new('RGBA', (400, 90)); ImageDraw.Draw(t).text((200, 45), '잘 타지?', font=ImageFont.truetype(FONT, 33), fill='white', anchor='mm', stroke_width=4, stroke_fill=(20, 6, 14, 255))
    t = t.transform(t.size, Image.AFFINE, (1, .22, -10, 0, 1, 0), 3); im.alpha_composite(t, (960-200, 38)); return im
def flame(d, x, y, h, ph, k):
    sw = 3*math.sin(ph); hh = h*(1+.10*math.sin(ph*2+1)); 
    for s, c in ((1, (255, 40, 110, 255)), (.62, (255, 150, 200, 255)), (.34, (255, 245, 250, 255))):
        w = 8*s*k; pts = [(x+w*math.sin(u)*(1-.0)*(1 if math.cos(u) < 0 else (1-math.cos(u))**1.0*.9)+sw*max(0, math.cos(u))*s, y-hh*s*.45-hh*s*.55*math.cos(u)) for u in np.linspace(0, 2*math.pi, 40)]; d.polygon(q(*[v for p in pts for v in p]), fill=c)
def main(R, O, frames):
    os.makedirs(O, exist_ok=True); bg, _ = back(); fg = front(); yy, xx = np.mgrid[0:H_, 0:W]; e = np.maximum(np.abs(xx-960)/960, np.abs(yy-540)/540*.97)
    ns = [noise(11, 1.9, ax=1.), noise(12, 1.9, ax=1.)]; fine = noise(13, 1.45)
    samp = lambda a, dx, dy: np.roll(a, (int(round(dy)), int(round(dx))), (0, 1))
    for f in frames:
        p = 2*math.pi*f/NL; b = 2*math.pi*(f % 16)/16; a = bg*(1+.05*math.cos(b))
        ch = Image.open(f'{R}/{f%16:03d}.png').convert('RGBA'); gl = Image.new('RGBA', ch.size, (255, 90, 170, 0)); gl.putalpha(blur(ch.getchannel('A'), 16)); a = add(a, gl, .16); a = over(a, ch)
        mc, d = layer(); cx, cy = q(772, 650)                                  # 회전하는 마법진
        for r0, w in ((66, 5), (52, 3), (30, 3)): d.ellipse([cx-r0, cy-r0*.27, cx+r0, cy+r0*.27], outline=(255, 250, 255, 255), width=w)
        for i in range(8): u = 2*math.pi*(i+f/16)/8; v = u+2*math.pi*3/8; d.line([cx+52*math.cos(u), cy+52*.27*math.sin(u), cx+52*math.cos(v), cy+52*.27*math.sin(v)], fill=(255, 250, 255, 255), width=2)
        rug = np.asarray(fg); a = over(a, fg); g2 = mc.copy(); a = add(a, blur(g2, 9), .9)
        m = np.asarray(mc).copy(); gm = Image.new('L', (W, H_)); ImageDraw.Draw(gm).polygon(q(748, 583, 796, 583, 790, 651, 754, 651), fill=255); m[..., 3] = np.where(np.asarray(gm) > 0, 0, m[..., 3]); a = add(a, Image.fromarray(m))
        fl, d = layer(); 
        for i, (x, y, h) in enumerate(((1002, 628, 58), (1026, 645, 32), (136, 602, 26), (158, 608, 24))): flame(d, x, y, h, p*2+i*1.7, h/50+.35)
        a = add(over(a, blur(fl, 1)), blur(fl, 28), .8)
        n = .5*(samp(ns[0], 34*math.cos(p), 26*math.sin(p))+samp(ns[1], -30*math.sin(p), 34*math.cos(p))); k = e+(n-.5)*.95; t = np.clip((k-.70)/.22, 0, 1); t = t*t*(3-2*t)
        band = np.clip(1-np.abs(((k*5.2+samp(fine, 18*math.cos(p), 0)*1.3) % 1)-.5)*3.0, 0, 1)
        sm = np.array([.045, .012, .042])+np.array([.34, .17, .29])*(band*np.clip(1.55-k*1.05, 0, 1))[..., None]; a = a*(1-t[..., None])+sm*t[..., None]
        Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8)).save(f'{O}/{f:03d}.png')
if __name__ == '__main__': main(sys.argv[1], sys.argv[2], [int(x) for x in sys.argv[3:]] or range(NL))
