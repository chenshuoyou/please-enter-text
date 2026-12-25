# 谱子（四）：光之房间 / 晃眼街 / 建筑沙盘 / 潮漫街 / 终曲
from zsong import *


def H(s, bar=4, **k):
    return mel(s, 0.5, bar, **k)


def Q(s, bar=4, **k):
    return mel(s, 0.25, bar, **k)


def light():
    """光之房间：人声元音 + 软铃 + 空灵铺底，底下一直有心跳"""
    s = Song("light", 100, 28, seed=176, key="E 利底亚", name="光之房间", rev={"hall": dict(t60=3.4, bright=.55, pre=.03)}, lufs_db=-16.8)
    P = s.pr = prog("E^9|C#m9|A^9|B6|E^9|G#m7|A^9|B6 | C^9|G^9|D^9|A^9|C^9|G^9|F#m9|B7sus | E^9|C#m9|A^9|B6|E^9|G#m7|A^9|F#m9 | C^9|D^9|E^9|B7sus")
    vo = s.ch("voice", lu=-2, pan=.04, eq=[("hp", 240), ("pk", 2800, -2, .8)], rev={"hall": .4}, jit=10)
    fl = s.ch("glass", lu=-8, pan=.1, eq=[("lp", 5000)], rev={"hall": .4}, jit=6)  # 旋律同时用玻璃音色点一遍，起音才清楚
    ln = H("""r/2 g#4/2 b4/2 d#5/2~ | e5/6~ r/2 | r/2 c#5/2 e5/2 g#5/2~ | f#5/4~ d#5/4~ | e5/2 b4 a4 b4 e5 d#5 b4 | b4/3 d#5~ f#5/4~ | e5/3 c#5~ b4/2 a4/2~ | b4/6 r/2 |
        e5/3 d5~ b4/2 g4/2~ | b4/4 d5/2~ f#5/2~ | e5/3 f#5~ a5/4~ | g#5/4~ e5/2~ c#5/2~ | e5/2 g5/2~ b5/4~ | a5/2 f#5/2~ d5/4~ | c#5/3 e5~ g#5/2~ f#5/2~ | e5/4~ f#5/2~ r/2 |
        e5/2> b5~ a5~ b5 e6~ d#6~ b5~ | g#5/4~ e5/2~ d#5/2~ | c#5/2 e5/2~ g#5/2~ b5/2~ | f#5/6~ r/2 | g#5/3 f#5~ e5/2~ b4/2~ | d#5/3 f#5~ b5/4~ | a5/2~ g#5/2~ e5/2~ c#5/2~ | a4/4 c#5/2~ e5/2~ |
        g5/4~ e5/2~ b4/2~ | a5/4~ f#5/2~ d5/2~ | g#5/4~ e5/2~ b4/2~ | f#5/3~ e5~ b4/2~ r/2 |""")
    s.play(vo, voice, ln, gate=1.04, vow="u", to="a", a=.09, r=.35, voices=5, cents=10, slide_t=.05, vib=.16)
    s.play(fl, lambda m, d, v, **k: fm(m, d, v, 2.0, .8, .3, .05, d=.9, s=.05, r=.4), ln)
    be = s.ch("bell", lu=-5, pan=-.2, eq=[("hp", 300)], rev={"hall": .35}, dly=(.75, .45, .26), jit=6)
    s.play(be, softbell, H("""b5 r g#5 r e6/2 r/2 | r/2 d#6 r b5 r g#5 r | c#6 r b5 r e6/2 r/2 | r/2 d#6 r b5 r f#5 r | b5 r g#5 r e6/2 r/2 | r/2 d#6 r b5 r g#5 r | c#6 r b5 r e6/2 r/2 | r/2 f#6 r d#6 r b5 r |""") * 1, 0, t60=2.6)
    s.play(be, softbell, H("""b5 r g5 r e6/2 r/2 | r/2 d6 r b5 r g5 r | a5 r f#5 r c#6/2 r/2 | r/2 b5 r g#5 r e5 r | b5 r g5 r e6/2 r/2 | r/2 d6 r b5 r g5 r | c#6 r a5 r e6/2 r/2 | r/2 f#6 r e6 r b5 r |"""), 8, t60=2.6)
    s.play(be, softbell, H("""b5 r g#5 r e6/2 r/2 | r/2 d#6 r b5 r g#5 r | c#6 r b5 r e6/2 r/2 | r/2 d#6 r b5 r f#5 r | b5 r g#5 r e6/2 r/2 | r/2 d#6 r b5 r g#5 r | c#6 r b5 r e6/2 r/2 | r/2 c#6 r a5 r g#5 r | b5 r g5 r e6/2 r/2 | r/2 f#6 r d6 r a5 r | b5 r g#5 r e6/2 r/2 | r/2 f#6 r e6 r b5 r |"""), 16, t60=2.6)
    ar = s.ch("pulse", lu=-6, pan=.3, eq=[("hp", 260)], rev={"hall": .15}, dly=(.75, .35, .18), duck=.35, vj=.04)
    s.arp(ar, synpluck, P, [0, 2, 1, 3, 2, 4, 3, 1], 0, 28, .25, 59, 73, 4, .55, .8, shape=2, fc=2600, d=.16, acc=[1, .55, .75, .6], noroot=True)
    pd = s.ch("pad", lu=-7, eq=[("hp", 150)], fx=[lambda x: chorus(x, .22, .0035, .015, .6)], rev={"hall": .35}, duck=.3, width=1.35)
    s.comp(pd, pad, P, "x---------------", 0, 28, 54, 71, 4, .6, 1.08, fc=1700, voices=6, cents=12, a=.8, r=1.4)
    ch_ = s.ch("choir", lu=-10, eq=[("hp", 200)], rev={"hall": .45}, width=1.2)
    s.comp(ch_, voice, P, "x---------------", 8, 20, 57, 72, 3, .5, 1.05, vow="o", to="a", a=.7, r=1.0, noroot=True)
    ba = s.ch("bass", lu=-3, eq=[("hp", 32)], duck=.3, jit=3)
    s.bass(ba, subb, P, "R/1.5 R/.5' ./1 R/1 5/1 ./1 8/1' R/1'", 0, 8, unit=.5, lo=31, hi=43, h=.3)
    s.bass(ba, subb, P, "R/1.5 R/.5' ./1 R/1 5/1 ./1 8/1' R/1'", 8, 20, unit=.5, lo=31, hi=43, h=.35)
    k = s.ch("heart", lu=-3, chk=False)  # 心跳：咚—咚
    s.dr(k, kick, "X..x....X..x....", 0, 28, kick=True, f0=50, dec=.22, click=.12, f1=95, drive=1.6)
    cl = s.ch("snap", lu=-13, chk=False, rev={"hall": .4}, jit=4)
    s.dr(cl, snap, "....x.......x...", 0, 28)
    s.dr(cl, clap, "....x.......x...", 8, 20, v=.5, dec=.09)
    h = s.ch("tick", lu=-19, pan=.25, chk=False, jit=4)
    s.dr(h, shaker, "o.x.o.x.o.x.o.xo", 4, 24, f=7500, dec=.03)
    s.dr(h, hat, "..x...x...x...x.", 16, 12, dec=.06, v=.7)
    cr = s.ch("swell", lu=-16, chk=False, rev={"hall": .3})
    for b in (8, 16, 24):
        cr.put(s.sec(b * 4) - 2.4, revcym(1, 2.4))
    # Boss 加强层：光变硬了
    s.slam("X.....X...X.....|X..X..X...X.X...", f=48, rev={"hall": .14, "room": .1})
    s.riff(P, "R R ./1 R b/1 R ./1 R R ./1 R R 5/1 ./1 b/1 R", [(sbass, 31, 43, 1, dict(fc=1200, voices=2, cents=14, res=.35, d=.14)), (strings, 43, 55, .6, dict(a=.008, r=.05, low=True, voices=5))], sat=1.9, gate=.8)
    s.clus(P, voice, "X-----x-X-------|X-------........", lu=-2, lo=50, iv=(0, 6, 7, 12), vow="o", to="a", a=.03, r=.3, voices=6, vib=.1, rev={"hall": .3})
    be = s.ch("Bbell", "boss", lu=-7, pan=.15, eq=[("hp", 250), ("lp", 5000)], rev={"hall": .25}, jit=3)
    s.wob(be, softbell, P, lo=68, hi=80, v=.8, gate=1.0, t60=.5, pat=(0, 1, 0, 1, 2, 1, 0, 1), rest="xxxxxxxx....xxxx")
    s.wob(be, strings, P, lo=68, hi=80, v=.6, gate=.7, a=.01, r=.06, voices=4, rest="xxxxxxxx....xxxx")
    sn = s.ch("Bhit", "boss", lu=-9, chk=False, rev={"hall": .12, "room": .2})
    s.dr(sn, gated_snare, "....X.......X...", v=.9)
    return s


def op():
    """晃眼街：7/8 迷幻摇滚。地板是歪的：八步一循环的琶音压在十四步的小节上，永远在错位；
    背景一条谢泼德音，永远在往上爬却爬不到头"""
    s = Song("op", 132, 40, beats=3.5, seed=187, key="D 弗里吉亚属调式", name="晃眼街", rev={"plate": dict(t60=1.6), "room": dict(t60=.6)})
    A = "D5 | D5 | Eb^7 | D7 | D5 | D5 | Cm7 | D7 |"
    B = "Gm7 | Gm7 | Eb^7 | Eb^7 | Cm7 | Cm7 | D7 | D7b9 |"
    P = s.pr = prog(A + A + B + A + B, 3.5)
    m = lambda t: mel(t, .25, 3.5)
    st_ = s.ch("sitar", lu=-4, pan=-.15, eq=[("hp", 140), ("pk", 3000, -4, .7), ("lp", 5500)], fx=[body("guitar", .7)], rev={"room": .2, "plate": .1}, dly=(.75, .3, .14), jit=4)
    r1 = """d4/2> d5/2 r/2 a4/2 g4 a4 f#4/2 r/2 | d4/2> d5/2 eb5 d5 c5/2 r/2 bb4/2 r/2 | eb4/2> eb5/2 d5 bb4 g4/2 bb4 d5 eb5/2 d5 bb4 | a4/2> f#4/2 a4 c5 d5/2 eb5 d5 c5/2 a4/2 |"""
    r2 = """d4/2> d5/2 r/2 a4/2 g4 a4 f#4/2 r/2 | d5/2> a5/2 g5 a5 d6/2 c6 bb5 a5/4 | c5/2> eb5/2 g5 f5 eb5/2 d5 c5 bb4/2 c5 eb5 | d5/2> c5/2 a4 f#4 eb4/2 f#4 a4 d4/4 |"""
    s.play(st_, sitar, m(r1 + r2), 0, gate=1.2)
    s.play(st_, sitar, m(r1 + r2), 24, gate=1.2)
    og = s.ch("organ", lu=-3, pan=.15, eq=[("hp", 180), ("lp", 3600)], fx=[lambda x: phaser(x, .25, 350, 2000, 4, .3)], rev={"plate": .2}, jit=4)
    s.play(og, organ, m("""r/14 | r/8 a4 bb4 c5 d5 eb5 f#5 | g5/4* eb5/2 d5/4 bb4/4 | a4/2 c5/2 eb5/2 d5/6 r/2 | r/14 | r/8 d5 eb5 f#5 g5 a5 bb5 | c6/4* bb5/2 g5/4 eb5/4 | f#5/2 eb5/2 c5/2 d5/6 r/2 |"""), 8, bars_=(8, 8, 6, 2, 0, 0, 0, 0, 1), drive=2.2)
    fz = """g5/4> d5/2 bb4/4 d5/4 | g5/2 a5/2 bb5/2 a5/4 g5/4 | g5/4> eb5/2 d5/4 bb4/4 | d5/2 eb5/2 g5/2 bb4/6 r/2 | eb5/4> c5/2 g4/4 c5/4 | eb5/2 f5/2 g5/2 bb5/4 g5/4 | a5/4> f#5/2 d5/4 c5/4 | eb5/2 d5/2 c5/2 a4/2 f#4/2 eb4/4 |"""
    gt = s.ch("fuzz", lu=-2, pan=.05, eq=[("hp", 180), ("pk", 3000, -4, .8), ("lp", 5000)], fx=[lambda x: phaser(x, .4, 400, 2400, 4, .4)], rev={"plate": .22}, dly=(1.0, .3, .16), jit=4)
    s.play(gt, lambda mm, d, v, **k: eguitar(mm, d, v, gain=9, tone=2400, vib=.18, scoop=.4), m(fz), 16, gate=1.0)
    s.play(gt, lambda mm, d, v, **k: eguitar(mm, d, v, gain=9, tone=2400, vib=.18, scoop=.4), m(fz), 32, gate=1.0)
    s.play(og, organ, m(fz), 32, bars_=(8, 0, 8, 5, 0, 2, 0, 0, 0), drive=2.0, gain=.8, oct=0)
    # 错位琶音：8 步对 14 步
    ar = s.ch("dizzy", lu=-12, pan=.0, eq=[("hp", 280), ("lp", 3000)], rev={"plate": .2}, dly=(.5, .35, .2), vj=.03)
    s.arp(ar, synpluck, P, [0, None, 2, None, 4, 3, None, 1], 0, 40, .25, 62, 77, 3, .6, .7, shape=1, pw=.25, fc=2600, acc=[1, .5, .7, .5, .85, .5, .7, .5], panw=.7)
    # 谢泼德滑音：整首循环里刚好上升 4 个八度，绕回来严丝合缝
    sh = s.ch("shepard", lu=-7, chk=False, rev={"plate": .2}, width=1.4)
    t = np.arange(s.N) / s.N
    for c in range(2):
        for k in range(9):
            pos = (k + 4 * t + c * .02) % 9
            f = 36.7 * 2 ** pos
            ph = TAU * np.cumsum(f) / SR
            sh.buf[c] += np.sin(ph) * (0.5 - 0.5 * np.cos(TAU * pos / 9)) ** 1.5 * (1 + .25 * np.sin(TAU * round(s.N / SR * 3) * t + c))
    ba = s.ch("bass", lu=-3, eq=[("hp", 38)], sat=1.6, jit=3)
    s.bass(ba, ebass, P, "R/2 8/1' R/1 5/2 7/1 5/1 R/2 b/1 R/1 8/1 7/1", 0, 40, unit=.25, lo=33, hi=46, bright=2200)
    ry = s.ch("rhythm", lu=-7, pan=-.4, eq=[("hp", 200), ("lp", 4200)], fx=[lambda x: phaser(x, .3, 350, 1800, 4, .3)], rev={"room": .2}, jit=4)
    s.comp(ry, lambda mm, d, v, **k: eguitar(mm, d, v, gain=4, tone=2200), P, "..x...x...x.x.", 0, 40, 57, 70, 3, .7, .6, noroot=True)
    k = s.ch("kick", lu=-5, chk=False)
    s.dr(k, kick, "X...x...X...x.|X...x...X..x..", 0, 40, kick=True, f0=50, dec=.22, drive=1.8)
    sn = s.ch("snare", lu=-6, chk=False, rev={"room": .3, "plate": .06}, jit=2)
    s.dr(sn, snare, "..o.X..,..X..o|..o.X..,..X.oX", 0, 40, f=190, dec=.15)
    h = s.ch("ride", lu=-15, pan=.3, chk=False, jit=3)
    s.dr(h, hat, "x.xox.xox.xox.", 0, 16, dec=.04)
    s.dr(h, ride, "x.x.x.x.x.x.x.", 16, 8)
    s.dr(h, hat, "x.xox.xox.xox.", 24, 8, dec=.04)
    s.dr(h, ride, "x.x.x.x.x.x.x.", 32, 8)
    tb = s.ch("tamb", lu=-16, pan=-.3, chk=False, jit=4)
    s.dr(tb, tamb, "....x.....x...", 0, 40)
    s.dr(tb, bongo, "x..x..x.x..x.x", 8, 32, f=300, v=.8)
    cr = s.ch("cym", lu=-15, chk=False)
    s.hits(cr, crash, [b * 3.5 for b in (0, 16, 24, 32)], .9)
    # Boss 加强层：地板掀起来
    s.slam("X...X.....X...|X...X...X.X...", f=52, rev={"room": .2, "plate": .05})
    s.riff(P, "R/2 R/1' b/1 R/2 R/1' 7/1 R/2 t/1 5/1 b/2", [(lambda m, d, v, **k: eguitar(m, d, v, gain=12, tone=2000, fifth=True), 38, 50, 1, {}), (sbass, 26, 38, .9, dict(fc=900))], sat=1.6, gate=.85, eq=[("hp", 40), ("pk", 3000, -4, .8), ("lp", 5000)])
    s.clus(P, organ, "X-----X-......|X-----X-X-X-..", lu=-4, lo=55, iv=(0, 1, 6, 7), bars_=(8, 0, 8, 6, 0, 3, 0, 0, 0), drive=3.5, leslie=6.8, eq=[("hp", 160), ("lp", 3800)], rev={"plate": .15})
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3}, jit=2)
    s.dr(bs, snare, "....X.....X...|....X.....X.XX", f=195, dec=.14)
    hi = s.ch("Bspin", "boss", lu=-10, eq=[("hp", 280), ("lp", 4000)], fx=[lambda x: phaser(x, .8, 500, 2400, 6, .45)], rev={"plate": .2}, vj=.03)
    s.wob(hi, strings, P, lo=67, hi=79, v=.75, gate=.7, a=.01, r=.05, voices=4, pat=(0, 1, 2, 1, 0, 1), rest="xxxxxxxxxx....")
    return s


def model():
    """建筑沙盘：定格动画。木琴、拨奏、巴松、尺子、纸片，甲方每隔几小节就要改一次方案"""
    s = Song("model", 120, 32, swing=0.5, seed=198, key="F 大调", name="建筑沙盘", rev={"room": dict(t60=.65)})
    A = "F | D7 | Gm7 | C7 | F | Bb Bdim7 | F/C C7 | F |"
    A2 = "F | D7 | Gm7 | C7 | F | Bb Bdim7 | F/C C7 | F |"
    B = "Dm | A7 | Dm | G7 | Bb | F/A | G7 | C7 |"
    C = "Ab6 | Eb7 | Ab6 | C7 | F | D7 | G7 C7 | F |"
    P = s.pr = prog(A + A2 + B + C)
    pz = s.ch("pizz", lu=0, pan=-.08, eq=[("hp", 130)], fx=[body("cello", .6)], rev={"room": .3}, jit=5)
    s.play(pz, pizz, H("""c5' f5' r a5' g5 f5 c5/2' | d5' f#5' r a5' c6/2 a5' r | bb5 a5 g5 d5 bb4/2' r/2 | c5' e5' g5' r bb5/2 g5' r | c5' f5' r a5' g5 f5 c5/2' | d5 f5 bb5' r d5 f5 g#5' r | a5' r c6' a5 g5' e5 c5' r | f5' r c5' r f4/2 r/2 |"""), 0, oct=0)
    s.play(pz, pizz, H("""c5' f5' r a5' g5 f5 c5/2' | d5' f#5' r a5' c6/2 a5' r | bb5 a5 g5 d5 bb4/2' r/2 | c5' e5' g5' r bb5/2 g5' r | c5' f5' r a5' g5 f5 c5/2' | d5 f5 bb5' r d5 f5 g#5' r | a5' r c6' a5 g5' e5 c5' r | f5' r c5' r f4/2 r/2 |"""), 8, oct=-1)
    cx = s.ch("clar0", lu=-5, pan=.05, eq=[("hp", 180), ("lp", 4500)], rev={"room": .3}, jit=8)  # 单簧管从第 5 小节就把旋律唱出来
    s.play(cx, clarinet, H("""r/8 | r/8 | r/8 | r/8 | c5' f5' r a5' g5 f5 c5/2 | d5 f5 bb5/2 d5 f5 g#5/2 | a5/2 c6 a5 g5 e5 c5' r | f5' r c5' r f4/2 r/2 | c5' f5' r a5' g5 f5 c5/2 | d5' f#5' r a5' c6/2 a5' r | bb5 a5 g5 d5 bb4/2 r/2 | c5' e5' g5' r bb5/2 g5' r | c5' f5' r a5' g5 f5 c5/2 | d5 f5 bb5/2 d5 f5 g#5/2 | a5/2 c6 a5 g5 e5 c5' r | f5' r c5' r f4/2 r/2 |"""), 0)
    xy = s.ch("xylo", lu=-5, pan=.28, eq=[("hp", 250)], rev={"room": .3}, jit=4)
    s.play(xy, xylo, H("""r/6 c6' a5' | r/6 d6' c6' | r/6 g5' bb5' | r/6 e6' c6' | r/6 c6' a5' | r/8 | r/8 | r/3 c6' f6' r c6' r |"""), 0)
    s.play(xy, xylo, H("""f5/2> c6 bb5 c6 f6 e6 c6 | r/2 f#5' a5' c6/2 d6' r | g5/2> d6 c6 d6 g6 f6 d6 | r/2 e5' g5' bb5/2 c6' r | f5/2> c6 bb5 c6 f6 e6 c6 | bb5 d6 f6' r b5 d6 f6' r | c6' a5' f5' a5' bb5' g5' e5' g5' | f5' r a5' r f6/2> r/2 |"""), 8)
    bn = s.ch("bassoon", lu=-3, pan=.08, eq=[("hp", 90)], fx=[body("horn", .3)], rev={"room": .25}, jit=7)
    s.play(bn, bassoon, H("""d4/2' f4' a4' d5 c5 a4/2' | c#4/2' e4' g4' bb4 a4 g4/2' | f4/2' a4' d5' f5 e5 d5/2' | b3 d4 f4 g4 b4/2 g4/2' | bb3/2' d4' f4' bb4 a4 f4/2' | a3/2' c4' f4' a4 g4 f4/2' | g3 b3 d4 f4 g4/2 b4/2' | c4' e4' g4' bb4' c5/2 r/2 |"""), 16)
    cl = s.ch("clar", lu=-6, pan=-.25, eq=[("hp", 200)], rev={"room": .3}, jit=8)
    s.play(cl, clarinet, H("""r/4 a5 g5 f5 e5 | r/4 g5 f5 e5 c#5 | r/4 a5 g5 f5 d5 | r/4 f5 d5 b4/2' | r/4 f5 d5 bb4 d5 | r/4 c5 a4 f4 a4 | r/4 d5 b4 g4 b4 | r/6 e5' g5' |"""), 16)
    s.play(cl, clarinet, H("""eb5/3* c5 ab4/2 c5/2 | db5/3* bb4 g4/2 bb4/2 | c5 eb5 ab5 c6 bb5/2 ab5/2 | g5' r e5' r c5/2 r/2 | c5' f5' r a5' g5 f5 c5/2' | d5' f#5' r a5' c6/2 a5' r | b5 g5 d5 b4 bb5 g5 e5 c5 | f5' r a5' r c6/2> r/2 |"""), 24, gain=1.3)
    s.play(pz, pizz, H("""r/8 | r/8 | r/8 | r/8 | c5' f5' r a5' g5 f5 c5/2' | d5' f#5' r a5' c6/2 a5' r | b5 g5 d5 b4 bb5 g5 e5 c5 | f5' r a5' r f6/2> r/2 |"""), 24)
    mb = s.ch("marimba", lu=-11, pan=-.35, rev={"room": .25}, jit=4)
    s.comp(mb, marimba, P, "..x...x...x...x.", 0, 16, 57, 70, 3, .7, .6)
    s.comp(mb, marimba, P, "..x.x...x.x.x...", 16, 16, 57, 70, 3, .7, .6)
    ba = s.ch("bass", lu=-4, eq=[("hp", 42)], fx=[body("cello", .6)], rev={"room": .15}, jit=5)
    s.bass(ba, upright, P, "R/1' ./1 5/1' ./1", 0, 24, unit=.5, lo=33, hi=46, gate=.7)
    s.bass(ba, upright, P, "R/1 3/1 5/1 c/1", 24, 8, unit=.5 * 2, lo=33, hi=46, gate=.7)
    k = s.ch("kick", lu=-8, chk=False)
    s.dr(k, kick, "X.......X.......", 0, 32, kick=True, f0=62, dec=.12, click=.2)
    wd = s.ch("wood", lu=-14, pan=.2, chk=False, eq=[("lp", 5000)], rev={"room": .5}, jit=4)
    s.dr(wd, block, "....x.......x...", 0, 32, f=520, dec=.035)
    s.dr(wd, block, "x..o..x...o.x..o", 0, 32, f=980, dec=.022, v=.7)
    s.dr(wd, block, "..o...o..o....o.", 8, 24, f=1450, dec=.016, v=.6)
    pp = s.ch("paper", lu=-7, pan=-.3, chk=False, rev={"room": .25}, jit=6)
    s.dr(pp, paper, "....X..o....X.o.", 0, 32, dur=.16, f=2600)
    for b in (15.5, 31, 47.5, 63, 79.5, 95, 111.5, 127):  # 翻图纸：长长一声“哗——”
        s.hit(pp, paper(1.6, dur=.42, f=2200), b)
    s.dr(pp, shaker, "x.o.x.o.x.o.x.o.", 8, 24, dec=.025, v=.6)
    fx_ = s.ch("ruler", lu=-10, pan=.1, chk=False, rev={"room": .25})
    for b, f, u in ((30, 170, 1.7), (62, 200, 1.6), (94, 150, 2.0), (111, 260, .55), (126, 190, 1.8)):
        s.hit(fx_, ruler(1, f, u, .5), b)
    for b in (31.5, 63.5, 95, 95.25, 95.5):
        s.hit(fx_, snap(.8), b)
    # Boss 加强层：甲方来了，方案全部推翻
    s.slam("X.....X.........|X.....X.....X.X.", f=50)
    s.riff(P, "R/2' b/1' R/1' ./1 R/1' t/1' 5/1' R/2' b/1' R/1' ./1 5/1' t/1' b/1'", [(strings, 33, 45, 1, dict(a=.008, r=.05, low=True, voices=5)), (tuba, 33, 45, .8, {}), (piano, 33, 45, .6, dict(hard=.9))], sat=1.5, gate=.75, fx=[body("cello", .4)])
    s.clus(P, brass, "X--.....X.X.....|X-----------....", lu=-3, lo=52, fc=2700, growl=2, fx=[body("horn", .5)], rev={"room": .35})
    xb = s.ch("Bxylo", "boss", lu=-7, pan=.2, eq=[("hp", 200), ("lp", 5000)], rev={"room": .3}, jit=3)
    s.wob(xb, xylo, P, lo=64, hi=76, v=.85, gate=1.0, pat=(0, 1, 0, 1, 2, 1, 0, 1), rest="xxxxxxxx........")
    s.wob(xb, pizz, P, lo=57, hi=69, v=.85, gate=1.0, pat=(0, 1, 0, 1, 2, 1, 0, 1), rest="........xxxxxxxx")
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3}, jit=2)
    s.dr(bs, snare, "....X.......X...|....X.......X.xx", f=200, dec=.11)
    st2 = s.ch("Bstamp", "boss", lu=-8, chk=False, rev={"room": .35})  # 盖章：不通过
    for b in range(14, 128, 16):
        s.hit(st2, block(1, 210, .09) , b)
        s.hit(st2, paper(1, dur=.2), b + .5)
    return s


def comic():
    """潮漫街：boom-bap。低保真钢琴采样感、立式贝斯、铜管切片、刮碟"""
    s = Song("comic", 92, 24, swing=0.6, seed=209, key="G 小调", name="潮漫街", rev={"room": dict(t60=.5), "plate": dict(t60=1.1)})
    P = s.pr = prog("Gm9 | Cm9 | Eb^7 D7#9 | Gm9 | Gm9 | Cm9 | Am7b5 D7#9 | Gm9 | Eb^9 | Dm7 | Cm9 | F13 | Eb^9 | Dm7 | Am7b5 | D7#9 | Gm9 | Cm9 | Eb^7 D7#9 | Gm9 | Gm9 | Cm9 | Am7b5 D7#9 | Gm9")
    lofi = lambda x: wow(cfilter(x, [("hp", 160), ("lp", 4200, .8), ("pk", 900, 2, .8)]), 10, .45, 3)
    pn = s.ch("piano", lu=-5, pan=-.18, sat=1.4, fx=[body("piano", .4), lofi], rev={"room": .2}, jit=6)
    s.comp(pn, piano, P, "x--..x-...x-..x.|x--..x-...x.....", 0, 24, 57, 72, 4, .68, .9, noroot=True, strum=.008)
    fl = s.ch("hook", lu=-3, pan=.08, eq=[("hp", 230), ("lp", 6500)], rev={"plate": .2, "room": .1}, dly=(.75, .3, .16), jit=9)
    s.play(fl, flute, H("""g4/2> d5 c5 d5 g5 f5 d5 | eb5/3 d5 c5/2 g4/2 | bb4 d5 g5/2 f#5/2 a4 c5 | bb4/3 a4 g4/2 r/2 | g4/2> d5 c5 d5 g5 f5 d5 | g5/3 f5 eb5/2 c5/2 | c5 eb5 g5/2 f#5 eb5 c5 a4 | g4/5 r/3 |"""), 0, oct=0, vib=.25)
    bz = s.ch("brass", lu=-2, pan=.05, sat=1.6, eq=[("hp", 200), ("pk", 3000, -3, .8), ("lp", 6000)], fx=[body("horn", .5)], rev={"room": .3, "plate": .08}, jit=5)
    s.play(bz, brass, H("""g5' g5' r bb5/2 g5 d5' r | f5' f5' r a5/2 f5 d5' r | eb5' eb5' r g5/2 eb5 c5' r | c5 eb5 g5 a5/3> r/2 | g5' g5' r bb5/2 g5 d5' r | f5' f5' r a5/2 f5 d5' r | eb5 c5 a4 c5 eb5/2 g5/2 | f#5/2 c5 a4 f#4/2 r/2 |"""), 8, oct=0, fc=4200, gate=.62, growl=.6)
    s.play(bz, brass, [(b, [max(x for x in range(p[0] - 9, p[0] - 2) if x % 12 in chord_at(P, b + 32.01).pcs)], d, v * .85, f) for b, p, d, v, f in H("""g5' g5' r bb5/2 g5 d5' r | f5' f5' r a5/2 f5 d5' r | eb5' eb5' r g5/2 eb5 c5' r | c5 eb5 g5 a5/3> r/2 | g5' g5' r bb5/2 g5 d5' r | f5' f5' r a5/2 f5 d5' r | eb5 c5 a4 c5 eb5/2 g5/2 | f#5/2 c5 a4 f#4/2 r/2 |""")], 8, fc=3400, gate=.62, pan=-.3, growl=.6)
    s.play(fl, flute, H("""g5/2> d5 c5 d5 g5 bb5 a5 | g5/3 eb5 d5/2 c5/2 | bb4 d5 g5/2 f#5/2 eb5 c5 | bb4/3 a4 g4/2 r/2 | g5/2> d5 c5 d5 g5 bb5 d6 | c6/3 bb5 g5/2 eb5/2 | c5 eb5 g5/2 f#5 eb5 c5 a4 | g4/3 r d5' g5' r/2 |"""), 16, vib=.25)
    s.play(bz, brass, Q("r/12 g4+bb4+d5' r g4+bb4+d5' r | r/16 | r/8 f#4+c5+eb5/3> r/5 | r/16 | r/12 g4+bb4+d5' r g4+bb4+d5' r | r/16 | r/8 f#4+c5+eb5/3> r/5 | g4+bb4+d5' r/15 |"), 16, fc=4200, growl=.6)
    vb = s.ch("vibes", lu=-11, pan=.35, fx=[lofi], rev={"plate": .25}, jit=8)
    s.arp(vb, vibes, P, [0, None, 2, None, None, 3, None, 1], 8, 16, .25, 62, 77, 4, .5, 2.5, noroot=True)
    ba = s.ch("bass", lu=-3, eq=[("hp", 38)], fx=[body("cello", .4)], sat=1.3, jit=7)
    s.bass(ba, upright, P, "R/3 R/1 ./2 5/1 7/1 8/2 ./1 7/1 5/2 c/2", 0, 24, unit=.25, lo=31, hi=44, gate=.95)
    k = s.ch("kick", lu=-4, chk=False, jit=3)
    s.dr(k, kick, "X......xX.x.....|X..x...xX.x..o..", 0, 24, kick=True, f0=52, dec=.22, drive=2.2, click=.4)
    sn = s.ch("snare", lu=-5, chk=False, sat=1.5, eq=[("lp", 8000)], rev={"room": .28}, jit=5)
    s.dr(sn, snare, "....X..,.,..X...|....X..,.,..X..o", 0, 24, f=185, dec=.17, snap=1.1)
    h = s.ch("hat", lu=-16, pan=.22, eq=[("lp", 10500)], chk=False, jit=5)
    s.dr(h, hat, "x.x.x.xox.x.x.x.", 0, 24, dec=.04)
    s.dr(h, ohat, "................|..............x.", 0, 24, dec=.14)
    sc = s.ch("scratch", lu=-12, pan=-.12, chk=False, rev={"room": .2})
    u = s.spb / 4
    p1 = [(u, 0, .45), (u, .45, .1), (u, .1, .5), (u, .5, 0)]
    p2 = [(u * 2, 0, .7), (u, .7, .3), (u, .3, .75), (u * .66, .75, .2), (u * .66, .2, .7), (u * .68, .7, 0)]
    p3 = [(u * .66, 0, .35), (u * .66, .35, .05), (u * .68, .05, .4), (u * 2, .4, 0)]
    for b, p in ((15, p3), (30, p2), (62, p1), (94, p2)):  # 只留四处，每处手法不同
        s.hit(sc, scratch(p), b)
    cr = s.ch("dust", lu=-26, chk=False)
    for i in range(600):
        cr.put(s.rng.uniform(0, s.N / SR), grain(s.rng.uniform(.1, 1) ** 2, s.rng.uniform(1200, 4800), .003, 1.5), 1, s.rng.uniform(-1, 1))
    s.play(bz, brass, Q("r/12 g4+bb4+d5' r g4+bb4+d5' r | r/16 | r/8 f#4+c5+eb5/3> r/5 | r/16 | r/12 g4+bb4+d5' r g4+bb4+d5' r | r/16 | r/16 | r/16 |"), 0, fc=4200, growl=.6, gain=.8)
    # Boss 加强层：跨页大图
    s.slam("X..X..X...X..X..|X..X..X...X.X.X.", f=46)
    s.riff(P, "R/2' R/1' R/1' b/2' R/1' ./1 t/1' 5/1' R/1' R/1' ./1 b/1' 7/1' c/1'", [(sbass, 31, 43, 1, dict(fc=1300, voices=2, cents=16, res=.4)), (brass, 43, 55, .8, dict(fc=1800, growl=2)), (piano, 31, 43, .6, dict(hard=1))], sat=2.2, gate=.8)
    s.clus(P, brass, "X-X...........X-|X-X.......X-X-X-", lu=-1, lo=53, iv=(0, 4, 6, 10), fc=4000, growl=2.5, fx=[body("horn", .5)], rev={"room": .35, "plate": .06})
    # 更凶的一句铜管，专门和长笛顶嘴
    hb = s.ch("Bhook", "boss", lu=-3, pan=-.1, eq=[("hp", 180), ("pk", 3000, -3, .8)], fx=[body("horn", .5)], rev={"room": .3}, jit=4)
    for bar in range(0, 24, 4):
        for o, m, d in ((4.5, 67, .5), (5, 68, .5), (5.5, 67, .5), (6, 73, 1), (7.25, 70, .25), (7.5, 67, .5), (12.5, 67, .5), (13, 68, .5), (13.5, 67, .5), (14, 61, 1.5)):
            r = m
            s.play(hb, brass, [(bar * 4 + o, [r, r - 12], d, .95, "")], fc=3400, growl=2, gate=.8)
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3}, jit=3)
    s.dr(bs, snare, "....X.......X...|....X.......X.xx", f=200, dec=.13)
    s.dr(bs, clap, "....X.......X...")
    return s


def finale():
    """终曲：这些画都是她自己画的，最后一张画得最厉害。
    玩具钢琴先孤零零弹出蜡笔童话的动机，随后每种画风轮流把同一句话说一遍，最后全员齐奏"""
    s = Song("finale", 138, 40, seed=220, key="C 小调 → C 大调", name="终曲", rev={"hall": dict(t60=2.4, bright=.45)}, lufs_db=-16.2)
    A = "Cm | Cm | Ab^7 | Ab^7 | Fm7 | Fm7 | G7sus | G7 |"
    B = "Cm | Eb | Ab | Bb | Cm | Fm | Dm7b5 | G7 |"
    C = "Fm7 | Bb7 | Eb^7 | Ab^7 | Dm7b5 | G7 | Cm | Cm/Bb |"
    D = "Ab | Bb | C | Am7 | Dm7 | G7 | C | G7 |"
    E_ = "Cm | Eb | Ab | Bb | Fm | G7 | Ab Bb | G7 |"
    P = s.pr = prog(A + B + C + E_ + D)
    T = triads(P)
    th = "c5/2> g5 f5 g5 c6 bb5 g5 |"
    ty = s.ch("toy", lu=-3, pan=-.05, eq=[("hp", 200)], fx=[body("toy", .5)], rev={"room": .15, "hall": .2}, jit=6)
    s.play(ty, toyp, H("c5/2 g5/2 f5 g5/3 | c6/2 bb5/3 r g5/2 | ab5/2 eb5/2 d5 eb5/3 | g5/4 r/4 | ab5/2 c6 ab5 g5/2 f5/2 | ab5/3 g5 f5/2 c5/2 | d5/2 f5 g5 c6/2 d6/2 | b5/4 g5/2 r/2 |"), 0)
    vl = s.ch("violins", lu=-3, pan=-.08, eq=[("hp", 200), ("pk", 3200, -3, .8)], fx=[body("violin", .6)], rev={"hall": .25}, jit=7)
    main = H(th + "bb5/3 g5 eb5/2 g5/2 | ab5/2 eb5 ab5 c6/2 eb6/2 | d6/3 c6 bb5/2 f5/2 | c5/2> g5 f5 g5 c6 eb6 d6 | c6/3 ab5 f5/2 ab5/2 | f5 ab5 c6 d6/3 c6/2 | b5/2 d6/2 g5/2 r/2 |")
    s.play(vl, strings, main, 8, gate=1.0, vib=.2, voices=6)
    s.play(vl, strings, main, 8, gate=1.0, vib=.2, voices=5, oct=-1, gain=.8)
    # C 段：各张画轮流应答——三味线、小号、芯片、西塔
    so = s.ch("solos", lu=-3, pan=.06, eq=[("hp", 200), ("pk", 3000, -2.5, .8)], rev={"hall": .15, "room": .15}, jit=4)
    s.play(so, shami, Q("f4> r f4 g4 ab4 r c5 r ab4 g4 f4 r eb4 f4 ab4 r |"), 16, gain=1.3)
    s.play(so, pipa, Q("bb4 d5 f5 d5 ab5 f5 d5 f5 bb5/2 ab5 f5 d5 f5 bb4 r |"), 17, gain=1.6)
    s.play(so, mute_tpt, H("g5/3 bb5 d6/2 bb5/2 | c6 bb5 ab5 g5 eb5/2 c5/2 |"), 18)
    s.play(so, chip, Q("d5/2 f5/2 ab5/2 c6/2 d6/2 c6 ab5 f5/2 d5/2 | "), 20, gain=.8)
    s.play(so, marimba, Q("g4 b4 d5 f5 g5 f5 d5 b4 g4 b4 d5 f5 g5/2 r/2 |"), 21, gain=1.6)
    s.play(so, sitar, Q("c5/2> g5 f5 g5/2 eb5 d5 c5/2 bb4 c5 eb5 g5 c5 r | c6/2> bb5 g5 f5/2 eb5 d5 bb4/2 c5 d5 f5 g5 bb5 r |"), 22, gain=1.0)
    br = s.ch("brass", lu=-3, pan=.05, eq=[("hp", 180), ("pk", 3100, -3.5, .8)], fx=[body("horn", .5)], rev={"hall": .18, "room": .15}, jit=5)
    e = H(th + "bb5/3 g5 eb5/2 g5/2 | ab5/2 eb5 ab5 c6/2 eb6/2 | d6/3 c6 bb5/2 f5/2 | ab5/2 c6 ab5 f5/2 c5/2 | d5/2 g5 b5 d6/2 b5/2 | c6/2 eb6/2 d6/2 f6/2 | g5/2' g5/2' b5/2' d6/2' |")
    s.play(br, brass, e, 24, fc=3200, gate=.9)
    s.play(br, brass, [(b, [max(x for x in range(p[0] - 9, p[0] - 2) if x % 12 in chord_at(P, b + 96.01).pcs)], d, v * .85, f) for b, p, d, v, f in e], 24, fc=2700, gate=.9, pan=-.3)
    s.play(vl, strings, e, 24, gate=1.0, vib=.2, voices=6, gain=.8)
    # D 段：转到大调，蜡笔童话原样回来
    d = H("c6/3 ab5 eb5/2 ab5/2 | d6/3 bb5 f5/2 bb5/2 | c5/2> g5/2 f5 g5/3 | c6/2 b5/3 g5 a5/2 | a5/2 f5/2 e5 d5/3 | b5/2 a5 g5/3 d5/2 | c5/2 g5 f5 g5 c6 b5 g5 | f5' g5' b5' d6' g5/2 r/2 |")
    s.play(vl, strings, d, 32, gate=1.0, vib=.2, voices=6)
    s.play(ty, toyp, d, 32, gain=.9)
    rc = s.ch("recorder", lu=-7, pan=.2, eq=[("hp", 250)], rev={"hall": .25}, jit=8)
    s.play(rc, recorder, d, 32)
    sc = s.ch("scratch", lu=-8, pan=-.12, chk=False, rev={"room": .2})  # 潮漫街也来插一嘴
    u = s.spb / 4
    s.hit(sc, scratch([(u, 0, .45), (u, .45, .1), (u, .1, .5), (u, .5, 0)]), 70)
    ar = s.ch("arp", lu=-14, pan=.35, eq=[("hp", 250)], rev={"hall": .15}, dly=(.75, .3, .12), vj=.04)
    s.arp(ar, harp, P, [0, 1, 2, 3, 4, 3, 2, 1], 0, 40, .25, 58, 72, 4, .6, 1.5, acc=[1, .6, .75, .6])
    pd = s.ch("pad", lu=-10, eq=[("hp", 160), ("lp", 4000)], fx=[body("violin", .4)], rev={"hall": .25})
    s.comp(pd, strings, P, "x---------------", 0, 40, 55, 70, 4, .55, 1.0, a=.25, r=.4, voices=5)
    ba = s.ch("bass", lu=-4, eq=[("hp", 38)], sat=1.3, jit=3)
    s.bass(ba, ebass, P, "R R R 8 R R 5 R", 0, 8, unit=.5, lo=33, hi=45, gate=.7)
    s.bass(ba, ebass, P, "R/1.5 R/.5 8/1 R/1 5/1 R/1 8/1 c/1", 8, 32, unit=.5, lo=33, hi=45)
    k = s.ch("kick", lu=-3, chk=False)
    s.dr(k, kick, "X..x..x.X..x....", 0, 8, kick=True, f0=50, dec=.22, drive=1.6)
    tk0 = s.ch("taiko0", lu=-7, chk=False, rev={"hall": .12, "room": .1})  # 循环回到开头也不能掉气：玩具钢琴底下一直有鼓
    s.dr(tk0, taiko, "X..x..x.X.x.x...|X..x..x.X.x.x.xx", 0, 8, f=66, dec=.35)
    s.dr(k, kick, "X..x..x.X..x....", 8, 24, kick=True, f0=50, dec=.22, drive=1.8)
    s.dr(k, kick, "X...X...X...X...", 32, 8, kick=True, f0=50, dec=.22, drive=1.8)
    sn = s.ch("snare", lu=-4, chk=False, rev={"room": .25, "hall": .06}, jit=2)
    s.dr(sn, snare, "............x.xx", 7, 1, f=195, dec=.13)
    s.dr(sn, snare, "....X..o.o..X...", 8, 31, f=195, dec=.14)
    s.dr(sn, snare, "x.x.x.x.xxxxXXXX", 39, 1, f=195, dec=.13)
    h = s.ch("hat", lu=-16, pan=.25, chk=False, jit=3)
    s.dr(h, hat, "x.o.x.o.x.o.x.o.", 0, 40)
    cr = s.ch("cym", lu=-14, chk=False, rev={"hall": .15})
    s.hits(cr, crash, [32, 64, 96, 128, 136], .9)
    cr.put(s.sec(32) - 2.0, revcym(1, 2.0))
    # Boss 加强层：她画得最厉害的那张
    s.slam("X..X....X..X....|X..X....X..X..X.", f=52, rev={"hall": .1, "room": .15})
    s.riff(P, "R R b/1 R R R 8 ./1 R R b/1 R t/1 R 5/1 b/1", [(lambda m, d, v, **k: eguitar(m, d, v, gain=13, tone=2100, fifth=True), 36, 48, 1, {}), (strings, 36, 48, .7, dict(a=.008, r=.05, low=True, voices=5)), (sbass, 28, 40, .8, dict(fc=1100))], sat=1.8, gate=.75, eq=[("hp", 36), ("pk", 3000, -4, .8), ("lp", 5500)])
    s.clus(P, voice, "X-------X---X---|X-------........", lu=-2, lo=55, iv=(0, 3, 6, 12), vow="o", to="a", a=.03, r=.25, voices=6, vib=.12, rev={"hall": .3})
    # 铜管的反调：把画家动机倒过来唱
    ho = s.ch("Bhorn", "boss", lu=-1, pan=.05, eq=[("hp", 140), ("pk", 3000, -3, .8)], fx=[body("horn", .5)], rev={"hall": .18, "room": .1}, jit=4)
    for bar in range(0, 40, 4):
        for o, m, d in ((0, 60, 1), (1, 53, .5), (1.5, 55, .5), (2, 53, .5), (2.5, 48, .5), (3, 50, .5), (3.5, 53, .5), (8, 60, 1), (9, 61, .5), (9.5, 60, .5), (10, 55, 1), (11, 54, 1), (12, 48, 2.5)):
            s.play(ho, brass, [(bar * 4 + o, [m, m - 12], d, .95, "")], fc=3000, growl=1.5, gate=.92)
    sn = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3}, jit=2)
    s.dr(sn, snare, "....X.......X...|....X.......X.xx", f=185, dec=.15)
    return s


SONGS = [light, op, model, comic, finale]
