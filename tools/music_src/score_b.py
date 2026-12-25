# 谱子（二）：莲池花园 / 浮世町 / 黑白旧档案 / 黑板算式 / 蜡笔童话
from zsong import *


def M(s, unit=0.25, bar=4, **k):
    return mel(s, unit, bar, **k)


def H(s, bar=4, **k):
    return mel(s, 0.5, bar, **k)


def monet():
    """莲池花园：印象派钢琴 + 竖琴。A 段平行九和弦，B 段整段全音阶（水面晃起来），C 段回到明处"""
    s = Song("monet", 96, 24, seed=66, key="降 D 大调 / 全音阶", name="莲池花园", rev={"hall": dict(t60=2.5, bright=.45)})
    A = "Db^9 | Eb9 | Gb^9 | Ab9sus | Fm9 | Bbm9 | Gb^9 | Ab9sus |"
    B = "Eb9#5 | F9#5 | Eb9#5 | Db9#5 | B9#5 | Db9#5 | A9#5 | Ab9sus |"
    C = "Gb^9 | Db^9 | Gb^9 | Fm9 | Ebm9 | Db^9 | Gb^9 | Ab9sus |"
    P = s.pr = prog(A + B + C)
    fl = s.ch("flute", lu=-4, pan=.12, eq=[("hp", 220), ("lp", 4000)], rev={"hall": .3}, jit=9)
    pn = s.ch("piano", lu=-1, pan=-.1, eq=[("hp", 90), ("lp", 5200)], fx=[body("piano", .5)], rev={"room": .1, "hall": .34}, jit=8)
    ma = H("""r/2 ab5/3 f5 eb5 f5 | g5/3 f5 eb5/2 db5/2 | bb4 db5 f5 ab5/3 f5/2 | gb5/2 eb5 db5/3 r/2 | c5 eb5 g5/3 ab5 g5/2 | f5/3 db5 c5/2 f5/2 | db5 f5 bb5/4 ab5 f5 | eb5/6 r/2 |""")
    s.play(pn, piano, ma, 0, gate=1.8, tone=.7)
    s.play(pn, piano, ma, 0, gate=1.8, tone=.7, oct=-1, gain=.5)
    s.play(fl, flute, [x for x in ma if 8 <= x[0] < 16 or 24 <= x[0] < 32], 0, vib=.18)
    # B 段：钢琴用八度唱全音阶
    mb = H("""f5 g5 a5/2 b5/2 a5 g5 | g5 a5 b5/2 db6/2 b5 a5 | a5/3 g5 f5/2 db5/2 | eb5/4 f5 g5 a5 b5 | db6/3 b5 a5/2 g5/2 | a5/2 g5/2 f5 eb5 db5/2 | b4 db5 eb5 f5 g5 a5 b5/2 | bb5/4 ab5/2 r/2 |""")
    s.play(pn, piano, mb, 8, gate=1.7, tone=.7)
    s.play(fl, flute, [x for x in mb if x[0] < 16], 8, vib=.18, gain=.8)  # 长笛领着钢琴走进来，接口才不硬
    s.play(pn, piano, mb, 8, gate=1.7, oct=-1, gain=.6, tone=.7)
    mc = H("""bb5/3 ab5 f5/2 db5/2 | db5/2 ab5 gb5 ab5 db6 c6 ab5 | bb5/4 f5 gb5 ab5 bb5 | c6/3 ab5 g5/2 eb5/2 | gb5/3 f5 db5/2 bb4/2 | c5 eb5 ab5/4 f5/2 | db5 f5 ab5 db6/3 bb5/2 | gb5/2 eb5/2 ab4/2 r/2 |""")
    s.play(fl, flute, [x for x in mc if x[0] % 16 < 12], 16, vib=.2)
    s.play(pn, piano, mc, 16, gate=1.8, gain=.7, tone=.7)
    # 左手平行和弦（planing）
    pc = s.ch("chords", lu=-9, pan=-.22, eq=[("hp", 110)], fx=[body("piano", .5)], rev={"hall": .2}, jit=9)
    s.comp(pc, piano, P, "x-----x---x-----", 0, 8, 53, 68, 4, .5, 1.1, noroot=True, strum=.014)
    s.comp(pc, piano, P, "x---x-----x-x---", 8, 8, 53, 70, 4, .55, 1.1, noroot=True, strum=.01)
    s.comp(pc, piano, P, "x-----x---x-----", 16, 8, 53, 68, 4, .5, 1.1, noroot=True, strum=.014)
    # 竖琴水波：一浪上一浪下
    hp = s.ch("harp", lu=-5, pan=.3, eq=[("hp", 130)], fx=[body("guitar", .4)], rev={"hall": .28}, dly=(.75, .25, .12), jit=5)
    wave_ = [0, 1, 2, 3, 4, 5, 6, 7, 8, 7, 6, 5, 4, 3, 2, 1]
    s.arp(hp, harp, P, wave_, 0, 24, .25, 49, 63, 5, .6, 2.2, acc=[1, .55, .65, .6, .8, .55, .65, .6, .9, .55, .65, .6, .75, .5, .6, .55], panw=.25)
    ce = s.ch("celesta", lu=-12, pan=-.38, rev={"hall": .4}, dly=(.75, .4, .3), jit=6)
    s.arp(ce, glock, P, [7, None, None, 6, None, None, 5, None, None, 8, None, None, None, 6, None, None], 0, 24, .25, 61, 75, 4, .4, 1.5, noroot=True)
    st_ = s.ch("strings", lu=-12, eq=[("hp", 150), ("lp", 4200)], fx=[body("violin", .4)], rev={"hall": .3})
    s.comp(st_, strings, P, "x---------------", 0, 24, 56, 72, 4, .5, 1.02, a=.4, r=.5, voices=5, noroot=True)
    ba = s.ch("bass", lu=-6, eq=[("hp", 40)], fx=[body("cello", .5)], rev={"room": .12}, jit=5)
    s.bass(ba, upright, P, "R/1.5 R/.5' 5/1 8/1 ./1 R/1 5/1 8/1", 0, 24, unit=.5, lo=33, hi=47, gate=1.0, v=.75)
    k = s.ch("kick", lu=-7, chk=False)
    s.dr(k, kick, "X.....x.X..x....", 0, 24, kick=True, f0=50, dec=.2, click=.12)
    sh = s.ch("shaker", lu=-20, pan=.3, chk=False, jit=5)
    s.dr(sh, shaker, "o.x.o.x.o.x.o.xo", 0, 24, f=6500, dec=.04)
    s.dr(sh, brush, "....x.......x...", 0, 24, v=.8)
    wt = s.ch("water", lu=-20, chk=False, width=1.4)  # 水面：两条错开的慢浪
    t = np.arange(s.N) / s.N
    for c in range(2):
        e = (.5 + .5 * np.sin(TAU * 6 * t + c * 1.7)) ** 2
        wt.buf[c] += filt(np.tile(noise(s.N // 2 + 1), 2)[:s.N], 350 + 1500 * e, 1.2, "bp") * (.15 + e)
    # 水滴：音高都落在当前和弦里
    dp = s.ch("drops", lu=-15, chk=False, rev={"hall": .45}, dly=(.5, .3, .25))
    for i in range(24 * 8):
        if s.rng.random() < .4:
            c = chord_at(P, i * .5 + .01)
            q = 72 + (c.pcs[int(s.rng.integers(len(c.pcs)))] - 72) % 12 + 12 * int(s.rng.integers(2))
            s.hit(dp, drop(.7, float(mf(q)), .25, .05), i * .5 + .25 * int(s.rng.integers(2)), pan=s.rng.uniform(-.8, .8))
    # Boss 加强层：水底下有东西
    s.slam("X.....X...x.....|X.....X.X...X.x.", f=48, rev={"hall": .14, "room": .1})
    tk = s.ch("Btimp", "boss", lu=-5, chk=False, rev={"hall": .12, "room": .1})
    for b, d, c in P:
        r = 36 + (c.bass - 36) % 12
        for o, v in ((1, .5), (1.25, .6), (1.5, .8), (3, .5), (3.25, .6), (3.5, .8)):
            s.hit(tk, timp(r, 1, v), b + o)
    s.riff(P, "R R ./1 R b/1 R ./1 R R R ./1 R t/1 5/1 b/1 R", [(strings, 37, 49, 1, dict(a=.01, r=.05, voices=5, low=True)), (piano, 37, 49, .7, dict(hard=.5)), (sbass, 26, 38, .5, dict(fc=600))], sat=1.3, fx=[body("cello", .5)], rev={"room": .15, "hall": .08}, gate=.65)
    s.clus(P, brass, "X-------........|....X-----......", lu=-5, lo=50, fc=1900, a=.05, fx=[body("horn", .4)], rev={"hall": .25})
    tr = s.ch("Bwob", "boss", lu=-8, eq=[("hp", 350), ("lp", 5000)], fx=[body("violin", .4)], rev={"hall": .25}, jit=4)
    s.wob(tr, strings, P, step=.25, lo=68, hi=80, v=.7, gate=.8, a=.015, r=.06, voices=4, rest="xxxxxxxxxxxxxx..")
    return s


def ukiyo():
    """浮世町：三味线快拨 + 太鼓祭典节奏 + 尺八长音，都节音阶（D Eb G A Bb）"""
    s = Song("ukiyo", 116, 32, seed=77, key="D 都节音阶", name="浮世町", rev={"hall": dict(t60=1.9, bright=.45)})
    A = "D5 | D5 | Eb^7 | D5 | Gm | Eb^7 | Gm/Bb | D5 |"
    B = "Gm | Eb^7 | D5 | D5 | Gm/Bb | Gm | Eb^7 | D5 |"
    C = "D5 | D5 | Eb^7 | D5 | Gm | Eb^7 | Gm/Bb | D5 |"
    P = s.pr = prog(A + A + B + C)
    sm = s.ch("shami", lu=-3, pan=-.22, eq=[("hp", 170), ("pk", 3000, -3, .8)], fx=[body("skin", .8)], rev={"room": .25, "hall": .06}, jit=4)
    rD1 = "d4> r d4 eb4 d4 r a3 r d4 r g4 a4 g4 eb4 d4 r |"
    rD2 = "a3> r a3 bb3 a3 r d4 r eb4 d4 r a3 g3 a3 d4 r |"
    rE = "eb4> r eb4 g4 eb4 r bb3 r eb4 r g4 bb4 g4 eb4 d4 r |"
    rG = "g4> r g4 a4 g4 r d4 r g4 r bb4 a4 g4 eb4 d4 r |"
    rB = "bb3> r bb3 d4 bb3 r g3 r bb3 r d4 eb4 d4 bb3 a3 r |"
    ra = rD1 + rD2 + rE + rD2 + rG + rE + rB + rD2
    s.play(sm, shami, M(ra + ra), 0, gate=1.1)
    # B 段：三味线把旋律接过去
    s.play(sm, shami, M("""d5/2> d5 r bb4 a4 g4 a4 bb4/2 r a4 g4 r a4 r | g4/2 eb4 g4 bb4 r g4 r bb4 a4 g4 eb4 d4 r eb4 r | d4/2> d4 r a4 g4 eb4 d4 a3/2 r d4 eb4 g4 a4 r | a4/2* g4 a4 d4 r d4 r d4 eb4 d4 a3 d4 r/3 |
        bb4/2> bb4 r d5 bb4 a4 g4 bb4/2 r a4 g4 eb4 d4 r | g4/2 a4 r bb4 a4 g4 a4 g4/2 r d4 g4 a4 bb4 r | eb5/2> d5 r bb4 a4 g4 a4 bb4/2 r g4 eb4 g4 bb4 r | a4/2* g4 eb4 d4 r a3 r d4/2 r d4 d4/2 r/2 |"""), 16, gate=1.1)
    s.play(sm, shami, M(ra), 24, gate=1.1)
    s.play(sm, shami, M(ra), 24, gate=.9, oct=1, gain=.35)
    sk = s.ch("shaku", lu=-3, pan=.12, eq=[("hp", 230), ("lp", 4200)], rev={"hall": .32}, jit=12)
    s.play(sk, shaku, H("""r/8 | r/8 | r/2 g5/4~ eb5 d5 | d5/3~ a4/3 r/2 | r/2 bb4 d5 g5/4~ | a5 g5 eb5/2~ d5/2 bb4/2 | d5/2 eb5 d5 bb4/2 a4/2~ | a4/2 d5/4* r/2 |
        a5/4*> g5~ eb5 d5/2~ | eb5/2 d5 a4/3~ r/2 | bb5/3> a5~ g5/2 eb5/2~ | d5/2 eb5 g5 a5/4~ | bb5/2 a5 g5 d6/4~ | eb6/2~ d6 bb5 g5/2~ eb5/2 | g5 a5 bb5 a5 g5 eb5 d5 bb4 | d5/5* r/3 |"""), gate=1.0)
    s.play(sk, shaku, H("""d5/2> a5 g5 a5 d6 bb5 a5~ | g5/2 eb5 d5/3~ r/2 | eb5/2> bb5 a5 bb5 eb6 d6 bb5~ | a5/6* r/2 | g5 bb5 d6/2~ eb6/2 d6 bb5 | a5 bb5 g5 eb5 d5/2~ g5/2 | bb4 d5 eb5 g5 a5 bb5 d6/2~ | d6/2 a5/2~ d5/2~ r/2 |"""), 24, gate=1.0)
    fu = s.ch("fue", lu=-1, pan=.1, eq=[("hp", 300), ("lp", 5500)], rev={"hall": .25}, jit=7)  # 祭典笛
    s.play(fu, lambda m, d, v, **k: flute(m, d, v, amps=(1, .55, .3, .12, .05), breath=.3, chiff=.9, vib=.3, vr=6.2, a=.02, **k), H("""d6/2 bb5 a5 g5/2 a5 bb5 | a5 g5 eb5 g5 bb5/4 | a5/2 g5 eb5 d5/2 eb5 g5 | a5/2 d5/2 a5/4* | bb5 d6 bb5 a5 g5/2 d5/2 | g5 a5 bb5 d6 g5/4* | eb6/2 d6 bb5 a5 g5 eb5/2 | d5/2 a4/2 d5/4* |"""), 16, grace=2)
    kt = s.ch("koto", lu=-9, pan=.36, eq=[("hp", 150)], fx=[body("guitar", .6)], rev={"hall": .25}, jit=5)
    sc = [62, 63, 67, 69, 70, 74, 75, 79, 81, 82, 86]
    for bar in range(32):  # 每两小节一串扫弦或八分分解
        c = chord_at(P, bar * 4 + .01)
        if bar % 4 == 3:
            for i, q in enumerate(sc[::-1]):
                s.play(kt, koto, [(bar * 4 + 2 + i * .125, [q], .5, .75 - i * .03, "")], gate=2)
        elif bar >= 8:
            sq = [q for q in range(60, 84) if q % 12 in c.pcs]
            for i, j in enumerate([0, 2, 1, 3, 2, 4, 3, 1]):
                s.play(kt, koto, [(bar * 4 + i * .5, [sq[j % len(sq)]], .5, .6 if i % 2 else .75, "")], gate=2)
    ba = s.ch("bass", lu=-6, eq=[("hp", 40)], fx=[body("qin", .5)], rev={"room": .15}, jit=4)
    s.bass(ba, upright, P, "R/1.5 R/.5 ./1 R/1 5/1.5 R/.5 8/1 5/1", 0, 32, unit=.5, lo=33, hi=46, gate=1.0)
    pd = s.ch("pad", lu=-15, eq=[("hp", 200), ("lp", 2600)], rev={"hall": .3})
    s.comp(pd, strings, P, "x---------------", 8, 24, 55, 70, 3, .5, 1.0, a=.4, r=.5, voices=4)
    tk = s.ch("taiko", lu=-6, chk=False, rev={"hall": .14, "room": .12}, jit=4)
    s.dr(tk, taiko, "X.....x.X..x..x.", 0, 16, f=70, dec=.42, kick=True)
    s.dr(tk, taiko, "X..xx.x.X..xx.xx", 16, 8, f=70, dec=.38, kick=True)
    s.dr(tk, taiko, "X.....x.X..x..xx", 24, 8, f=70, dec=.42, kick=True)
    sh = s.ch("shime", lu=-11, pan=-.35, chk=False, rev={"room": .25}, jit=3)
    s.dr(sh, shime, "x..ox..ox..ox.oo", 0, 16, f=345)
    s.dr(sh, shime, "x.oxx.oxx.oxx.ox", 16, 16, f=345)
    ts = s.ch("tsuzumi", lu=-10, pan=.4, chk=False, rev={"hall": .25}, jit=6)
    s.dr(ts, tsuzumi, "....X.......x...|....X.....x.X...", 0, 32, f=230)
    hy = s.ch("clapper", lu=-12, pan=.1, chk=False, rev={"hall": .4})
    s.hits(hy, block, [0, 62, 62.5, 63, 63.25, 63.5, 63.75, 64, 96], .8, f=1250, dec=.03)
    s.dr(hy, fcym, "....x.......x...", 16, 8, v=.3, f=2100, dec=.25)
    # 海浪：循环的噪声涌动，8 小节一浪
    wv = s.ch("sea", lu=-21, chk=False, width=1.5)
    t = np.arange(s.N) / s.N
    for c in range(2):
        e = (.5 + .5 * np.sin(TAU * 4 * t + c * .8)) ** 3
        wv.buf[c] += filt(np.tile(noise(s.N // 2 + 1), 2)[:s.N], 400 + 2200 * e, .6) * (.12 + e)
    # Boss 加强层：浪里恶鬼
    s.slam("X.....X.........|X..X..X.....X.X.", f=62, bright=.8, rev={"hall": .1, "room": .15})
    bs = s.ch("Bshime", "boss", lu=-11, pan=.25, chk=False, rev={"room": .25}, jit=2)
    s.dr(bs, shime, "....xx......xxxx|....xx....xxxxxx", f=410)
    s.riff(P, "R/2 R b/1 ./1 R 8 ./1 R/2 7/1 ./1 5/1 R t/1 b/1", [(shami, 50, 62, 1, {}), (strings, 38, 50, .7, dict(a=.008, r=.05, low=True, voices=5)), (sbass, 26, 38, .5, dict(fc=700))], sat=1.5, eq=[("hp", 40), ("pk", 3000, -3, .8)], fx=[body("skin", .5)], gate=.8)
    bw = s.ch("Bbiwa", "boss", lu=-5, pan=-.25, eq=[("hp", 120), ("pk", 3200, -3, .8)], fx=[body("skin", .8)], rev={"room": .3, "hall": .08}, jit=3)
    for bar in range(0, 32, 2):  # 琵琶法师式的重扫：根音、小二度、五度、八度
        r = 50 + (chord_at(P, bar * 4 + .01).root - 50) % 12
        for o in (0, 1.5, 7):
            s.play(bw, shami, [(bar * 4 + o, [r, r + 1, r + 7, r + 12], .6, 1, "")], strum=.012, gate=1.6)
    wb = s.ch("Bwob", "boss", lu=-8, pan=.15, eq=[("hp", 300), ("pk", 3000, -3, .8)], fx=[body("violin", .4)], rev={"hall": .15}, jit=3)
    s.wob(wb, strings, P, lo=69, hi=80, v=.7, gate=.6, a=.01, r=.05, voices=4, rest="xxxxxxxx....xxxx")
    yo = s.ch("Byo", "boss", lu=-8, pan=-.1, chk=False, rev={"hall": .3})  # 挂声：“咿哟——哈！”
    for b in range(3, 32, 4):
        s.hit(yo, voice(57, .75, .9, "i", "o", voices=3, a=.03, r=.12, vib=0, scoop=5, scoop_t=.35, air=.12), b * 4 + 2)
        s.hit(yo, voice(62, .14, 1.0, "a", voices=3, a=.01, r=.12, vib=0, scoop=2, scoop_t=.05, air=.3), b * 4 + 3.5)
    return s


def onebit():
    """黑白旧档案：老收音机里的黑色电影爵士，AABA 32 小节；小号和芯片方波轮流说话"""
    s = Song("onebit", 138, 32, swing=0.63, sw=1.0, seed=88, key="C 小调", name="黑白旧档案", rev={"room": dict(t60=.55), "plate": dict(t60=1.2, bright=.3)})
    A = "Cm6 | Am7b5 | Ab7 | G7#5 | Cm6 | Fm6 | Dm7b5 G7b9 | Cm6 G7#5 |"
    A2 = "Cm6 | Am7b5 | Ab7 | G7#5 | Cm6 | Fm6 | Dm7b5 G7b9 | Cm6 |"
    B = "Fm7 | Bb9 | Eb^7 | Eb^7 | Ab^7 | Am7b5 D7b9 | G7 | G7#5 |"
    P = s.pr = prog(A + A2 + B + A)
    tp = s.ch("lead", lu=-2, pan=.05, eq=[("hp", 260)], fx=[body("horn", .5)], rev={"room": .25, "plate": .15}, jit=9)
    hook = """c5/3> g4 c5 eb5/3~ | d5/2 c5 a4/3 r/2 | c5/3> ab4 c5 eb5/3~ | d#5/2 b4 g4/3 r/2 | c5/3> g4 c5 g5/3~ | f5/2 d5 ab4/3 r/2 | d5 f5 ab5/2 g5 f5 d5 b4 | c5/4 r/4 |"""
    s.play(tp, mute_tpt, H(hook), 0, vib=.3)
    s.play(tp, mute_tpt, H("""ab5/4~ g5 f5 eb5 c5 | d5/3 f5 c5/2 bb4/2 | g5/4~ f5 eb5 d5 bb4 | c5/3 d5 g4/2 r/2 | c5 eb5 ab5 bb5/3~ g5/2 | g5/2 eb5 c5 f#5/2 eb5 c5 | b4 d5 f5 ab5/2 f5 d5 b4 | eb5/2' r/2 b4/2' r/2 |"""), 16, vib=.35)
    s.play(tp, mute_tpt, H(hook.replace("c5/4 r/4", "c5' r g4' r c4/2 r/2")), 24, vib=.35)
    cp = s.ch("chip", lu=-7, pan=-.1, eq=[("hp", 200), ("lp", 2000)], rev={"room": .15}, dly=(1.0, .25, .16))
    s.play(cp, chip, H("""g5/2 eb5 c5 r g4 c5 eb5 | a5/3 g5 eb5 c5 a4 r | ab4 c5 eb5 gb5/2 f5 eb5 c5 | eb5/2 b4 g4/3 r/2 | c5 eb5 g5 c6/3 bb5 g5 | ab5/2 f5 d5 c5/2 ab4 r | d5/2 f5 ab5 g5/2 f5 b4 | c5/5 r/3 |"""), 8, oct=-1)
    s.play(tp, clarinet, H("""g5/2 eb5 c5 r g4 c5 eb5 | a5/3 g5 eb5 c5 a4 r | ab4 c5 eb5 gb5/2 f5 eb5 c5 | eb5/2 b4 g4/3 r/2 | c5 eb5 g5 c6/3 bb5 g5 | ab5/2 f5 d5 c5/2 ab4 r | d5/2 f5 ab5 g5/2 f5 b4 | c5/5 r/3 |"""), 8, oct=-1, gain=.8)
    s.play(cp, chip, H("r/6 g5' eb5' | r/6 c6' a5' | r/6 ab5' gb5' | r/4 g5' f5' d#5' b4' | r/6 g5' c6' | r/8 | r/8 | r/3 c6' g5' eb5' c5' r |"), 24, gain=.5)
    pn = s.ch("piano", lu=-10, pan=-.32, eq=[("hp", 180)], fx=[body("piano", .4)], rev={"room": .25}, jit=8)
    s.comp(pn, piano, P, "..x....x........|......x....x....", 0, 32, 57, 70, 4, .6, .5, noroot=True)
    vb = s.ch("vibes", lu=-13, pan=.36, rev={"plate": .3}, jit=8)
    s.comp(vb, vibes, P, "x---------------", 8, 24, 62, 77, 4, .5, 1.0, noroot=True, strum=.02)
    ba = s.ch("bass", lu=-4, eq=[("hp", 42)], fx=[body("cello", .6)], rev={"room": .1}, jit=6)
    s.bass(ba, upright, P, "R/1 3/1 5/1 c/1 R/1 5/1 3/.63 R/.37 c/1", 0, 16, unit=1, lo=31, hi=45, gate=.95) if False else s.bass(ba, upright, P, "R 3 5 c R 5 3 c", 0, 16, unit=1, lo=31, hi=45, gate=.95)
    s.bass(ba, upright, P, "R 5 8 C R 3 5 c", 16, 16, unit=1, lo=31, hi=45, gate=.95)
    br = s.ch("brush", lu=-13, pan=.15, chk=False, rev={"room": .2}, jit=6)
    s.dr(br, brush, "xoXo", 0, 32, grid=1, v=.9)
    s.dr(br, brush, ".o.o.o.o", 0, 32, grid=2, v=.6)
    rd = s.ch("ride", lu=-14, pan=.3, chk=False, jit=4)
    s.dr(rd, ride, "x.xox.xo", 0, 32, grid=2)
    hh = s.ch("hat", lu=-17, pan=-.25, chk=False, jit=3)
    s.dr(hh, hat, ".X.X", 0, 32, grid=1, dec=.05)
    k = s.ch("kick", lu=-9, chk=False)
    s.dr(k, kick, "x..o|x.o.", 0, 32, grid=1, kick=True, f0=52, dec=.18, click=.1)
    sn = s.ch("rim", lu=-13, pan=-.1, chk=False, rev={"room": .3}, jit=4)
    s.dr(sn, rim, "...x...x|.....x.x", 0, 32, grid=2)
    # 打字机 + 闪光灯“咔嚓—滋——”
    ty = s.ch("typer", lu=-17, pan=-.4, chk=False, rev={"room": .25})
    for b in (28, 60, 92, 124):
        for i in range(6):
            s.hit(ty, rim(.6), b + i / 3)
        s.hit(ty, fcym(.9, 1900, .5), b + 2.3)
    fs = s.ch("flash", lu=-15, chk=False, rev={"plate": .5})
    for b in (32, 64, 96):
        s.hit(fs, grain(1, 2600, .02, 1.2), b)
        s.hit(fs, zap(.25, 5200, 2600, .5), b)
    nz = s.ch("crackle", lu=-21, chk=False)
    for i in range(700):
        nz.put(s.rng.uniform(0, s.N / SR), grain(s.rng.uniform(.1, 1) ** 2, s.rng.uniform(900, 4200), .004, 1.5), 1, s.rng.uniform(-1, 1))
    nz.buf += np.stack([filt(np.tile(noise(s.N // 2 + 1), 2)[:s.N], 1800, .5, "bp")] * 2) * .012
    s.master_fx = [lambda x: wow(cfilter(widen(x, .55), [("hp", 85, .8), ("lp", 4600, .8), ("pk", 900, 1.5, .6)]), 7, .5, 2.0)]
    # Boss 加强层：追逐戏
    s.slam("X...|X..x", grid=1, f=56, bright=.7, rev={"room": .25})
    s.riff(P, "R/1' R/1' b/1' R/1' ./1 R/1' t/1' 5/1'", [(brass, 36, 48, 1, dict(fc=1500, growl=1.5, voices=2)), (piano, 36, 48, .8, dict(hard=.8)), (sbass, 24, 36, .5, dict(fc=700))], unit=.5, sat=1.6, gate=.75)
    s.clus(P, brass, "X-..|...X", lu=-3, lo=52, iv=(0, 3, 6, 11), grid=1, fc=3000, growl=2, fx=[body("horn", .5)], rev={"room": .35})
    wb = s.ch("Bstab", "boss", lu=-6, pan=.15, eq=[("hp", 300), ("pk", 3000, -3, .8)], fx=[body("violin", .4)], rev={"room": .35}, jit=3)
    s.wob(wb, strings, P, step=.5, lo=69, hi=80, v=.8, gate=.5, a=.006, r=.05, voices=4, rest="xxxxxx..|........")  # 浴室里那种短弓
    s.wob(wb, chip, P, step=.5, lo=57, hi=68, v=.5, gate=.5, rest="........|xxxxxx..", pw=.5, vib=0)
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3}, jit=3)
    s.dr(bs, snare, "..X...Xo|..X..xXx", grid=2, f=185, dec=.12)
    s.boss_fx = [lambda x: cfilter(widen(x, .6), [("hp", 50), ("lp", 6000, .7)])]
    return s


def chalk_():
    """黑板算式：马林巴弹斐波那契数列（对 7 取余，正好 16 个数一循环），木琴敲圆周率，粉笔当鼓"""
    s = Song("chalk", 124, 32, seed=99, key="D 多利亚", name="黑板算式", rev={"room": dict(t60=.6), "hall": dict(t60=1.6)})
    A = "Dm9 | Dm9 | G7 | G7 | Dm9 | Dm9 | F^7 | C |"
    B = "Am7 | F^7 | C | G | F^7 | Em7 | Dm7 | G7sus |"
    P = s.pr = prog(A + A + B + A)
    fib = [0, 1, 1, 2, 3, 5, 1, 6, 0, 6, 6, 5, 4, 2, 6, 1]
    dor = [62, 64, 65, 67, 69, 71, 72]
    mb = s.ch("fib", lu=-3, pan=-.25, rev={"room": .25}, jit=3)
    for bar in range(32):
        for i in range(16):
            if bar < 8 and i % 2:
                continue
            j = (bar * 8 + i // 2) % 16 if bar < 8 else i
            q = dor[fib[j]]
            s.play(mb, marimba, [(bar * 4 + i * .25, [q], .5 if bar < 8 else .25, .8 if i % 4 == 0 else .58, "")])
    # 圆周率：3.14159265358979323846264338327950
    pi_ = "31415926535897932384626433832795"  # 圆周率
    cmaj = [60, 62, 64, 65, 67, 69, 71, 72, 74]
    xy = s.ch("pi", lu=-7, pan=.32, rev={"room": .3}, dly=(.75, .3, .16), jit=3)
    for i, d in enumerate(pi_ * 2):
        if i % 32 >= 22:
            continue
        s.play(xy, xylo, [(16 * 4 + i * .5, [cmaj[int(d) - 1] + 12 if d != "0" else 60], .5, .8 if i % 4 == 0 else .62, "")])
    # 主旋律：单簧管扮演拖堂老师
    cl = s.ch("teacher", lu=-4, pan=.06, eq=[("hp", 160), ("lp", 4200)], rev={"room": .3}, jit=8)
    ma = H("""d5/2> r a4 d5 e5 f5/2 | e5 d5 r c5 a4/2 r/2 | b4/2> r g4 b4 c5 d5/2~ | d5 b4 r a4 g4/2 r/2 | d5/2> r a4 d5 e5 f5 g5 | a5/3* f5 d5/2 r/2 | c5/2 e5 a5 g5/2 f5 e5 | g5/2 e5 c5 d5 e5/2~ r |
        d5/2> r a4 d5 e5 f5/2 | e5 d5 r c5 a4/2 r/2 | b4/2> r g4 b4 c5 d5/2~ | f5 d5 r b4 g4/2 r/2 | d5/2> a5 g5 a5 d6 c6 a5 | f5/3* e5 d5/2 r/2 | a5 g5 f5 e5 f5/2 c5/2 | e5 d5 c5 b4 c5/2 r/2 |""")
    s.play(cl, clarinet, [x for x in ma if x[0] < 32])
    pl = s.ch("pluck", lu=-2, pan=-.05, eq=[("hp", 140)], fx=[body("cello", .5)], rev={"room": .3}, jit=5)
    s.play(pl, pizz, [x for x in ma if x[0] >= 32])
    s.play(pl, lambda m, d, v, **k: marimba(m, d, v), [x for x in ma if x[0] >= 32], oct=-1, gain=.8)
    s.play(cl, clarinet, H("""r/4 a4 c5 e5/2 | a5/4 g5 f5 e5/2 | e5/4 r/4 | d5/2 b4/2 g4/2 r/2 | a4/2 c5 f5 e5/2 c5/2 | b4/3 d5 g5/2 e5/2 | f5/2 a5/2 d5/3 r | c5 d5 f5 g5 c5' r c5' r |"""), 16)
    s.play(cl, clarinet, H("""d5/2> r a4 d5 e5 f5/2 | e5 d5 r c5 a4/2 r/2 | b4/2> r g4 b4 c5 d5/2~ | f5 d5 r b4 g4/2 r/2 | d5/2> a5 g5 a5 d6 c6 a5 | f5/3* e5 d5/2 r/2 | c5 e5 g5 a5 g5 e5 c5 a4 | g4' r c5' r e5' g5' c6' r |"""), 24)
    s.play(cl, clarinet, H("""f5/2> r d5 f5 g5 a5/2 | g5 f5 r e5 c5/2 r/2 | d5/2> r b4 d5 e5 f5/2~ | g5 f5 r d5 b4/2 r/2 | f5/2> r/6 | r/8 | e5 g5 c6 c6 b5 g5 e5 c5 | e5' r g5' r c6' r/3 |"""), 24, gain=.55, pan=.35)
    ba = s.ch("bass", lu=-4, eq=[("hp", 42)], fx=[body("cello", .6)], rev={"room": .15}, jit=5)
    s.bass(ba, upright, P, "R/2 ./1 5/1 8/1 ./1 5/1 c/1", 0, 16, unit=.5, lo=33, hi=48, gate=.8)
    s.bass(ba, upright, P, "R/1 5/1 8/1 5/1 R/1 5/1 7/1 c/1", 16, 8, unit=.5, lo=33, hi=48, gate=.8)
    s.bass(ba, upright, P, "R/2 ./1 5/1 8/1 ./1 5/1 c/1", 24, 8, unit=.5, lo=33, hi=48, gate=.8)
    pz = s.ch("pizz", lu=-10, pan=.25, fx=[body("cello", .5)], rev={"room": .3}, jit=5)
    s.comp(pz, pizz, P, "..x...x...x...x.", 0, 32, 59, 73, 3, .7, .6, noroot=True)
    pd = s.ch("pad", lu=-15, eq=[("hp", 200), ("lp", 2600)], rev={"plate": .3})
    s.comp(pd, organ, P, "x---------------", 16, 8, 57, 70, 3, .5, 1, bars_=(0, 0, 8, 4, 0, 2, 0, 0, 0), perc=0, leslie=.7, depth=.4)
    k = s.ch("kick", lu=-7, chk=False)
    s.dr(k, kick, "X.....x.X.......", 0, 32, kick=True, f0=54, dec=.17)
    ck = s.ch("chalk", lu=-7, pan=.15, eq=[("lp", 5200)], chk=False, rev={"room": .3}, jit=5)
    s.dr(ck, chalk, "....X..o.o..X.o.", 0, 32, f=1900)
    s.dr(ck, chalk, "o.o...o.....o.oo", 0, 32, f=2700, v=.6)
    s.dr(ck, chalk, "..........x.....|................", 0, 32, drag=.28, v=1.0)
    s.dr(ck, chalk, "................|" * 7 + "........x..x....", 0, 32, drag=.35, f=1500)
    cp = s.ch("desk", lu=-11, pan=-.1, chk=False, rev={"room": .3}, jit=3)
    s.dr(cp, block, "....x.......x...", 0, 32, f=430, dec=.04)
    tk = s.ch("tick", lu=-19, pan=.4, chk=False, vj=.02)
    s.dr(tk, block, "x.o.x.o.x.o.x.o.", 0, 32, f=1700, dec=.012)
    s.dr(tk, shaker, "oxoxoxoxoxoxoxox", 8, 24, v=.4)
    s.cut(["fib", "pi", "bass", "pizz", "kick", "desk", "tick"], [(30, 32), (62, 64), (94, 96), (126, 127)])  # 老师转过身来：全班安静
    # Boss 加强层：圆规死神
    s.slam("X.....X.X...X...|X..X..X.X...X.X.", f=52)
    s.riff(P, "R R ./1 R b/1 R ./1 R R ./1 R R t/1 ./1 5/1 b/1", [(strings, 33, 45, 1, dict(a=.008, r=.05, low=True, voices=5)), (piano, 33, 45, .8, dict(hard=.9)), (sbass, 28, 40, .6, dict(fc=900))], sat=1.5, fx=[body("cello", .5)], gate=.65)
    s.clus(P, organ, "X-------........|X---X---........", lu=-6, lo=50, iv=(0, 3, 6, 13), bars_=(4, 0, 8, 5, 2, 2, 0, 0, 0), drive=3, leslie=5.5, rev={"room": .2, "hall": .15})
    # 三对二：圆规转圈，每圈都蹭到小二度
    tr = s.ch("Bcircle", "boss", lu=-5, pan=-.15, eq=[("hp", 280), ("pk", 3000, -3, .8)], fx=[body("violin", .5)], rev={"room": .25}, jit=3)
    s.wob(tr, strings, P, step=1 / 3, lo=64, hi=75, v=.75, gate=.6, a=.01, r=.05, voices=4, pat=(0, 1, 2, 1, 0, 1), rest="xxxxxxxxxxxx.........xxx")
    be = s.ch("Bbell", "boss", lu=-9, chk=False, rev={"room": .3, "hall": .2})
    for b in range(0, 32, 4):
        r = 48 + chord_at(P, b * 4 + .1).root % 12
        s.hit(be, bell(r, 1, .9, 2.2), b * 4)
        s.hit(be, bell(r + 1, 1, .7, 1.8), b * 4 + 8)
    sc = s.ch("Bscrape", "boss", lu=-10, pan=.2, chk=False, rev={"room": .3})  # 圆规尖划黑板
    for b in range(6, 128, 16):
        s.hit(sc, chalk(1, f=1500, drag=.5), b + 1)
    bs = s.ch("Bsnare", "boss", lu=-10, chk=False, rev={"room": .3}, jit=3)
    s.dr(bs, snare, "....X.......X...|....X.......X.xx", f=190, dec=.13)
    s.chs["Bscrape"].eq = [("lp", 4000)]
    s.id = "chalk"
    return s


chalk_.__name__ = "chalk"


def crayon():
    """蜡笔童话：画家动机最直白的一次。玩具钢琴、尤克里里、竖笛、口琴；甜里带一点舍不得"""
    s = Song("crayon", 108, 32, swing=0.55, seed=110, key="C 大调", name="蜡笔童话", rev={"room": dict(t60=.8), "hall": dict(t60=1.8)})
    A = "C | G/B | Am7 | Em7 | F^7 | C/E | Dm7 | G7sus G7 |"
    A2 = "C | G/B | Am7 | Em7 | F^7 | Fm6 | C | G7sus |"
    B = "Am7 | Em7 | F^7 | C | Am7 | D7 | F^7 | G7 |"
    C = "C | E7/G# | Am7 | C7/G | F^7 | Fm6 | C/G | G7 |"
    P = s.pr = prog(A + A2 + B + C)
    ma = "c5/2 g5/2 f5 g5/3 | c6/2 b5/3 r g5/2 | a5/2 e5/2 d5 e5/3 | g5/4 r/2 e5 f5 |"
    tp = s.ch("toy", lu=-2, pan=-.06, eq=[("hp", 200)], fx=[body("toy", .6), lambda x: wow(x, 7, .8, 2)], rev={"room": .25, "hall": .1}, jit=9)
    s.play(tp, toyp, H(ma + "a5/2 g5 f5 e5/2 c5/2 | g5/3 e5 c5/2 r/2 | d5 e5 f5/2 a5/2 c6/2 | b5/2 a5 g5/3 r/2 |"))
    rc = s.ch("recorder", lu=-3, pan=.12, eq=[("hp", 250)], rev={"room": .2, "hall": .15}, jit=9)
    s.play(rc, recorder, H(ma + "a5/2 c6 a5 g5/2 f5/2 | ab5/3* g5 f5/2 d5/2 | e5/2 g5/2 c5/4 | r/2 g4 a4 b4 d5 r/2 |"), 8)
    s.play(tp, toyp, H("r/8 | r/6 g5 d5 | r/8 | r/4 b5 g5 e5 r | r/8 | r/8 | r/4 g5 c6 e6/2 | r/8 |"), 8, gain=.6)
    hm = s.ch("harmonica", lu=-9, pan=-.08, eq=[("hp", 180), ("lp", 4200)], fx=[body("horn", .3)], rev={"hall": .25, "room": .15}, jit=10)
    ch_ = H("""c6/3~ b5 a5/2 e5/2~ | g5/3~ a5 b5/2 r/2 | a5/2 c6 a5 g5/2 f5/2 | e5/2~ g5/4 r/2 | c6/3 d6 e6/2~ c6/2 | a5/2 f#5 a5 d6/4~ | c6/2 a5 f5 e5/2 f5/2 | g5/2 b5/2 d6/2 r/2 |""")
    wh = s.ch("whistle", lu=-3, pan=.02, eq=[("lp", 4500)], rev={"hall": .25, "room": .12}, jit=10)  # 小孩吹口哨
    s.play(wh, whistle, ch_, 16)
    s.play(rc, recorder, ch_, 16, oct=-1, gain=.9)
    s.play(hm, reed, ch_, 16, oct=-1, gain=1.0, pan=.2)
    s.play(tp, lambda m, d, v, **k: toyp(m, d, v), [x for x in ch_ if x[0] % 4 < 2], 16, gain=.45)
    last = H("""c5/2 g5/2 f5 g5/3 | b5/2 g#5/3 r e5/2 | a5/2 c6/2 b5 a5/3 | bb5/2 a5 g5/3 r/2 | a5 g5 f5 a5 c6/2 a5/2 | ab5/2 g5 f5 d5/2 c5/2 | e5/2 d5/2 c5/4 | d5 e5 f5 g5 b4/2 r/2 |""")
    s.play(tp, toyp, last, 24)
    s.play(rc, recorder, last, 24, gain=.75)
    gl = s.ch("glock", lu=-12, pan=.4, rev={"hall": .35}, jit=7)
    s.arp(gl, glock, P, [0, None, 2, None, 1, None, 3, None], 0, 32, .5, 76, 91, 3, .45, 1, skip=lambda i: (i // 8) % 4 == 3)
    uk = s.ch("uke", lu=-4, pan=.32, eq=[("hp", 160)], fx=[body("guitar", .7)], rev={"room": .3, "hall": .08}, jit=5)
    s.comp(uk, nylon, P, "x-..x.xo..xox.x.", 0, 16, 60, 72, 4, .68, 1.6, strum=.011)
    s.comp(uk, nylon, P, "x---o.x-x.o.x.o.", 16, 8, 60, 72, 4, .66, .9, strum=.013)
    s.comp(uk, nylon, P, "x-..x.xo..xox.x.", 24, 8, 60, 72, 4, .72, 1.6, strum=.011)
    ba = s.ch("bass", lu=-5, eq=[("hp", 42)], fx=[body("cello", .6)], rev={"room": .12}, jit=5)
    s.bass(ba, upright, P, "R/3 5/1 8/2 5/2", 0, 16, unit=.5, lo=36, hi=48, gate=.8, v=.75)
    s.bass(ba, upright, P, "R/4 5/2 c/2", 16, 8, unit=.5, lo=36, hi=48, gate=.9, v=.75)
    s.bass(ba, upright, P, "R/2 5/2 8/2 5/1 c/1", 24, 8, unit=.5, lo=36, hi=48, gate=.8, v=.78)
    ac = s.ch("accordion", lu=-13, pan=-.35, eq=[("hp", 200), ("lp", 3500)], rev={"hall": .25})
    s.comp(ac, reed, P, "x---------------", 8, 24, 55, 69, 3, .5, 1.0, a=.12, noroot=True, wob=.1)
    k = s.ch("kick", lu=-6, chk=False)
    s.dr(k, kick, "x.....x.x.......", 0, 32, kick=True, f0=60, dec=.14, click=.15)
    tb = s.ch("toykit", lu=-13, pan=.1, chk=False, rev={"room": .3}, jit=6)
    s.dr(tb, tamb, "....x.......x..o", 0, 32, v=.8, dec=.08)
    s.dr(tb, block, "..o...o.o...x.o.", 0, 16, f=1000, dec=.025, v=.7)
    s.dr(tb, block, "..o...o.o...x.o.", 24, 8, f=1000, dec=.025, v=.7)
    s.dr(tb, clap, "....x.......x...", 24, 8, v=.7)
    s.dr(tb, snap, "....x.......x...", 8, 16, v=.9)
    sh = s.ch("egg", lu=-20, pan=-.3, chk=False, jit=6)
    s.dr(sh, shaker, "x.o.x.o.x.o.x.oo", 0, 32)
    # Boss 加强层：大魔王来了。不用摇滚鼓点，用一脚重一脚轻的巨人步子、定音鼓滚奏和小孩合唱
    s.slam("X.....X.....X...|X.....X.....X.XX", f=50, lu=0, rev={"room": .2, "hall": .1})
    s.riff(P, "R/3 b/1' R/2 t/1' ./1 R/2 ./1 5/1' b/2 R/2", [(tuba, 34, 46, .9, {}), (strings, 34, 46, 1, dict(a=.01, r=.06, low=True, voices=6)), (brass, 34, 46, .7, dict(fc=1300, growl=2, voices=2)), (sbass, 26, 38, .6, dict(fc=700))], sat=1.7, gate=.85, fx=[body("cello", .3)])
    s.clus(P, brass, "X-----......X-X-|X-----..........", lu=-3, lo=50, fc=2300, growl=2.5, fx=[body("horn", .5)], rev={"room": .25, "hall": .12})
    kc = s.ch("Bkids", "boss", lu=-4, pan=.05, eq=[("hp", 260), ("lp", 4200)], rev={"hall": .3}, jit=8)  # 啦——啦——的小孩合唱，蹭着小二度
    s.wob(kc, voice, P, step=.5, lo=64, hi=76, v=.8, gate=.9, pat=(0, 0, 1, 1, 0, 0, 2, 1), vow="a", a=.03, r=.15, voices=5, vib=.1, rest="xxxxxxxx........")
    ty = s.ch("Btoy", "boss", lu=-6, pan=-.2, eq=[("hp", 200)], fx=[body("toy", .5), lambda x: wow(x, 28, .7, 5)], rev={"room": .3}, jit=4)  # 走了调的玩具钢琴
    s.wob(ty, toyp, P, step=.25, lo=67, hi=79, v=.8, gate=1.2, pat=(0, 1, 0, 1, 2, 1, 0, 1), rest="................|................|xxxxxxxxxxxxxxxx|........xxxxxxxx")
    tm = s.ch("Btimp", "boss", lu=-7, chk=False, rev={"hall": .15, "room": .1})
    for bar in range(3, 32, 4):  # 定音鼓滚奏一路涨到下一段
        r_ = 36 + (chord_at(P, bar * 4 + 3).fifth() + chord_at(P, bar * 4 + 3).root - 36) % 12
        for q in range(16):
            s.hit(tm, timp(r_, 1, .25 + .05 * q), bar * 4 + 2 + q / 8)
    return s


SONGS = [monet, ukiyo, onebit, chalk_, crayon]
