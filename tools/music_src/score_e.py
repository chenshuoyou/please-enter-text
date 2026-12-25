# 谱子（五）：封面主界面 / 开场漫画。这两段只有平时层，没有 Boss 加强层
from zsong import *


def H(s, bar=4, **k):
    return mel(s, 0.5, bar, **k)


def title():
    """封面：扛着球棒慢慢走过来。拨弦低音踮着脚走，打响指，压着嗓子的吉他说一句、口哨接一句；
    每八小节抡一棒：全员停住——咣，碎玻璃落一地"""
    s = Song("title", 116, 16, swing=0.56, seed=231, key="E 小调（布鲁斯色彩）", name="封面主界面", rev={"room": dict(t60=.6), "plate": dict(t60=1.5)}, lufs_db=-17.5, tilt=-.6)
    s.has_boss = False
    P = s.pr = prog("Em | Em | C7 | B7 | Em | G | C7 | B7 | Am7 | Em | Am7 | Em | C^7 | G | F#m7b5 | B7")
    ba = s.ch("bass", lu=-2, eq=[("hp", 38)], fx=[body("cello", .4)], sat=1.3, rev={"room": .08}, jit=5)
    bl = H("""e2/2> r e2' g2/2' a2 bb2 | b2/2> r b2' a2/2' g2 e2 | c2/2> r c2' e2/2' g2 bb2 | b1/2> r b1' d#2/2' f#2 a2 | e2/2> r e2' g2/2' a2 bb2 | g2/2> r g2' f#2/2' d2 b1 | c2/2> r c2' e2/2' g2 bb2 | b1/2' b1/2' b1/2' r/2 |
        a1/2> r a1' c2/2' e2 g2 | e2/2> r e2' g2/2' a2 bb2 | a1/2> r a1' c2/2' e2 g2 | e2/2> r e2' b1/2' d2 e2 | c2/2> r c2' e2/2' g2 b2 | g2/2> r g2' d2/2' b1 d2 | f#2/2> r f#2' a2/2' c3 a2 | b1/2' d#2/2' f#2/2' r/2 |""")
    s.play(ba, upright, bl, gate=.95)
    s.play(ba, ebass, bl, gate=.8, gain=.35, bright=1500)
    tw = s.ch("twang", lu=-2, pan=-.12, eq=[("hp", 130), ("pk", 3000, -2.5, .8), ("lp", 5200)], fx=[body("guitar", .5)], rev={"plate": .2, "room": .12}, dly=(.75, .25, .12), jit=5)
    gt = lambda m, d, v, **k: eguitar(m, d, v, gain=2.6, tone=2600, vib=.2, scoop=.35, **k)
    a = H("""e4/2> b4 a4 b4 e5 d5 b4 | g4/2 a4 bb4' a4 g4 e4/2 | e4' g4' r bb4/2 g4 e4' r | d#4 f#4 a4 b4/3~ r/2 | e4/2> b4 a4 b4 e5 d5 b4 | d5/3 b4 g4/2 b4 d5 | e5' d5' r c5/2 bb4 g4' r | b4/2' b4/2' b4/2' r/2 |""")
    s.play(tw, gt, a, 0)
    s.play(tw, gt, a, 0, oct=-1, gain=.4)
    wh = s.ch("whistle", lu=-4, pan=.15, eq=[("lp", 4200)], rev={"plate": .3, "room": .1}, dly=(.75, .25, .12), jit=7)
    s.play(wh, whistle, H("""a4/3 c5~ b4/2 a4/2~ | g4/2 e4~ g4 b4/3~ r | a4/3* c5~ b4/2 a4/2~ | g4 e4 d4~ e4/3~ r/2 | e4/2 g4~ b4 d5/2~ b4/2~ | b4/3* a4~ g4/2~ d4/2~ | c5/2 a4 f#4 e4/2 c5/2 | d#5' f#5' a5' b5' r/4 |"""), 8, oct=1)
    s.play(tw, gt, H("""r/6 e4' g4' | r/6 bb4' a4' | r/6 e4' g4' | r/4 b4 a4 g4 e4 | r/6 g4' b4' | r/6 d5' b4' | r/8 | r/8 |"""), 8, gain=.7)
    og = s.ch("organ", lu=-10, pan=.35, eq=[("hp", 220), ("lp", 3800)], rev={"room": .25}, jit=5)
    s.comp(og, organ, P, "..x...x.........|..x...x...x.x...", 0, 7, 57, 69, 3, .6, .5, bars_=(8, 0, 8, 4, 0, 0, 0, 0, 0), perc=.5)
    s.comp(og, organ, P, "..x...x.........|..x...x...x.x...", 8, 7, 57, 69, 3, .65, .5, bars_=(8, 0, 8, 4, 0, 0, 0, 0, 0), perc=.5)
    bs = s.ch("bari", lu=-6, pan=.1, eq=[("hp", 90), ("pk", 3000, -3, .8)], fx=[body("horn", .5)], rev={"room": .3, "plate": .06}, jit=5)
    s.play(bs, brass, H("r/8 | r/5 e3+b3 r e3+b3' | r/8 | r/5 b2+a3 r b2+a3' | r/8 | r/5 g3+d4 r g3+d4' | r/8 | b2+b3/2' b2+b3/2' b2+b3/2' r/2 |"), 0, fc=2300, gate=.8, growl=1)
    s.play(bs, brass, H("a2+g3 r/7 | r/5 e3+b3 r e3+b3' | a2+g3 r/7 | r/5 e3+b3 r e3+b3' | c3+b3/4~ r/4 | b2+g3/4~ r/4 | a2+e3/4~ r/4 | b2+a3/2' b2+a3/2' b2+a3/2' r/2 |"), 8, fc=2300, gate=.85, growl=1)
    k = s.ch("kick", lu=-4, chk=False)
    s.dr(k, kick, "X.....x.X.......|X.....x.X..x....", 0, 16, kick=True, f0=52, dec=.2, drive=1.5)
    sn = s.ch("snap", lu=-8, pan=.05, chk=False, rev={"room": .35, "plate": .1}, jit=4)
    s.dr(sn, snap, "....X.......X...", 0, 16)
    s.dr(sn, clap, "....x.......x...", 8, 8, v=.55, dec=.08)
    h = s.ch("hat", lu=-18, pan=.28, chk=False, jit=4)
    s.dr(h, hat, "x.o.x.oxx.o.x.o.", 0, 16, dec=.035)
    s.dr(h, brush, "x...X...x...X...", 0, 16, v=.8)
    s.cut(["bass", "organ", "kick", "snap", "hat", "twang", "bari", "whistle"], [(31, 32), (63, 64)])
    pw = s.ch("power", lu=-9, eq=[("hp", 70), ("pk", 3000, -4, .8), ("lp", 4500)], rev={"room": .25}, jit=3)  # 压在底下的失真吉他，给一点咬合力
    s.comp(pw, lambda m, d, v, **k: eguitar(m, d, v, gain=9, tone=1900, fifth=True), P, "x-----x-........|x-----x-..x-....", 0, 16, 40, 52, 1, .8, .8)
    s.cut(["power"], [(31, 32), (63, 64)])
    hit_ = s.ch("smash", lu=-7, chk=False, rev={"room": .35, "plate": .15})
    for b, vv in ((31, .75), (63, 1.0)):  # 第四拍：抡棒——砸裂
        s.hit(hit_, slamhit(vv * .8, 62, .6), b)
        s.hit(hit_, block(vv * .9, 640, .04), b)
        for i in range(26):  # 碎玻璃
            t = s.sec(b) + .03 + s.rng.exponential(.16)
            hit_.put(t, grain(s.rng.uniform(.1, .4) * vv, s.rng.uniform(1900, 5200), s.rng.uniform(.03, .12), 40), 1, s.rng.uniform(-.8, .8))
    return s


def story():
    """开场漫画：翻旧画册。上发条的八音盒 → 钢片琴和拨奏加入 → 单簧管坏笑一下，翻回第一页"""
    s = Song("story", 112, 12, seed=242, key="C 大调", name="开场漫画", rev={"room": dict(t60=.7), "hall": dict(t60=1.6, bright=.5)}, lufs_db=-18.0, tilt=-.4)
    s.has_boss = False
    P = s.pr = prog("C | F | Em7 Am | G7 | C | F D7 | Dm7 G7 | C | Fm6 | C | D7 | G7")
    ln = """c5/2> g5 f5 g5 c6 b5 g5 | a5' r f5' c5' a4/2 r/2 | g5/2 e5 b5 c6' a5' e5' r | f5' d5' b4' d5' g4/2 r/2 | c5/2> g5 f5 g5 c6 b5 g5 | a5 c6 f6' r f#5 a5 d6' r | f5' a5' d6' r b5' g5' f5' r | e5' g5' c6' r c6/2 r/2 |"""
    mb = s.ch("mbox", lu=-2, pan=-.05, eq=[("hp", 220), ("lp", 8500)], rev={"room": .2, "hall": .18}, jit=5)
    s.play(mb, mbox, H(ln), 0)
    s.play(mb, mbox, H("c4 r g4 r e4 r g4 r | f4 r c5 r a4 r c5 r | e4 r b4 r a4 r c5 r | g4 r d5 r b4 r f4 r |"), 0, gain=.45)
    ce = s.ch("celesta", lu=-7, pan=.22, eq=[("hp", 260), ("lp", 5000)], rev={"room": .2, "hall": .18}, jit=6)
    s.play(ce, glock, H("""c5/2> g5 f5 g5 c6 b5 g5 | a5 c6 f6' r f#5 a5 d6' r | f5' a5' d6' r b5' g5' f5' r | e5' g5' c6' r c6/2 r/2 |"""), 4, gain=.6)
    s.play(ce, softbell, H("""r/2 ab5' r f5' r d5' r | r/2 g5' r e5' r c5' r | r/2 a5' r f#5' r c6' r | r/2 b5' r g5' r f5' r |"""), 8, t60=1.2)
    cl = s.ch("clar", lu=-3, pan=.05, eq=[("hp", 180), ("lp", 5000)], rev={"room": .3, "hall": .08}, jit=8)
    s.play(mb, mbox, H("r/4 ab5 f5 d5 r | r/4 g5 e5 c5 r | r/4 f#5 a5 c6 r | r/2 d5 g5 b5/2 g5 f5 |"), 8, gain=.8)
    s.play(cl, clarinet, H("""ab4/2 f4 d4 c4' d4' f4' r | g4/2 e4 c4 g3' c4' e4' r | f#4' a4' c5' a4' d5/2 c5' a4' | b4' r g4' r f4' d4' b3' r |"""), 8)
    pz = s.ch("pizz", lu=-6, pan=-.2, eq=[("hp", 70)], fx=[body("cello", .6)], rev={"room": .3}, jit=6)
    s.bass(pz, pizz, P, "R/1 5/1 3/1 5/1", 4, 4, unit=1, lo=40, hi=52)
    s.bass(pz, pizz, P, "R/1 5/1 8/1 5/1", 8, 4, unit=1, lo=40, hi=52)
    s.comp(pz, pizz, P, "....x.......x...", 4, 8, 57, 69, 3, .55, .5)
    tk = s.ch("tick", lu=-18, pan=.3, chk=False, rev={"room": .15}, jit=3)  # 发条与小木块
    s.dr(tk, grain_tick, "x.x.x.x.x.x.x.x.", 0, 12)
    s.dr(tk, block, "....x.......x..o", 4, 8, f=1150, dec=.018, v=1.2)
    br = s.ch("brush", lu=-15, pan=-.1, chk=False, rev={"room": .2}, jit=5)
    s.dr(br, brush, "x...X..ox...X...", 4, 8)
    s.dr(br, kick, "x.......x.......", 4, 8, f0=58, dec=.12, click=.05, v=.8)
    pg = s.ch("page", lu=-13, chk=False, rev={"room": .15}, jit=0)  # 翻页
    for b, pan in ((0, -.3), (16, .3), (32, -.3), (47.3, .2)):
        x = paper(.9, dur=.3)
        s.hit(pg, x, b - .25 if b else 47.75, pan=pan)
    return s


def grain_tick(v=1.0):
    return grain(v, 2600, .004, 2.0)


SONGS = [title, story]
