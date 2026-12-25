"""封面「拆信」用的素材：信封里衬、信封正面、封口（外/里）、信纸。画两倍大，游戏里缩一半用。
用法：python title_mail.py   直接写进 title/art，然后重新导入"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'title', 'art')
S = 2          # 成品是逻辑尺寸的两倍
A = 3          # 再放大三倍画，缩回去抗锯齿
K = S * A
INK, RED, REDD, CREAM = (20, 16, 20), (200, 16, 46), (150, 8, 30), (250, 240, 214)
W, H, PAD = 480, 300, 8
rng = np.random.default_rng(7); random.seed(7)

def new(w, h): return Image.new('RGBA', (w * K, h * K), (0, 0, 0, 0))
def P(pts): return [((x + PAD) * K, (y + PAD) * K) for x, y in pts]
def poly(im, pts, fill, line=4.0):
    d = ImageDraw.Draw(im); q = P(pts); d.polygon(q, fill=fill + (255,))
    if line: stroke(im, pts + [pts[0], pts[1]], line)
def stroke(im, pts, w, col=INK):
    ImageDraw.Draw(im).line(P(pts), fill=col + (255,), width=int(w * K), joint='curve')
    for x, y in P(pts):
        r = w * K / 2; ImageDraw.Draw(im).ellipse((x - r, y - r, x + r, y + r), fill=col + (255,))
def grain(im, amp=5):
    """纸的细颗粒，只动明暗，不动轮廓"""
    a = np.asarray(im).astype(np.float32); h, w = a.shape[:2]
    n = rng.normal(0, 1, (h, w)); n = (n + np.roll(n, 1, 0) + np.roll(n, 1, 1) + np.roll(n, (1, 1), (0, 1))) / 2
    b = np.asarray(Image.fromarray(rng.normal(0, 1, (h // 24 + 2, w // 24 + 2)).astype(np.float32)).resize((w, h), Image.BICUBIC))
    lum = a[..., :3].mean(-1) / 255
    a[..., :3] += ((n * 1.6 + b * 0.5) * amp * np.clip(lum * 1.6 - 0.35, 0, 1))[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
def save(im, name, g=5):
    im = im.resize((im.width // A, im.height // A), Image.LANCZOS); grain(im, g).save(os.path.join(OUT, name + '.png')); print(name, im.size)
def dots(im, mask, col, step, r):
    lay = Image.new('RGBA', im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(lay); y = 0; row = 0
    while y < im.height:
        x = (step / 2 if row % 2 else 0) * K
        while x < im.width: d.ellipse((x - r * K, y - r * K, x + r * K, y + r * K), fill=col + (255,)); x += step * K
        y += step * 0.86 * K; row += 1
    im.alpha_composite(Image.composite(lay, Image.new('RGBA', im.size, (0, 0, 0, 0)), mask))
def mask(size, pts):
    m = Image.new('L', size, 0); ImageDraw.Draw(m).polygon(P(pts), fill=255); return m
def stripes(im, m, w=15):
    """航空信的斜条边"""
    lay = Image.new('RGBA', im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(lay); i = 0; x = -im.height / K
    while x < im.width / K + 40:
        c = (RED, None, INK, None)[i % 4]
        if c: d.polygon([(x * K, im.height), ((x + w) * K, im.height), ((x + w) * K + im.height, 0), (x * K + im.height, 0)], fill=c + (255,))
        x += w; i += 1
    im.alpha_composite(Image.composite(lay, Image.new('RGBA', im.size, (0, 0, 0, 0)), m))
def ring(size, w, h, t):
    m = Image.new('L', size, 0); d = ImageDraw.Draw(m); d.rectangle((PAD * K, PAD * K, (PAD + w) * K, (PAD + h) * K), fill=255)
    d.rectangle(((PAD + t) * K, (PAD + t) * K, (PAD + w - t) * K, (PAD + h - t) * K), fill=0); return m

full = [(0, 0), (W, 0), (W, H), (0, H)]
sz = (W + PAD * 2, H + PAD * 2)
# 里衬：红底黑网点
b = new(*sz); poly(b, full, RED, 0); dots(b, mask(b.size, full), REDD, 13, 3.1); stroke(b, full + full[:2], 5); save(b, 'mail_back', 3)
# 正面口袋：V 形开口，底下两条折线，底边一条斜条
f = new(*sz); pk = [(0, 0), (W / 2, 168), (W, 0), (W, H), (0, H)]
poly(f, pk, CREAM, 0)
shade = [(0, H), (W / 2 - 6, 138), (W / 2 + 6, 138), (W, H)]
lay = new(*sz); ImageDraw.Draw(lay).polygon(P(shade), fill=(236, 220, 184, 255)); f.paste(lay, (0, 0), Image.fromarray(np.minimum(np.asarray(mask(f.size, shade)), np.asarray(mask(f.size, pk)))))
strip = np.asarray(mask(f.size, [(0, H - 15), (W, H - 15), (W, H), (0, H)])); stripes(f, Image.fromarray(strip))
stroke(f, [(0, H), (W / 2 - 24, 151)], 3.4); stroke(f, [(W, H), (W / 2 + 24, 151)], 3.4); stroke(f, pk + pk[:2], 5)
save(f, 'mail_front')
# 封口：外面米白，里面红；尖是圆的
def tip(h, r=16):
    a = math.atan2(h, W / 2); pts = [(0, 0), (W, 0)]; cx, cy = W / 2, h - r / math.cos(a)
    for i in range(13):
        t = math.pi / 2 - a + 2 * a * i / 12
        pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return pts
fl = tip(196)
o = new(W + PAD * 2, 196 + PAD * 2); poly(o, fl, (243, 230, 199), 0); stroke(o, fl + fl[:2], 5); save(o, 'mail_flap')
i = new(W + PAD * 2, 196 + PAD * 2); poly(i, fl, CREAM, 0)
inn = [((x - W / 2) * 0.86 + W / 2, y * 0.86 + 4) for x, y in fl]; ImageDraw.Draw(i).polygon(P(inn), fill=RED + (255,)); dots(i, mask(i.size, inn), REDD, 13, 3.1)
stroke(i, fl + fl[:2], 5); save(i, 'mail_flap_in', 3)
# 信纸：斜条边、淡横线、两道折痕、右上角空邮票框和邮戳波纹
LW, LH = 620, 400
l = new(LW + PAD * 2, LH + PAD * 2); lf = [(0, 0), (LW, 0), (LW, LH), (0, LH)]
poly(l, lf, (253, 247, 230), 0); stripes(l, ring(l.size, LW, LH, 13), 17)
d = ImageDraw.Draw(l)
for y in (112, 154, 196): d.line(P([(44, y), (LW - (180 if y < 170 else 44), y)]), fill=(226, 208, 176, 255), width=int(1.6 * K))
for y in (133, 267):   # 折痕：一条暗、下面一条亮
    for dy, c in ((0, (120, 96, 60, 46)), (2.2, (255, 255, 255, 150))):
        t = new(LW + PAD * 2, LH + PAD * 2); ImageDraw.Draw(t).line(P([(13, y + dy), (LW - 13, y + dy)]), fill=c, width=int(2.4 * K)); l.alpha_composite(t)
sx, sy, sw, sh = 468, 40, 108, 124  # 邮票，边上一圈齿孔
st = [(sx, sy), (sx + sw, sy), (sx + sw, sy + sh), (sx, sy + sh)]
ImageDraw.Draw(l).polygon(P([(x + 3, y + 4) for x, y in st]), fill=(214, 194, 160, 255)); ImageDraw.Draw(l).polygon(P(st), fill=(255, 255, 255, 255))
d = ImageDraw.Draw(l)
def hole(x, y):
    q = P([(x, y)])[0]; r = 3.6 * K; d.ellipse((q[0] - r, q[1] - r, q[0] + r, q[1] + r), fill=(253, 247, 230, 255))
for k in range(10): hole(sx + sw * k / 9, sy); hole(sx + sw * k / 9, sy + sh)
for k in range(11): hole(sx, sy + sh * k / 10); hole(sx + sw, sy + sh * k / 10)
box = [(sx + 9, sy + 9), (sx + sw - 9, sy + 9), (sx + sw - 9, sy + sh - 9), (sx + 9, sy + sh - 9)]
ImageDraw.Draw(l).polygon(P(box), fill=(247, 200, 72, 255)); dots(l, mask(l.size, box), (238, 178, 40), 11, 2.3); stroke(l, box + box[:2], 2.6)
stroke(l, lf + lf[:2], 5); save(l, 'mail_letter', 4)
