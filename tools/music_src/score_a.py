# 谱子（一）：现实街区 / 波普街 / 水墨江湖 / 三色格子 / 星夜
# 十九首里都藏着同一个“画家动机”：1-5-4-5-8-7-5（每首按自己的音阶变形），蜡笔童话里唱得最直白，终曲里揭晓。
from zsong import *


def M(s, unit=0.25, bar=4, **k):
    return mel(s, unit, bar, **k)


def _airy(m, dur, v, **k):
    """长笛和单簧管一起吹：单用哪一个都偏塑料，叠起来才像两个人"""
    k = {q: w for q, w in k.items() if q in ("frm", "slide_t")}
    x, y = flute(m, dur, v * .8, breath=.16, vib=.14, **k), clarinet(m - 12, dur, v * .7, **k)
    n = max(len(x), len(y))
    return np.pad(x, (0, n - len(x))) + np.pad(y, (0, n - len(y)))


def real():
    """现实街区：滑稽怪盗放克。主题沿用旧曲的偷偷摸摸动机，换成真放克编制。"""
    s = Song("real", 126, 32, swing=0.56, seed=11, key="A 小调（多利亚色彩）", name="现实街区")
    A = "Am7 | Am7 | Dm9 | E7#9 | Am7 | Am7 | F7 | E7#9 |"
    A2 = "Am7 | Am7 | Dm9 | G13 | C^7 | F^7 | Bm7b5 | E7#9 |"
    B = "F^7 | G6 | Em7 | Am7 | F^7 | G6 | E7#9 | E7#9 |"
    C = "Am7 | D9 | Am7 | D9 | F7 | E7 | Am7 | E7#9 |"
    P = s.pr = prog(A + A2 + B + C)
    # 主旋律：弱音小号（偷偷摸摸）→ 小号组（追逐）→ 长笛（喘口气）
    tp = s.ch("lead", lu=-3, pan=0.08, eq=[("hp", 250)], fx=[body("horn", .5)], rev={"room": .25, "plate": .08}, jit=6)
    a0 = "a4/2 r c5 e5/2 r d5 c5 r a4/2 r/2 g#4 a4 |"
    s.play(tp, mute_tpt, M(a0 + """ e5/3 r d5 r c5 r b4/2 r/2 a4 r b4 r | c5/2 r f5 a5/2 r g5 f5 r c5/2 r/2 e5 f5 |
        g5/2' r g#5 r/2 e5 d5 b4/2 r/2 g#4/2 b4 r | """ + a0 + """ e5/2 a5/2> g5 e5 c5/2 e5/4 r/4 | eb5/2 r d5 c5/2 r a4 c5 r eb5/2 r f5 r eb5 |
        e5/4 r/2 g5' r g#5' r e5 d5 b4 g#4 r/2 |"""), wah=900)
    s.play(tp, mute_tpt, M(a0 + """ e5/3 r d5 r c5 r b4/2 r/2 a4 r b4 r | c5/2 r f5 a5/2 r g5 f5 r c5/2 r/2 e5 f5 |
        b4/2 d5 f5 r a5/2 r g5 f5 e5 d5/2 b4 r/2 | e5/3 g5 r/2 b5/2 r g5 e5/4 r/2 | a5/3 g5 r/2 e5/2 r c5 a4/4 r/2 |
        d5 r f5 r a5/2 g5 f5 e5 r d5/2 r c5 b4 r | g#4 b4 d5 f5 g#5/2 r/2 e5' r/3 e5' r/3 |"""), at=8, wah=900)
    cl = s.ch("clar", lu=-9, pan=-0.25, rev={"room": .25}, jit=9, eq=[("lp", 5000)])
    s.play(cl, clarinet, M(a0 + """ e5/3 r d5 r c5 r b4/2 r/2 a4 r b4 r | c5/2 r f5 a5/2 r g5 f5 r c5/2 r/2 e5 f5 |
        b4/2 d5 f5 r a5/2 r g5 f5 e5 d5/2 b4 r/2 | e5/3 g5 r/2 b5/2 r g5 e5/4 r/2 | a5/3 g5 r/2 e5/2 r c5 a4/4 r/2 |
        d5 r f5 r a5/2 g5 f5 e5 r d5/2 r c5 b4 r | g#4 b4 d5 f5 g#5/2 r/2 e5' r/3 e5' r/3 |"""), at=8, oct=-1)
    ch = """ a5 r a5 g5 a5/2 c6/2> a5 r g5 f5 g5/4 | b5 r b5 a5 b5/2 d6/2> b5 r a5 g5 a5/4 | """
    hi = M(ch + "g5/2 b5/2 e6/4> d6/2 b5/2 g5/2 f#5/2 | e5/2 a5/2 c6/4 b5/2 a5/2 e5/4 |" + ch +
           "g#5 a5 b5 c6 d6 e6 f6 g#6 e6/3 r b5/2 r/2 | e6/3> r eb6/3> r d6/3> r db6/3> r |")
    br = s.ch("brass", lu=-1, pan=0.05, eq=[("hp", 200), ("pk", 3200, -3, .8)], fx=[body("horn", .5)], rev={"room": .3, "plate": .1}, jit=5)
    s.play(br, brass, hi, at=16, oct=-1, fc=4200, gate=.8, gain=1.25)
    xl = s.ch("xylo", lu=-9, pan=.25, rev={"room": .3}, jit=4)
    s.play(xl, xylo, hi, at=16)
    lo = [(b, [p[0] - (4 if (p[0] % 12) in (9, 4, 11, 2) else 3)], d, v * .8, f) for b, p, d, v, f in hi]
    lo = [(b, [min((x for x in range(p[0] - 5, p[0] - 1) if x % 12 in [0, 2, 4, 5, 7, 9, 11]), key=lambda x: abs(x - p[0] + 3.5) + (0 if x % 12 in chord_at(P, b + 64).pcs else 1))], d, v * .8, f) for (b, p, d, v, f) in hi]
    s.play(br, brass, lo[:-4], at=16, oct=-1, fc=2800, gate=.8, pan=-.3, gain=.75)
    fl = s.ch("flute", lu=-3, eq=[("lp", 3600)], pan=-0.12, rev={"room": .2, "plate": .15}, jit=7)
    s.play(fl, _airy, M("""a4/3 e5 r d5 e5/2 a5/4 g5/2 e5/2 | f#5/3 e5 r/2 d5/2 c5/4 r/4 | a4/3 e5 r d5 e5/2 c6/4 b5/2 a5/2 | f#5/2 a5/2 e5/4 r/2 d5 e5 f#5 g5 r/2 |
        a5/3* g5 r f5 eb5/2 c5/4 r/4 | g#5/3* f5 r e5 d5/2 b4/4 r/4 | a4' r a4' c5 r a4' r e5 r e5' g5 r e5 d5 c5 r | e5/2 r/2 d#5/2 r/2 d5/2 r/2 g#4 a4 b4 r |"""), at=24, oct=0)
    # 铜管应答（短促，带掉落）
    st_ = s.ch("stab", lu=-8, pan=-0.3, eq=[("hp", 220), ("pk", 3000, -3, .8)], fx=[body("horn", .4)], rev={"room": .3}, jit=5)
    s.comp(st_, brass, P, "................|..........x.x-..|................|......x.x..x....", 0, 8, 57, 69, 3, .8, .7, noroot=True, fc=2400)
    s.comp(st_, brass, P, "..............x.|..x.......x.x-..|..............x.|......x.x..x....", 8, 8, 57, 69, 3, .85, .7, noroot=True, fc=2600)
    s.comp(st_, brass, P, "................|..........X-..X.", 24, 6, 57, 69, 3, .85, .8, noroot=True, fc=2800, fall=3)
    # 击弦古钢琴 + 切音吉他
    cv = s.ch("clav", lu=-10, pan=-0.38, eq=[("hp", 180), ("pk", 900, 2, 1)], fx=[lambda x: phaser(x, .35, 350, 1900, 4, .3)], rev={"room": .15}, jit=4)
    s.comp(cv, clav, P, "x.o..xo.x.o.x..o", 0, 16, 55, 67, 3, .72, .55, noroot=True)
    s.comp(cv, clav, P, "x.o.x.ox.o.xo.x.", 24, 8, 55, 67, 3, .78, .55, noroot=True)
    gt = s.ch("gtr", lu=-13, pan=0.42, eq=[("hp", 320)], rev={"room": .15}, jit=4)
    s.comp(gt, steel, P, "..x,..x,,.x,..x,", 0, 24, 62, 74, 3, .7, .4, noroot=True, strum=.006, t60=.25, th=.08, noise_amt=.5)
    vb = s.ch("vib", lu=-12, pan=0.3, rev={"plate": .2}, jit=6)
    s.comp(vb, vibes, P, "x-----------....", 16, 8, 60, 74, 4, .6, 1.0, noroot=True)
    # 贝斯
    ba = s.ch("bass", lu=-5, eq=[("hp", 35), ("pk", 800, 2, 1)], sat=1.2, jit=3)
    s.bass(ba, ebass, P, "R/3 ./1 8/1' ./1 7/2 ./1 5/2 7/1' ./1 R/1 3/1 c/1", 0, 16, unit=.25, lo=28, hi=45)
    s.bass(ba, ebass, P, "R/2 8/1' ./1 R/2 8/2' 5/2 8/1' ./1 5/2 c/2", 16, 6, unit=.25, lo=28, hi=45)
    s.play(ba, ebass, M("e2/2 e2 r e3/2' r e2 g2/2 g#2/2 b2 d3 e3 r | e2/3 r eb2/3 r d2/3 r db2/2 c2 b1 |"), at=22)
    s.bass(ba, ebass, P, "R/3> ./3 R/1' ./1 8/1 7/1 ./1 5/1 7/1 ./1 3/1 c/1", 24, 8, unit=.25, lo=28, hi=45)
    # 鼓
    k = s.ch("kick", lu=-6, chk=False)
    s.dr(k, kick, "X..x..x...x.....|X..x..x...x..x..", 0, 16, kick=True, f0=50, dec=.22)
    s.dr(k, kick, "X.....x.x..x..x.", 16, 7, kick=True, f0=50, dec=.22)
    s.dr(k, kick, "X...X...X...X.xx", 23, 1, kick=True, f0=50, dec=.22)
    s.dr(k, kick, "X..x......x.....", 24, 8, kick=True, f0=50, dec=.22)
    sn = s.ch("snare", lu=-7, rev={"room": .22}, chk=False, jit=2)
    s.dr(sn, snare, "....X.,.,..,X..,", 0, 23, f=195, dec=.13)
    s.dr(sn, snare, "..x...x...x.xxXX", 23, 1, f=195, dec=.13)
    s.dr(sn, snare, "....X..,.,..X...", 24, 7, f=195, dec=.13)
    s.dr(sn, snare, "....X..x..x.XxXX", 31, 1, f=195, dec=.13)
    h = s.ch("hat", lu=-17, pan=0.25, chk=False, jit=3)
    s.dr(h, hat, "x.o.x.o.x.o.x...", 0, 16)
    s.dr(h, ohat, "..............x.", 0, 16, dec=.12)
    s.dr(h, hat, "xoxoxoxoxoxoxoxo", 16, 8)
    s.dr(h, hat, "x.o.x.o.x.o.x.o.", 24, 8)
    bg = s.ch("bongo", lu=-14, pan=-0.45, rev={"room": .25}, chk=False, jit=5)
    s.dr(bg, bongo, "o.x..xo...x.xx..", 0, 32, f=380)
    s.dr(bg, bongo, "...x....x..x....", 0, 32, f=265)
    s.cut(["clav", "gtr", "bass", "kick", "hat", "bongo", "stab"], [(30.5, 32), (62.5, 64)])  # 停一拍，踮脚
    cr = s.ch("cym", lu=-15, pan=.3, chk=False, rev={"room": .2})
    s.hits(cr, crash, [(64, .9), (96, .8), 0])
    s.hits(cr, triangle, [30, 62, 126], .6)
    # Boss 加强层：全城追捕
    s.slam("X.....X...X.....|X.....X...X.X.X.")
    s.riff(P, "R/2' ./1 R/1' b/2' ./2 R/2' ./1 t/1' 5/2' b/2'",
           [(sbass, 28, 41, 1, dict(fc=1500, res=.35)), (brass, 40, 53, .9, dict(fc=2000, growl=1.2, voices=3)), (ebass, 28, 41, .8, dict(bright=3000))], lu=0)
    s.clus(P, brass, "X-......X-..X...|........X-X-X---", lu=-3, lo=52, fc=3400, growl=2, fx=[body("horn", .4)])
    ss = s.ch("Bstr", "boss", lu=-6, eq=[("hp", 280), ("pk", 3000, -3, .8)], fx=[body("violin", .4)], rev={"room": .3, "plate": .1}, jit=4)
    s.wob(ss, strings, P, lo=69, hi=80, v=.75, gate=.6, a=.01, r=.05, voices=4, rest="xxxxxxxxxxxx.xxx")
    si = s.ch("Bsiren", "boss", lu=-11, pan=.3, chk=False, eq=[("hp", 300), ("lp", 2600)], rev={"plate": .5})
    for bar in range(0, 32, 2):  # 远处的警笛
        s.play(si, theremin, [(bar * 4 + i * 2, [69 + 6 * (i % 2)], 2, .8, "~" if i else "") for i in range(4)], vib=0, gate=1.0)
    bs = s.ch("Bsnare", "boss", lu=-8, rev={"room": .3}, chk=False)
    s.dr(bs, snare, "....X.......X..o|....X..o....XxXX", f=175, dec=.16)
    return s


def pop():
    """波普街：六十年代 go-go 大乐队 + 风琴 + 手拍"""
    s = Song("pop", 148, 40, seed=22, key="F 混合利底亚", name="波普街")
    A = "F7 | F7 | Bb9 | F7 | F7 | Ab7 | Bb9 C7 | F7 |"
    A2 = "F7 | F7 | Bb9 | F7 | Dm7 | G7 | 7 | C7 |".replace("| 7 |", "| C7sus |")
    B = "A7 | A7 | D7 | D7 | G7 | G7 | C7 | C7#5 |"
    A3 = "F7 | F7 | Bb9 | Bb9 | F7 | Ab7 Db^7 | Gm7 C7 | F7 |"
    C = "F7 | Eb6 | Bb9 | F7 | F7 | Eb6 | Ab6 Bb6 | C7 |"
    P = s.pr = prog(A + A2 + B + A3 + C)
    m = lambda t, **k: M(t, .5, **k)
    r1 = "c5> r a4 c5 r eb5/2 c5 | d5 c5 a4 f4/2 r/3 | d5> r bb4 d5 r f5/2 d5 | c5 a4 f4 r a4' a4' r/2 |"
    hook = m(r1 + "c5> r a4 c5 r eb5/2 c5 | eb5 c5 ab4 c5/2 r eb5/2 | d5 d5 f5 d5 e5 e5 g5 bb5 | a5/3> r f5' r/3 |" +
             r1 + "f5/2 d5 a4/2 d5 f5/2 | f5/2 d5 b4/2 d5 g5/2 | bb5/3 a5 g5/2 f5/2 | e5' r e5' g5 r bb5/3> |")
    hook3 = m(r1.replace("c5 a4 f4 r a4' a4' r/2", "f5 d5 bb4 r d5' d5' r/2") + "f4/2 c5 bb4 c5 f5> eb5/2 | c5/2 eb5 ab5/2 f5 db5/2 | d5 f5 bb5 g5 e5 g5 bb5 g5 | a5' r c6/2> r/2 f5' r |")
    tp = s.ch("brass", lu=-2, eq=[("hp", 190), ("pk", 3100, -3.5, .8)], fx=[body("horn", .5)], rev={"room": .3, "plate": .12}, jit=5)

    def harm(h, at, semis=(3, 4, 5)):
        out = []
        for b, p, d, v, f in h:
            c = chord_at(P, b + at * 4 + 1e-3)
            z = [x for x in range(p[0] - 7, p[0] - 1) if x % 12 in c.pcs]
            out.append((b, [max(z)] if z else [p[0] - 4], d, v * .85, f))
        return out
    for h, at in ((hook, 0), (hook3, 24)):
        s.play(tp, brass, h, at, fc=4300, gate=.82, pan=.18, gain=1.2)
        s.play(tp, brass, harm(h, at), at, fc=3400, gate=.82, pan=-.18)
        s.play(tp, brass, harm(harm(h, at), at), at, fc=2300, gate=.82, pan=-.4, gain=.9)
    bari = s.ch("bari", lu=-7, pan=-.15, eq=[("hp", 60), ("lp", 4500)], sat=1.6, rev={"room": .2}, jit=5)
    s.bass(bari, brass, P, "R/1 R/1' ./1 5/1 7/1 ./1 8/2'", 0, 16, unit=.5, lo=41, hi=52, fc=1500, base=220, growl=1.5)
    s.bass(bari, brass, P, "R/1 R/1' ./1 5/1 7/1 ./1 8/2'", 24, 8, unit=.5, lo=41, hi=52, fc=1500, base=220, growl=1.5)
    # 桥段：风琴领奏
    og = s.ch("organ", lu=-4, pan=.12, eq=[("hp", 180), ("lp", 5500)], rev={"room": .25}, jit=5)
    mid = m("""c#5/3 e5 g5/2 e5/2 | a5/4* g5 e5 c#5 r | f#5/3 a5 c6/2 a5/2 | d5/4 r d5 e5 f#5 | b4/3 d5 f5/2 d5/2 | g5/4* f5 d5 b4 r |
        e5/3 g5 bb5/2 g5/2 | e5' e5' g#5' g#5' bb5' bb5' c6/2> |""")
    s.play(og, organ, mid, 16, bars_=(8, 0, 8, 3, 0, 0, 0, 0, 0), gain=.45)
    sf = s.ch("surf", lu=-2, pan=-.05, eq=[("hp", 150), ("pk", 3000, -2, .8), ("lp", 5500)], fx=[body("guitar", .4)], rev={"plate": .3}, dly=(.5, .25, .14), jit=4)
    s.play(sf, lambda mm, d, v, **k: eguitar(mm, d, v, gain=2.8, tone=2900, vib=.22, scoop=.4), mid, 16, oct=-1)
    s.play(sf, steel, mid, 16, oct=0, gain=.5)
    s.play(og, organ, m("""r/2 f5+a5 r eb5+g5 f5+a5/2 r | r/2 g5+bb5' g5+bb5' r f5+a5 r eb5 | d5+f5 r d5+ab5 r d5+f5/2 bb4 d5 | c5+a4/3 r/5 |
        r/2 f5+a5 r eb5+g5 f5+a5/2 r | r/2 g5+bb5' g5+bb5' r bb5+d6/2 r | c6+ab5/3 r d6+bb5/3 r | e6+c6/6> r/2 |"""), 32, bars_=(8, 8, 8, 4, 0, 0, 0, 0, 3))
    oc = s.ch("orgcomp", lu=-12, pan=.4, eq=[("hp", 250), ("lp", 4200)], rev={"room": .2}, jit=5)
    s.comp(oc, organ, P, "..x...x.........|..x...x...x.x...", 0, 40, 57, 69, 3, .7, .4, noroot=True, bars_=(6, 0, 8, 5, 0, 3, 0, 0, 0), perc=.2)
    # 弹簧味吉他
    gt = s.ch("twang", lu=-9, pan=-.42, eq=[("hp", 140), ("pk", 2300, 2, 1)], dly=(.75, .25, .16), rev={"plate": .22}, jit=5)
    s.play(gt, steel, m("a3/2 c#4 e4 g4/2 e4 c#4 | a3/2 c#4 e4 a4/2 r/2 | d4/2 f#4 a4 c5/2 a4 f#4 | d4/2 f#4 a4 d5/2 r/2 | g3/2 b3 d4 f4/2 d4 b3 | g3/2 b3 d4 g4/2 r/2 | c4/2 e4 g4 bb4/2 g4 e4 | c4 e4 g#4 bb4 c5/2 r/2 |"), 16)
    s.play(gt, steel, m("f3' f3' ab3 a3 c4' r eb4/2 | eb3' eb3' g3 bb3 c4' r bb3/2 | bb3' bb3' d4 f4 ab4' r f4/2 | f3' f3' ab3 a3 c4/2 a3 f3 | f3' f3' ab3 a3 c4' r eb4/2 | eb3' eb3' g3 bb3 c4' r bb3/2 | ab3 c4 eb4 c4 bb3 d4 f4 d4 | c4 r c4 bb3 g3 e3 c3/2 |"), 32)
    ba = s.ch("bass", lu=-5, eq=[("hp", 38), ("pk", 750, 2, 1)], sat=1.2, jit=3)
    s.bass(ba, ebass, P, "R/2 5/1 6/1 R/1 8/1 6/1 5/1", 0, 16, unit=.5, lo=29, hi=46, bright=1500)
    s.bass(ba, ebass, P, "R/1 R/1' 3/1 5/1 6/1 5/1 3/1 c/1", 16, 8, unit=.5, lo=29, hi=46, bright=1500)
    s.bass(ba, ebass, P, "R/2 5/1 6/1 R/1 8/1 6/1 5/1", 24, 8, unit=.5, lo=29, hi=46, bright=1500)
    s.bass(ba, ebass, P, "R/1' R/1' ./2 R/1' ./1 R/1 c/1", 32, 8, unit=.5, lo=29, hi=46, bright=1500)
    k = s.ch("kick", lu=-6, chk=False)
    s.dr(k, kick, "X.....x.X.......", 0, 32, kick=True, f0=54, dec=.2)
    s.dr(k, kick, "X...X...X...X...", 32, 8, kick=True, f0=54, dec=.2)
    sn = s.ch("snare", lu=-7, rev={"room": .3, "plate": .06}, chk=False, jit=2)
    s.dr(sn, snare, "....X..x....X...", 0, 31, f=205, dec=.14)
    s.dr(sn, snare, "x.x.x.x.xxxxXXXX", 31, 1, f=205, dec=.14)
    s.dr(sn, snare, "..............xx|................|................|........x.x.X.X.", 32, 8, f=205, dec=.14)
    cp = s.ch("clap", lu=-9, rev={"room": .35}, chk=False, jit=4)
    s.dr(cp, clap, "....X.......X...", 0, 32)
    s.dr(cp, clap, "....X.X.....X...", 32, 8)
    tb = s.ch("tamb", lu=-16, pan=.35, chk=False, jit=4)
    s.dr(tb, tamb, "....X.......X...", 0, 16)
    s.dr(tb, tamb, "x.o.X.o.x.o.X.o.", 16, 24)
    rd = s.ch("ride", lu=-17, pan=-.3, chk=False, jit=3)
    s.dr(rd, ride, "x...x...x...x...", 16, 8)
    s.dr(rd, cowbell, "x...x...x...x...", 24, 8, v=.6)
    # “POW”：全员停住吸一口气，再一起砸下来
    acc = ["bari", "orgcomp", "twang", "bass", "kick", "snare", "clap", "tamb", "ride", "organ"]
    s.cut(acc, [(29.5, 31), (61.5, 63), (126, 127), (157.5, 159)])
    pw = s.ch("pow", lu=-2, eq=[("hp", 90)], fx=[body("horn", .5)], rev={"room": .4, "plate": .2}, chk=False)
    for b, c in ((31, "F7"), (63, "C7"), (127, "F7"), (159, "C7")):
        c = Chord(c)
        for q in voicing(c, 55, 77, 4) + [41 + (c.root - 41) % 12]:
            s.hit(pw, brass(q, .55, 1, fc=5000, fall=5, fall_t=.3, growl=1.5), b)
        s.hit(pw, slamhit(.9, 60), b)
        s.hit(pw, crash(.6), b)
    cr = s.ch("cym", lu=-15, pan=.2, chk=False)
    s.hits(cr, crash, [0, 32, 64, 96, 128])
    # Boss 加强层：间谍追杀
    s.slam("X..X......X.....|X..X....X...X.X.", bright=.7)
    dk = s.ch("Btom", "boss", lu=-6, chk=False, rev={"room": .2}, jit=3)  # 丛林通鼓
    s.dr(dk, tom, "..x...x.X.....x.|..x...x.X.x.x.xx", f=96, dec=.26)
    s.riff(P, "R/2' R/1' R/1' b/2' R/2' R/2' 7/2' 5/2' t/2'",
           [(steel, 40, 53, 1, dict(bright=3600)), (sbass, 28, 41, .9, dict(fc=1300)), (brass, 40, 53, .8, dict(fc=1900, growl=1.5))], lu=0, sat=2.0)
    s.clus(P, brass, "X--..X..........|............X-X-", lu=-2, lo=55, iv=(0, 4, 6, 10), fc=4200, growl=3, fx=[body("horn", .4)])
    ht = s.ch("Bshake", "boss", lu=-7, eq=[("hp", 300), ("pk", 3200, -3, .8)], fx=[body("horn", .4)], rev={"room": .3, "plate": .12})
    s.wob(ht, brass, P, step=.25, lo=67, hi=78, v=.75, gate=.9, rest="........xxxxxxxx|................", fc=3000, scoop=0)
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3}, jit=3)
    s.dr(bs, snare, "....X.......X...|....X.....x.XxXX", f=190, dec=.15)
    return s


def ink():
    """水墨江湖：古琴打底、箫唱、琵琶抢拍、大鼓留白"""
    s = Song("ink", 96, 24, seed=33, key="D 羽调（D F G A C）", name="水墨江湖", rev={"hall": dict(t60=2.8, bright=.35)})
    P = s.pr = prog("Dm | Dm | Bb^7 | C | Dm | F | Gm7 | Am7 |" * 3)
    m = lambda t, **k: M(t, .5, **k)
    xi = s.ch("xiao", lu=-4, pan=.06, eq=[("hp", 220), ("lp", 4200)], rev={"hall": .34}, jit=12)
    s.play(xi, xiao, m("""r/8 | r/8 | f5/3>~ d5 c5/2 a4/2~ | g4/4* r/4 | r/8 | r/8 | a5/3>~ g5 f5 d5 f5 g5 | a5/3* r/5 |
        d5/3> f5~ a5/2~ g5 f5 | g5/2 f5~ d5 r/4 | f5/3 g5 a5/2 c6/2~ | d6/2* a5/2 g5/2~ r/2 | d5/2> a5 g5 a5 d6>~ c6 a5 | a5/3 c6~ g5/2~ r/2 | g5 f5 d5 f5 c5/2~ d5/2 | a4/5* r/3 |"""), gate=.98)
    s.play(xi, xiao, m("r/8 | r/8 | r/8 | r/4 g4 a4 c5 d5 | a5/3*> r/5 | r/8 | g5/2 f5 d5~ g5/3~ r | a5/6* r/2 |"), 16, gate=.98)
    lo_ = s.ch("bowlow", lu=-8, eq=[("hp", 45), ("lp", 2200)], fx=[body("cello", .6)], rev={"room": .15, "hall": .12}, jit=4)
    s.bass(lo_, strings, P, "R/2' R/1' R/1' ./2 R/1' R/1' R/2' 5/1' R/1' ./2 7/1' 5/1'", 0, 24, unit=.25, lo=38, hi=50, gate=.8, a=.012, r=.06, voices=4, low=True)
    pp = s.ch("pipa", lu=-5, pan=-.28, eq=[("hp", 200), ("pk", 3000, -2, .8)], fx=[body("skin", .8)], rev={"room": .2, "hall": .16}, jit=5)
    # 前段：零星几下，留白
    s.play(pp, pipa, M("""d5> d5 r a4 r/4 d5 f5 d5 c5 a4/2> r/2 | r/8 a4 c5 d5 f5 d5/2> r/2 | r/12 bb4 d5 f5 r | r/8 g5> g5 r e5 c5/2 r/2 | d5> d5 r a4 r/4 d5 f5 g5 f5 a5/2> r/2 | r/8 c6 a5 g5 f5 a5/2> r/2 | r/12 g5 f5 d5 r | r/4 a4' a4' a4 c5 r/8 |"""), gain=1.2)
    # 中段：十六分分解，像雨点
    for bar in range(24):  # 琵琶节奏型：弹—挑挑—弹，带扫弦，不用绵密的分解和弦
        c = chord_at(P, bar * 4 + .01)
        r = 57 + (c.root - 57) % 12
        f = 57 + (c.root + 7 - 57) % 12
        pt = [(0, r, .95), (.75, r, .5), (1, f, .7), (1.5, r, .6), (2.5, r, .55), (2.75, r, .5), (3, f, .75)] if bar < 8 else [(0, r, 1), (.25, r, .5), (.5, r, .6), (1, f, .8), (1.5, r, .6), (1.75, r, .5), (2, f, .8), (2.5, r, .6), (3, r, .8), (3.25, r, .5), (3.5, f, .7)]
        for o, q, vv in pt:
            if bar % 8 == 7 and o >= 2:
                continue
            s.play(pp, pipa, [(bar * 4 + o, [q], .4, vv * .7, "")], gate=1.2, gain=.6 if bar >= 16 else .8)
        if bar % 4 == 0 and bar:
            s.play(pp, pipa, [(bar * 4, [50, 57, 62, 69], .8, 1.0, "")], strum=.014, gate=1.3)
    # 后段：琵琶领奏
    lead_ = M("""d5> d5 r d5 f5 d5 c5 a4 c5 c5 d5 r a4/2 r/2 | g4 a4 c5 a4 d5/2> r/2 a4 c5 d5 f5 g5/2 r/2 | f5> f5 r f5 g5 f5 d5 c5 d5/2 f5/2 a5/2 r/2 | g5 a5 g5 f5 d5 c5 d5 f5 g5/4> r/4 |
        a5/2> a5 g5 f5/2 d5/2 f5 g5 a5 c6 d6/2> r/2 | c6 a5 g5 a5 c6/2 a5/2 g5 f5 d5 f5 g5/2 r/2 | r/16 | a4 c5 d5 a4 g4 a4 c5 g4 a4/2> r/6 |""")
    s.play(pp, pipa, lead_, 16, gate=1.2, gain=1.35)
    for i in range(32):  # 轮指
        mm = [74, 77, 79, 74][i // 8]
        s.play(pp, pipa, [(22 * 4 + i * .125, [mm], .125, .5 + .3 * np.sin(np.pi * (i % 8) / 7), "")], gate=1.3)
    gq = s.ch("qin", lu=-3, pan=.18, eq=[("hp", 55)], fx=[body("qin", .8)], rev={"room": .15, "hall": .2}, jit=7)
    a = "d2/3 a2 d3/2~ r c3~ | d3/3* r a2 d3 r/2 | bb1/3 f2 d3/3~ r | c2/3 g2 e3/2~ d3/2~ | d2/3 a2 d3/2 f3~ d3~ | f2/3 c3 a2/2 r/2 | g2/3 d3 f3/2~ g3/2~ | a2/3 e3 d3~ c3~ a2/2~ |"
    s.play(gq, guqin, m(a), 0, gate=1.5, slide_t=.12)
    s.play(gq, guqin, m(a), 8, gate=1.5, slide_t=.12)
    s.play(gq, guqin, m("d2/2 d2 a2 d3 r a2 c3 | d2/2 d2 a2 d3/2 r/2 | bb1/2 bb1 f2 d3 r f2 a2 | c2/2 c2 g2 c3/2 r/2 | d2/2 d2 a2 d3 r a2 c3 | f2/2 f2 c3 f3/2 r/2 | g2/2 g2 d3 f3 r d3 c3 | a2/3 e3 a2/4~ |"), 16, gate=1.4, slide_t=.1)
    hx = s.ch("harm", lu=-13, pan=-.1, rev={"hall": .5})  # 泛音
    s.play(hx, softbell, m("d6/2 a5 r d6/2 r/2 | r/8 | f6/2 d6 r a5/2 r/2 | r/8 | a5/2 d6 r f6/2 r/2 | r/8 | d6/2 g5 r f6/2 r/2 | r/8 |"))
    s.play(hx, softbell, m("r/4 a5 d6 f6/2 | r/8 | r/4 d6 f6 a6/2 | r/8 | r/4 a5 d6 a6/2 | r/8 | r/8 | r/8 |"), 16)
    pd = s.ch("pad", lu=-15, eq=[("hp", 160), ("lp", 2400)], rev={"hall": .3})
    s.comp(pd, strings, P, "x---------------", 8, 16, 50, 65, 3, .5, 1.0, a=.5, r=.6, voices=5)
    dr = s.ch("drum", lu=-4, rev={"hall": .16, "room": .1}, chk=False, jit=5)
    s.dr(dr, taiko, "X..o..x.X.....o.|X..o..x.X...x...", 0, 8, f=66, dec=.55, kick=True)
    s.dr(dr, taiko, "X..o..x.X.o.x.o.|X..o..x.X...x.xx", 8, 16, f=66, dec=.55, kick=True)
    wb = s.ch("block", lu=-13, pan=.35, rev={"hall": .2}, chk=False, jit=4)
    s.dr(wb, block, "..o.x..o..o.x..o", 0, 8, f=820, dec=.03)
    s.dr(wb, block, "..o.x..ox.o.x..o", 8, 16, f=820, dec=.03)
    s.dr(wb, shaker, "o.o.x.o.o.o.x.o.", 0, 24, v=.35, f=5200, dec=.03)
    s.cut(["drum", "block", "qin", "pipa", "pad"], [(30, 32), (62, 64)])  # 留白：刀出鞘前的一静
    sf = s.ch("small", lu=-14, pan=-.35, rev={"hall": .25}, chk=False)
    s.dr(sf, shime, "............x.xx|................", 8, 16, f=290)
    s.hits(sf, fcym, [0, 32, 64, 48, 80], .8)
    s.hits(sf, gong, [32, 64], .5, f=96, dec=2.2)
    # Boss 加强层：杀气出来了
    s.slam("X..X......X.....|X..X..X.....X.XX", f=50, lu=0, rev={"hall": .14, "room": .12})
    s.riff(P, "R/2 R/1' R/1' 8/2' R/2' b/2' R/2' 7/2' 5/2'",
           [(strings, 38, 50, 1, dict(a=.01, r=.05, low=True, voices=5)), (guqin, 38, 50, .8, {}), (sbass, 26, 38, .55, dict(fc=700))], lu=0, sat=1.4, fx=[body("cello", .4)])
    pi = s.ch("Bpipa", "boss", lu=-3, pan=-.2, eq=[("hp", 200), ("pk", 3000, -3, .8)], fx=[body("skin", .7)], rev={"room": .2, "hall": .06}, jit=2)
    s.wob(pi, pipa, P, step=.125, lo=69, hi=80, v=.7, gate=1.0, pat=(0, 0, 0, 0, 1, 1, 0, 0), rest="xxxxxxxxxxxx....|xxxx....xxxxxxxx")  # 轮指压着小二度
    s.play(pi, pipa, [(b * 4 + o, [50, 57, 62, 63], .4, 1, "") for b in range(1, 24, 2) for o in (2, 3)], strum=.012, gain=1.2)  # 扫弦
    bb = s.ch("Bbang", "boss", lu=-10, pan=.3, chk=False, rev={"room": .3}, jit=3)
    s.dr(bb, block, "X..x..x.X..x..x.", f=1000, dec=.025)
    s.dr(bb, shime, "............xxxx|......xx....xxxx", f=320)
    gg = s.ch("Bgong", "boss", lu=-8, pan=.15, chk=False, rev={"hall": .2})
    s.hits(gg, gong, [0, 16, 32, 48, 64, 80], .9, f=82, dec=2.2)
    s.dr(gg, gong, "................|............x...", v=.4, f=410, dec=.5, bend=.12)
    dn = s.ch("Bdrone", "boss", lu=-7, eq=[("hp", 120)], rev={"hall": .2}, chk=False)
    s.drone(dn, strings, P, 38, 50, 2, trem=.6, trem_r=13)
    return s


def grid():
    """三色格子：布吉乌吉 12 小节 ×3。红=八分 黄=四分 蓝=全音符，三个声部严格各走各的格子"""
    s = Song("grid", 132, 36, swing=.58, sw=1.0, seed=44, key="G 布鲁斯", name="三色格子", rev={"room": dict(t60=.45)})
    bl = "G7 | G7 | G7 | G7 | C7 | C7 | G7 | G7 | D7 | C7 | G7 | D7 |"
    P = s.pr = prog(bl * 3)
    m = lambda t, **k: M(t, .5, **k)
    lh = s.ch("pianoL", lu=-6, pan=-.16, eq=[("hp", 55)], fx=[body("piano", .35)], rev={"room": .15}, vj=.02)
    s.bass(lh, piano, P, "R 3 5 6 7 6 5 3", 0, 12, unit=.5, lo=43, hi=60, gate=.85, v=.72)
    s.bass(lh, piano, P, "R 8 3 5 6 8 5 3", 12, 12, unit=.5, lo=36, hi=52, gate=.8, v=.75)
    s.bass(lh, piano, P, "R 8 R 8 3 5 6 7", 24, 12, unit=.5, lo=36, hi=52, gate=.8, v=.8)
    sb = s.ch("bass", lu=-5, eq=[("hp", 38)], vj=.02)
    s.bass(sb, subb, P, "R/2 5/2 6/2 5/2", 0, 12, unit=.5, lo=31, hi=43, gate=.8, h=.35)
    s.bass(sb, subb, P, "R/1' R/1' 5/2 6/2 5/2", 12, 24, unit=.5, lo=31, hi=43, gate=.8, h=.35)
    G = "b4 d5 r b4 d5 r f5 d5 |"
    red = m(G + G + G + "b4 d5 r f5 e5 r d5/2 | c5 e5 r c5 e5 r g5 e5 | bb4 e5 r bb4 e5 r g5 e5 |" + G + G +
            "a4 d5 r a4 d5 r f#5 d5 | g4 c5 r g4 c5 r e5 c5 | b4 d5 g5 r f5 d5 b4 r | a4 c5 d5 f#5 a5 r d5' r |")
    rd = s.ch("red", lu=-3, pan=.2, eq=[("hp", 180)], fx=[body("piano", .35)], rev={"room": .18}, vj=.03)
    s.play(rd, piano, red, 0, gate=.8, hard=.4)
    mb = s.ch("redm", lu=-7, pan=.32, rev={"room": .2}, vj=.02)
    s.play(mb, marimba, red, 0)
    # 第二遍：三个声部叠对位
    yl = s.ch("yellow", lu=-5, pan=-.3, rev={"room": .2}, vj=.02)
    s.play(yl, vibes, mel("""d5 b4 d5 f5 | g5 f5 d5 b4 | d5 e5 f5 d5 | g5 d5 b4 f4 | e5 g5 e5 c5 | bb4 c5 e5 g5 | d5 b4 d5 g5 | f5 d5 b4 g4 |
        f#5 d5 a4 c5 | e5 c5 g4 bb4 | b4 d5 f5 g5 | f#5 d5 c5 a4 |""", 1, 4), 12, motor=0, gate=.7)
    s.play(rd, piano, m("""g5 r g5 r f5 d5 r g5 | r d5 r b4 d5 r/3 | g5 r g5 r f5 d5 r g5 | r b5 r g5 f5 r/3 | g5 r e5 r bb5 g5 r e5 | r c5 r e5 g5 r/3 | g5 r g5 r f5 d5 r g5 | r d5 r b4 d5 r/3 |
        a5 r f#5 r c6 a5 r f#5 | g5 r e5 r bb5 g5 r e5 | g4 d5 c5 d5 g5 r f5 d5 | f#5 a5 c6 a5 f#5 d5 c5 a4 |"""), 12, gate=.7, hard=.4)
    bu = s.ch("blue", lu=-9, eq=[("hp", 150), ("lp", 3800)], rev={"room": .2}, vj=0)
    s.comp(bu, organ, P, "x---------------", 12, 24, 55, 67, 3, .7, .97, noroot=True, bars_=(0, 0, 8, 6, 0, 4, 0, 0, 0), perc=0, leslie=0.8, depth=.2)
    s.comp(bu, organ, P, "..x...x...x...x.", 0, 12, 55, 67, 3, .8, .5, noroot=True, bars_=(8, 0, 8, 4, 0, 2, 0, 0, 0), perc=.5)
    s.play(yl, vibes, m("r/8 | r/4 b4 d5 f5 r | r/8 | r/4 f5 d5 b4 r | r/8 | r/4 c5 e5 g5 r | r/8 | r/4 g5 f5 d5 r | r/8 | r/4 g5 e5 c5 r | r/8 | r/4 a4 c5 f#5 r |"), 0, motor=0)
    # 第三遍：齐奏大块和弦 + 走格子的十六分
    s.comp(rd, piano, P, "X..x..x.........|........X..x..x.", 24, 11, 62, 76, 4, .8, .6, hard=.3)
    s.play(rd, piano, m("a5+d5+f#5' r a5+d5+f#5' r c6+f#5+d5' r d6+a5+f#5/2> |"), 35, hard=.6)
    s.arp(yl, vibes, P, [0, None, 2, None, 1, None, 3, None], 24, 12, .25, 62, 79, 4, .5, .8, acc=[1, .6, .7, .6], motor=0)
    s.play(mb, marimba, m("""g4 d5 c5 d5 g5/2 f5 d5 | b4/2 d5 b4 g4/4 | g4 d5 c5 d5 g5/2 f5 d5 | f5/2 g5 f5 d5/4 | c5 g5 f5 g5 c6/2 bb5 g5 | e5/2 g5 e5 c5/4 | g4 d5 c5 d5 g5/2 f5 d5 | b4/2 d5 b4 g4/4 |
        d5 a5 g5 a5 d6/2 c6 a5 | c5 g5 f5 g5 c6/2 bb5 g5 | g5 f5 d5 b4 g4 b4 d5 f5 | f#5' r a5' r c6' r d6/2> |"""), 24, gain=1.5)
    k = s.ch("kick", lu=-5, chk=False, vj=0)
    s.dr(k, kick, "X...x...X...x...", 0, 36, kick=True, f0=55, dec=.16)
    cp = s.ch("clap", lu=-11, rev={"room": .25}, chk=False, vj=0)
    s.dr(cp, clap, "....X.......X...", 0, 12, dec=.07)
    s.dr(cp, clap, "....X.......X...", 12, 24, dec=.07)
    h = s.ch("hat", lu=-17, pan=.25, chk=False, vj=.02)
    s.dr(h, hat, "..x...x...x...x.", 0, 12)
    s.dr(h, hat, "x.x.x.x.x.x.x.x.", 12, 12)
    s.dr(h, hat, "x.x.x.x.x.x.x.x.", 24, 12)
    bx = s.ch("box", lu=-14, pan=-.35, chk=False, vj=0)
    s.dr(bx, block, "x..x..x.x..x..x.", 0, 36, f=700, dec=.025)
    s.dr(bx, block, "....x..x....x..x", 12, 24, f=1050, dec=.02)
    # Boss 加强层：格子开始往下砸
    s.slam("X..X..X.X..X..X.|X..X..X.X.X.X.X.", f=50)
    s.riff(P, "R/1 R/1 b/1 R/1 R/1 b/1 R/1 7/1 R/1 R/1 b/1 R/1 R/1 t/1 5/1 7/1",
           [(piano, 31, 43, 1, dict(hard=.8)), (sbass, 31, 43, .8, dict(fc=1200)), (piano, 43, 55, .5, dict(hard=.8))], lu=0, sat=1.5, v=1) if False else s.riff(P, "R/1 R/1 b/1 R/1 R/1 b/1 R/1 7/1 R/1 R/1 b/1 R/1 R/1 t/1 5/1 7/1",
           [(piano, 31, 43, 1, dict(hard=.8)), (sbass, 31, 43, .8, dict(fc=1200)), (piano, 43, 55, .5, dict(hard=.8))], lu=0, sat=1.5)
    s.clus(P, organ, "X.....X.....X...|....X.....X.....", lu=-6, lo=62, iv=(0, 1, 6, 7), gate=.5, bars_=(0, 0, 8, 8, 4, 2, 0, 0, 0), drive=2.5, depth=.2)
    s.clus(P, piano, "X...............|X...............", lu=-4, lo=43, iv=(0, 1, 6, 12, 13), name="Bpiano", gate=.9, hard=1, fx=[body("piano", .5)])
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, vj=.02, rev={"room": .3})
    s.dr(bs, snare, "....X.......X...|....X.......XxXx", f=200, dec=.12)
    ba = s.ch("Bpulse", "boss", lu=-9, pan=.25, eq=[("hp", 250), ("lp", 3800)], rev={"room": .15}, vj=0)
    s.wob(ba, chip, P, lo=67, hi=78, v=.7, gate=.5, pw=.5, vib=0, rest="xxxxxxxx........|................")
    return s


def star():
    """星夜：旋转的三拍子，弦乐打漩、八音盒、风、流星"""
    s = Song("star", 171, 64, beats=3, seed=55, key="E 小调（利底亚色彩）", name="星夜", rev={"hall": dict(t60=2.6, bright=.5)})
    A = "Em9 | Em9 | C^7 | C^7 | G | G | D/F# | D/F# | Em9 | Em9 | C^7 | C^7 | Am9 | Am9 | B7 | B7 |"
    B = "F^7#11 | F^7#11 | G6 | G6 | C^7 | C^7 | Em9 | Em9 | F^7#11 | F^7#11 | G6 | G6 | Am9 | Am9 | B7b9 | B7b9 |"
    C = "Em | Em/D | C^7 | B7 | Em | G | F^7#11 | B7 |" * 2
    P = s.pr = prog(A + A + B + C, 3)
    m = lambda t, **k: mel(t, 1, 3, **k)
    ma = """b5/3 | g5/2 a5 | b5/2 e6 | d6/3 | b5/2 d6 | g5/3 | a5/2 b5 | a5 f#5 d5 | e5/2 g5 | b5/3 | c6/2 b5 | g5/3 | a5 b5 c6 | e6/2 d6 | d#6/2 b5 | f#5/3 |"""
    mb = """a5/2 b5 | c6 b5 a5 | b5/2 d6 | e6/3 | e6/2 d6 | b5 g5 e5 | f#5/3 | g5 b5 f#6 | e6/2 c6 | b5/2 a5 | d6/2 b5 | g5/3 | c6/2 b5 | a5 g5 e5 | f#5/2 a5 | c6 b5 d#5 |"""
    mc = """e5/2 b5 | a5 b5/2 | e6/2 d6 | b5/3 | e5/2 g5 | d6/2 b5 | c6 b5 a5 | b5/2 d#5 | e6/2 b5 | a5 b5/2 | g6/2 f#6 | d#6/3 | e6/2 d6 | b5/2 g5 | a5 b5 c6 | b5/3 |"""
    bx = s.ch("box", lu=-3, pan=.1, rev={"hall": .28, "room": .1}, dly=(1.5, .3, .14), jit=5)
    s.play(bx, mbox, m(ma), 0, gate=2)
    s.play(bx, mbox, m(mb), 32, gate=2, gain=.7)
    s.play(bx, mbox, m(mc), 48, gate=2, gain=.8, oct=0)
    vl = s.ch("violin", lu=-2, pan=-.1, eq=[("hp", 200), ("pk", 450, -2.5, .8), ("pk", 3200, -1.5, .8)], fx=[body("violin", .5)], rev={"hall": .28}, jit=8)
    s.play(vl, strings, m(ma), 0, oct=-2, gate=1.02, vib=.18, voices=5, gain=.6)  # 开头大提琴先跟着八音盒哼，循环回来才不会一下子空掉
    s.play(vl, strings, m(ma), 16, oct=-1, gate=1.02, vib=.2, voices=5)
    s.play(vl, strings, m(mb), 32, gate=1.02, oct=-1, vib=.2, voices=6)
    s.play(vl, strings, [x for x in m(mc) if x[0] >= 24], 48, gate=1.02, oct=0, vib=.22, voices=6)  # 后半句才翻上高八度
    s.play(vl, strings, m(mc), 48, gate=1.02, oct=-1, vib=.2, voices=5, gain=.8)
    # 漩涡：八分分解，力度一圈圈涨落
    sw = s.ch("swirl", lu=-9, pan=-.32, eq=[("hp", 220)], fx=[body("violin", .4)], rev={"hall": .22}, jit=5)
    s.arp(sw, strings, P, [0, 1, 2, 3, 2, 1], 0, 64, .5, 59, 74, 4, .6, .85, acc=[1, .7, .8, .95, .8, .7], a=.02, r=.08, voices=3)
    hp = s.ch("harp", lu=-9, pan=.35, eq=[("hp", 150)], fx=[body("guitar", .4)], rev={"hall": .25}, jit=5)
    s.arp(hp, harp, P, [0, 2, 4, 5, 4, 2, 1, 3, 5, 7, 5, 3], 0, 64, .5, 52, 66, 4, .6, 1.5, acc=[1, .6, .7, .8, .6, .6])
    ce = s.ch("cello", lu=-6, eq=[("hp", 45)], fx=[body("cello", .6)], rev={"room": .15, "hall": .1}, jit=5)
    s.bass(ce, pizz, P, "R/1 ./2 5/1 ./2", 0, 48, unit=1, lo=36, hi=50, gate=1.2)
    s.bass(ce, pizz, P, "R/1 5/1 8/1", 48, 16, unit=1, lo=36, hi=50, gate=1.2)
    pz = s.ch("oompah", lu=-12, pan=.2, fx=[body("cello", .4)], rev={"room": .2, "hall": .1}, jit=5)
    T = triads(P)
    s.comp(pz, pizz, T, ".xx", 0, 64, 55, 67, 3, .65, .7, grid=1)
    pd = s.ch("horn", lu=-13, eq=[("hp", 120), ("lp", 1800)], rev={"hall": .3})
    s.comp(pd, brass, T, "x-----", 16, 48, 48, 62, 3, .5, .98, grid=1, a=.12, r=.3, scoop=0, fc=900, bite=0)
    k = s.ch("kick", lu=-6, chk=False)
    s.dr(k, kick, "x..", 0, 64, grid=1, kick=True, f0=50, dec=.2, click=.1)
    sn = s.ch("brush", lu=-15, pan=.15, chk=False, rev={"room": .2}, jit=6)
    s.dr(sn, brush, ".xo", 0, 48, grid=1)
    s.dr(sn, brush, "..x.xo", 48, 16, grid=2)
    s.dr(sn, triangle, "x...........", 16, 48, grid=1, v=.3)
    # 风：两股带通噪声慢慢打转（频率凑整圈，循环不断）
    wd = s.ch("wind", lu=-20, chk=False, width=1.4, rev={"hall": .2})
    t = np.arange(s.N) / SR
    for c, (r, ph) in enumerate(((5, 0), (7, 2.0))):
        L = np.sin(TAU * r * t / (s.N / SR) + ph)
        f = 700 * 2 ** (0.9 * L + .4 * np.sin(TAU * 3 * t / (s.N / SR)))
        n = np.tile(noise(s.N // 2 + 1), 2)[:s.N]
        wd.buf[c] += filt(n, f, 3.5, "bp") * (.5 + .5 * L) ** 1.5
    # 流星：一串往下掉的亮点
    mt = s.ch("meteor", lu=-13, chk=False, rev={"hall": .5}, dly=(.5, .4, .3))
    for b0, p0 in ((22, 1), (46, -1), (93, 1), (118, -1), (142, 1), (170, -1), (186, 1)):
        sc = [100, 98, 95, 93, 91, 88, 86, 83, 81, 79, 76]
        for i, q in enumerate(sc):
            s.hit(mt, glock(q, .1, .5 * (1 - i * .06)), b0 + i * .125, pan=p0 * (.8 - i * .14))
    # Boss 加强层：疯月亮
    s.slam("X..x.X|X.xx.x", grid=2, f=52, every=8, rev={"hall": .12, "room": .12})
    tk = s.ch("Btimp", "boss", lu=-4, chk=False, rev={"hall": .15, "room": .1})
    for b, d, c in P:
        r = 36 + (c.bass - 36) % 12
        for o, v in ((0, 1), (1.5, .6), (2, .75), (2.5, .5)):
            s.hit(tk, timp(r, 1, v), b + o)
    s.riff(P, "R R b R R 5", [(strings, 38, 50, 1, dict(a=.01, r=.05, voices=5, low=True)), (sbass, 26, 38, .6, dict(fc=800)), (brass, 38, 50, .6, dict(fc=1500))], unit=.5, lu=0, sat=1.3, fx=[body("cello", .4)], gate=.65)
    s.clus(P, brass, "X-..x.|......|X--x-.|....xx", lu=-3, lo=52, grid=2, fc=3200, growl=1, fx=[body("horn", .4)], rev={"hall": .2})
    tr = s.ch("Bwob", "boss", lu=-7, eq=[("hp", 400), ("pk", 3000, -3, .8)], fx=[body("violin", .4)], rev={"hall": .25}, jit=4)
    s.wob(tr, strings, P, step=.5, lo=71, hi=83, v=.75, gate=.9, a=.02, r=.08, voices=5, pat=(0, 1, 0, 1, 2, 1))
    sr = s.ch("Bsnare", "boss", lu=-12, chk=False, rev={"room": .3, "hall": .1}, jit=3)
    s.dr(sr, snare, "..x.x.|......|..x.x.|..xxxx", grid=2, f=185, dec=.12)
    return s


SONGS = [real, pop, ink, grid, star]
