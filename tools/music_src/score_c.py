# 谱子（三）：套色印刷厂 / 红外底片 / 等高线 / 霓虹夜 / 显微切片
from zsong import *


def H(s, bar=4, **k):
    return mel(s, 0.5, bar, **k)


def riso():
    """套色印刷厂：同一个八音小花样三块版一起印，青版不动、红版每 4 小节往后错一格、黄版往前错一格，
    循环回到开头的那一刻才重新对齐。底下是印刷机的节奏。"""
    s = Song("riso", 120, 32, seed=121, key="E 小调", name="套色印刷厂", rev={"room": dict(t60=.5)})
    P = s.pr = prog("Em9|%|%|%|C^7|%|%|%|G6|%|%|%|D6|%|%|%|Am9|%|%|%|C^7|%|%|%|Em9|%|Bm7|%|Am9|%|B7sus|%")
    cell = [64, 71, 67, 74, 66, 71, 69, 74]
    tape = lambda c, r: (lambda x: wow(x, c, r, 3))
    c1 = s.ch("cyan", lu=-6, pan=-.45, eq=[("hp", 180), ("lp", 6500)], sat=1.2, fx=[tape(9, .5)], rev={"room": .25}, vj=.03)
    c2 = s.ch("magenta", lu=-6, pan=.45, eq=[("hp", 180), ("lp", 6500)], sat=1.2, fx=[tape(9, .37)], rev={"room": .25}, vj=.03)
    c3 = s.ch("yellow", lu=-8, pan=0, eq=[("hp", 300), ("lp", 7000)], fx=[tape(7, .61)], rev={"room": .3, "plate": .12}, vj=.03)
    for i in range(32 * 16):
        b, sh = i * .25, (i // 64)
        ac = 1.0 if i % 8 == 0 else (.62 if i % 2 else .78)
        s.play(c1, marimba, [(b, [cell[i % 8]], .25, ac * .85, "")])
        s.play(c1, rhodes, [(b, [cell[i % 8]], .25, ac * .55, "")], gain=.5)
        if i >= 32:
            s.play(c2, marimba, [(b, [cell[(i - sh) % 8]], .25, ac * .85, "")])
            s.play(c2, rhodes, [(b, [cell[(i - sh) % 8]], .25, ac * .55, "")], gain=.5)
        if i >= 64 and i % 2 == 0:
            s.play(c3, glock, [(b, [cell[((i + sh * 2) // 2) % 8] + 12], .5, ac * .6, "")])
    for c_, sec_ in ((c2, .032), (c3, -.021)):  # 套印没对准：红版晚一点点，黄版早一点点
        c_.buf[:] = np.roll(c_.buf, int(sec_ * SR), -1)
    ld = s.ch("lead", lu=-3, pan=.05, eq=[("hp", 200), ("lp", 3200)], sat=2.0, fx=[tape(14, .45), body("horn", .3)], rev={"room": .2, "plate": .15}, dly=(.75, .3, .15), jit=5)
    s.play(ld, clarinet, H("""d5/3 b4 d5/2 g5/2~ | f#5/3 e5 d5/2 r/2 | r/8 | r/8 | f#5/3 d5 f#5/2 b5/2~ | a5/3 g5 f#5/2 r/2 | r/8 | r/8 |
        a4/2> e5 d5 e5 a5 g5 e5 | c5/3 b4 a4/2 r/2 | a4/2> e5 d5 e5 b5 a5 e5 | g5/4 e5/2 r/2 | g5/2 e5 d5 e5/2 c5/2 | b4/4 r g4 b4 d5 | e5/2 g5/2 b5/2 g5/2 | f#5/6 r/2 |
        g5/3 f#5 e5/2 b4/2 | d5/4 b4/2 r/2 | r/8 | r/8 | e5/2 g5 a5 b5/2 a5 g5 | e5/4 c5/2 b4/2 | a4 b4 e5 f#5 a5 b5 a5 f#5 | e5/2' f#5/2' b5/2' r/2 |"""), 8)
    l2 = s.ch("lead2", lu=-9, pan=-.2, eq=[("hp", 220), ("lp", 3000)], fx=[tape(8, .3)], rev={"plate": .2}, jit=4)
    s.play(l2, lead, H("""a4/2> e5 d5 e5 a5 g5 e5 | c5/3 b4 a4/2 r/2 | a4/2> e5 d5 e5 b5 a5 e5 | g5/4 e5/2 r/2 | g5/2 e5 d5 e5/2 c5/2 | b4/4 r g4 b4 d5 | e5/2 g5/2 b5/2 g5/2 | f#5/6 r/2 |
        g5/3 f#5 e5/2 b4/2 | d5/4 b4/2 r/2 | f#5/3 e5 d5/2 b4/2 | a5/4 f#5/2 r/2 | e5/2 g5 a5 b5/2 a5 g5 | e5/4 c5/2 b4/2 | a4 b4 e5 f#5 a5 b5 a5 f#5 | e5/2' f#5/2' b5/2' r/2 |"""), 16, shape=1, fc=2400, pw=.35)
    ba = s.ch("bass", lu=-4, eq=[("hp", 38)], sat=1.3, duck=.3, vj=.03)
    s.bass(ba, sbass, P, "R/1.5 ./.5 R/1' 8/1' ./1 5/1' 7/1' R/1'", 0, 32, unit=.5, lo=28, hi=42, fc=800, shape=1, pw=.4)
    pd = s.ch("pad", lu=-13, eq=[("hp", 220)], fx=[tape(12, .4)], rev={"plate": .25}, duck=.35)
    s.comp(pd, pad, P, "x" + "-" * 63, 0, 32, 55, 72, 4, .5, 1.0, fc=1500, voices=4)
    k = s.ch("kick", lu=-5, chk=False, vj=.02)
    s.dr(k, kick, "X...X...X...X...", 0, 32, kick=True, f0=50, dec=.2, drive=1.8)
    hs = s.ch("hiss", lu=-27, chk=False)  # 磁带底噪
    hs.buf += np.stack([filt(np.tile(noise(s.N // 2 + 1), 2)[:s.N], 3000, .5, "bp") for _ in range(2)])
    s.master_fx = [lambda x: np.tanh(x * 1.6) / 1.45]
    # 机器：进纸—压印—出纸
    mc = s.ch("press", lu=-9, pan=.12, chk=False, rev={"room": .3}, vj=.03)
    s.dr(mc, clap, "....x.......x...", 0, 32, dec=.05, f=900)
    s.dr(mc, block, "....X..o....X.o.", 0, 32, f=260, dec=.05)
    s.cut(["press", "kick"], [(62, 64), (126, 128)])
    s.dr(mc, rim, "..o...x...o..x..", 0, 32)
    pp = s.ch("paper", lu=-13, pan=-.3, chk=False, rev={"room": .2})
    s.dr(pp, paper, "......x.......x.", 0, 32, dur=.14)
    s.dr(pp, shaker, "x.x.x.x.x.x.x.x.", 0, 32, dec=.03, v=.7)
    h = s.ch("hat", lu=-17, pan=.3, chk=False, vj=.05)
    s.dr(h, hat, "..x...x...x...x.", 0, 16, dec=.05)
    s.dr(h, hat, "x.xox.xox.xox.xo", 16, 16, dec=.03)
    # Boss 加强层：卡纸了
    s.slam("X.....X...X.....|X..X..X...X...X.", f=50, bright=.8)
    s.riff(P, "R/2 ./1 b/1 R/2 ./1 R t/1 ./1 R/2 5/1 ./1 b/2", [(sbass, 28, 41, 1, dict(fc=1900, res=.45, voices=2, cents=14, d=.12)), (lambda m, d, v, **k: eguitar(m, d, v, gain=11, tone=2000), 40, 53, .7, {})], sat=2.2, gate=.8)
    s.clus(P, lead, "X.X...X...X.X...|X.X...X.X-----..", lu=-5, lo=57, iv=(0, 1, 6), shape=1, fc=2000, vib=0, gate=.7, eq=[("hp", 200), ("lp", 3600)], rev={"room": .3})
    bs = s.ch("Bclank", "boss", lu=-7, chk=False, rev={"room": .35}, vj=.04, eq=[("lp", 6000)])
    s.dr(bs, gong, "x.....x.....x...", f=290, dec=.2, v=.7)
    s.dr(bs, snare, "....X.......X...|....X.......X.XX", f=205, dec=.13)
    st_ = s.ch("Bwob", "boss", lu=-8, eq=[("hp", 300), ("pk", 3000, -3, .8)], fx=[tape(16, .5)], rev={"room": .2, "plate": .1})
    s.wob(st_, strings, P, lo=66, hi=78, v=.7, gate=.7, a=.01, r=.05, voices=4, pat=(0, 0, 1, 0, 0, 1, 0, 1), rest="xxxxxxxx....xxxx")
    return s


def infra():
    """红外底片：84 拍 trip-hop，失谐铺底、电钢、特雷门琴，草是粉的天是青的"""
    s = Song("infra", 88, 24, swing=0.58, seed=132, key="升 F 小调", name="红外底片", rev={"plate": dict(t60=2.4, bright=.45), "room": dict(t60=.6)})
    P = s.pr = prog("""F#m9|F#m9|D^7|D^7|Bm9|Bm9|C#7#9|C#7#9 | A^9|E6|D^9|C#m7|Bm9|A^7|G^7#11|C#7#9 | F#m9|D^7|Bm9|C#7#9|F#m9|D^7|G^7#11|C#7#9""")
    th = s.ch("lead", lu=-4, pan=.06, eq=[("hp", 180), ("lp", 3200)], rev={"plate": .32}, dly=(1.5, .4, .22), jit=8)
    s.play(th, theremin, H("""r/8 | r/4 c#5 e5 f#5/2~ | a5/4~ f#5/2~ e5/2~ | c#5/6~ r/2 | d5/3 e5~ f#5/2~ a5/2~ | c#6/3~ b5~ a5/2~ f#5/2~ | g#5/4~ e5/2~ f5/2~ | c#5/5~ r/3 |
        r/8 | r/8 | r/8 | r/8 | r/8 | r/8 | r/8 | r/8 |
        f#5/2> c#6~ b5~ c#6~ f#6~ e6~ c#6~ | a5/3~ f#5~ c#5/2~ d5/2~ | f#5/2 a5/2~ c#6/2~ b5/2~ | g#5/3~ f5~ e5/2~ c#5/2~ | f#5/2> c#6~ b5~ c#6~ f#6~ e6~ c#6~ | c#6/3~ a5~ f#5/2~ e5/2~ | d5/2 f#5/2~ b5/2~ a5/2~ | g#5/3~ e5~ c#5/2~ r/2 |"""), gate=1.0, oct=-1)
    gt = s.ch("guitar", lu=-3, pan=-.1, eq=[("hp", 150), ("lp", 3600)], fx=[body("guitar", .5)], rev={"plate": .4}, dly=(.75, .4, .3), jit=8)  # 中段换成湿漉漉的吉他
    s.play(gt, lambda m, d, v, **k: eguitar(m, d, v, gain=1.8, tone=2200, vib=.25, scoop=.3, **k), H("""e5/2 g#5/2~ b5/3~ a5~ | g#5/2~ e5/2~ c#5/2~ b4/2~ | a5/3~ f#5~ e5/2~ c#5/2~ | e5/4 g#5/2~ b5/2~ | a5/3~ f#5~ d5/2~ c#5/2~ | c#5/2 e5/2~ g#5/4~ | f#5/3~ d5~ c#5/2~ b4/2~ | b4/2 g#4/2~ c#5/2~ r/2 |"""), 8, gate=1.2, oct=-1)
    rh = s.ch("rhodes", lu=-5, pan=-.18, eq=[("hp", 120), ("lp", 5500)], fx=[lambda x: chorus(x, .5, .003, .012, .5), lambda x: phaser(x, .12, 300, 1600, 4, .25)], rev={"plate": .2}, jit=9)
    s.comp(rh, rhodes, P, "x--..x-..x--....|x--...x-...x.x-.", 0, 24, 54, 70, 4, .62, .95, noroot=True, strum=.012)
    s.play(rh, rhodes, mel("r/8 c#5 e5 f#5 a5 r/4 | r/16 | r/8 f#5 a5 c#6 a5 r/4 | r/16 | r/8 f#5 a5 b5 d6 r/4 | r/16 | r/6 e5 g#5 b5 c#6 r/6 | r/16 |", .25, 4), 0, gain=.8)
    pd = s.ch("pad", lu=-8, eq=[("hp", 150)], fx=[lambda x: wow(x, 16, .3, 2), lambda x: chorus(x, .33, .004, .014, .6)], rev={"plate": .25}, duck=.35, width=1.3)
    s.comp(pd, pad, P, "x---------------", 0, 24, 54, 71, 4, .6, 1.05, fc=1300, voices=6, cents=22, a=.8, r=1.2)
    vo = s.ch("choir", lu=-12, eq=[("hp", 250)], fx=[lambda x: wow(x, 14, .23, 2)], rev={"plate": .4})
    s.comp(vo, voice, P, "x---------------", 8, 16, 61, 76, 3, .5, 1.0, vow="u", to="a", a=.6, r=.8, noroot=True)
    ba = s.ch("bass", lu=-3, eq=[("hp", 32)], jit=5)
    s.bass(ba, subb, P, "R/3 ./3 R/1 ./1 5/2 ./2 7/1 8/2 ./1", 0, 24, unit=.25, lo=28, hi=41, h=.4, gate=.95)
    k = s.ch("kick", lu=-4, chk=False)
    s.dr(k, kick, "X.....x...X..o..|X.....x..xX.....", 0, 24, kick=True, f0=46, dec=.28, drive=2.0)
    sn = s.ch("snare", lu=-6, eq=[("lp", 6500)], sat=1.6, rev={"plate": .18, "room": .2}, chk=False, jit=5)
    s.dr(sn, snare, "....X.,..,..X..,|....X..,,...X.,.", 0, 24, f=178, dec=.17, bright=5200)
    h = s.ch("hat", lu=-16, pan=.25, eq=[("lp", 11000)], chk=False, jit=5)
    s.dr(h, hat, "x.oox.o.x.oox.o.", 0, 24)
    s.dr(h, ohat, "..............x.|................", 0, 24, dec=.16)
    pc = s.ch("perc", lu=-15, pan=-.4, rev={"plate": .3}, chk=False, jit=6)
    s.dr(pc, bongo, "...x..x....x..x.", 8, 16, f=300)
    s.dr(pc, tamb, "....x.......x...", 8, 16, v=.6)
    rv = s.ch("reverse", lu=-14, chk=False)
    for b in (8, 16, 24):
        rv.put(s.sec(b * 4) - 2.4, revcym(1, 2.4))
    cr = s.ch("dust", lu=-26, chk=False)
    for i in range(600):
        cr.put(s.rng.uniform(0, s.N / SR), grain(s.rng.uniform(.1, 1) ** 2, s.rng.uniform(1200, 5200), .003, 1.5), 1, s.rng.uniform(-1, 1))
    # Boss 加强层：显影过头
    s.slam("X.......X..X....|X.......X..X..X.", f=46, rev={"room": .15, "plate": .08})
    s.riff(P, "R/6 b/2 R/4 ./1 t/1 5/2", [(sbass, 29, 42, 1, dict(fc=1300, voices=3, cents=28, res=.35, d=.25)), (lambda m, d, v, **k: eguitar(m, d, v, gain=9, tone=1700), 41, 54, .55, {})], sat=2.0, gate=.9)
    s.clus(P, strings, "X-------------..|................", lu=-5, lo=54, iv=(0, 1, 6, 7), a=.02, r=.4, trem=.7, trem_r=11.2, fx=[body("violin", .4), lambda x: wow(x, 20, .4, 3)], rev={"plate": .25})
    bs = s.ch("Bbreak", "boss", lu=-8, chk=False, sat=1.4, rev={"room": .25}, jit=3, eq=[("lp", 7000)])
    s.dr(bs, snare, "....X.......X.xx|....X..x....X.xX", f=190, dec=.15)
    s.dr(bs, hat, "..x...x...x...x.", dec=.04, v=.6)
    sq = s.ch("Bseq", "boss", lu=-7, pan=.25, eq=[("hp", 220), ("lp", 3600)], rev={"plate": .15}, dly=(.75, .35, .2), vj=.04)
    s.wob(sq, synpluck, P, lo=60, hi=72, v=.8, gate=.8, fc=2200, pat=(0, 0, 1, 0, 2, 0, 1, 0), rest="xxxxxxxxxxxx....")
    return s


def topo():
    """等高线：一圈一圈的琶音，长度各不相同（16/12/10 步），像等高线互相错开又咬合"""
    s = Song("topo", 110, 32, seed=143, key="B 小调 / D 大调", name="等高线", rev={"hall": dict(t60=2.8, bright=.5)})
    P = s.pr = prog("Bm9|%|G^9|%|D^9|%|A9sus|%|Bm9|%|G^9|%|Em9|%|A9sus|%|G^9|%|A6|%|Bm9|%|F#m7|%|Em9|%|G^9|%|D^9|%|A9sus|%")
    pn = s.ch("piano", lu=-2, pan=-.05, eq=[("hp", 150), ("lp", 7000)], fx=[body("piano", .6)], rev={"room": .1, "hall": .28}, dly=(1.5, .35, .16), jit=8)
    mm = H("""r/8 | r/8 | r/8 | r/4 b4/2 d5/2 | r/2 f#5/2 a5/2 e5/2 | f#5/4 d5/2 c#5/2 | b4/3 d5 e5/4 | r/2 g5/2 e5/2 d5/2 |
        f#5/4 d5/2 c#5/2 | d5/3 f#5 b5/4 | a5/4 g5/2 f#5/2 | b4/3 d5 f#5/4 | g5/4 f#5/2 e5/2 | b4/3 e5 g5/4 | e5/4 d5/2 b4/2 | a4/3 d5 e5/4 |
        b5/3 a5 f#5/2 d5/2 | a5/4 b5/2 d6/2 | c#6/3 b5 a5/2 e5/2 | f#5/4 e5/2 c#5/2 | b4/2> f#5 e5 f#5 b5 a5 f#5 | d6/3 c#6 b5/4 | a5/3 f#5 e5/2 c#5/2 | e5/4 f#5/2 a5/2 |
        g5/3 f#5 d5/2 b4/2 | e5/4 f#5/2 g5/2 | b5/3 a5 f#5/2 d5/2 | a5/4 b5/4 | f#5/3 e5 c#5/2 a4/2 | d5/4 e5/2 f#5/2 | e5/3 d5 b4/2 a4/2 | b4/4 e5/4 |""")
    s.play(pn, piano, mm, gate=1.3, tone=.75)
    vo = s.ch("voice", lu=-5, pan=.12, eq=[("hp", 260)], rev={"hall": .4}, jit=10)
    s.play(vo, voice, [x for x in mm if 64 <= x[0] < 128], gate=1.02, vow="u", to="a", a=.09, r=.3, voices=3, cents=9)
    a1 = s.ch("line16", lu=-8, pan=-.4, eq=[("hp", 220), ("lp", 4500)], rev={"hall": .2}, dly=(.75, .4, .2), duck=.3, vj=.04)
    a2 = s.ch("line12", lu=-11, pan=.4, eq=[("hp", 300)], rev={"hall": .25}, dly=(1.0, .35, .18), duck=.25, vj=.04)
    a3 = s.ch("line10", lu=-11, pan=.05, eq=[("hp", 500)], rev={"hall": .4}, vj=.04)
    prev = {}
    for i in range(32 * 16):
        b = i * .25
        c = chord_at(P, b + .01)
        sw = .5 + .5 * np.sin(TAU * i / 128 - 1.2)
        j = i % 64
        for ch_, L, od, lo, hi, n, fn, kw, st0 in ((a1, 16, [0, 1, 2, 3, 4, 3, 2, 1, 0, 2, 1, 3, 5, 3, 2, 1], 57, 71, 4, synpluck, dict(fc=1400 + 2600 * sw, voices=2, d=.14), 0),
                                                   (a2, 12, [0, None, 2, 1, None, 3, 2, None, 4, 3, None, 1], 64, 78, 4, synpluck, dict(shape=1, fc=1800 + 1500 * (1 - sw), d=.1, pw=.3), 128),
                                                   (a3, 10, [0, None, None, 1, None, 2, None, None, 3, None], 74, 88, 3, softbell, dict(t60=1.4), 256)):
            if i < st0:
                continue
            o = od[(j % L)]
            if o is None:
                continue
            key = (id(ch_), c.name)
            vs = voicing(c, lo, hi, n, prev.get(id(ch_)), True)
            prev[id(ch_)] = vs
            q, r = divmod(o, len(vs))
            s.play(ch_, fn, [(b, [vs[r] + 12 * q], .25, .78 if j % L == 0 else .55, "")], **kw)
    pd = s.ch("pad", lu=-8, eq=[("hp", 140)], fx=[lambda x: chorus(x, .25, .003, .015, .5)], rev={"hall": .3}, duck=.4, width=1.3)
    s.comp(pd, pad, P, "x" + "-" * 31, 0, 32, 54, 71, 4, .6, 1.02, fc=1500, voices=6, cents=13, a=.9, r=1.3)
    ba = s.ch("bass", lu=-4, eq=[("hp", 34)], duck=.45, jit=2)
    s.bass(ba, subb, P, "R/6 R/2 R/4 5/2 8/2", 0, 16, unit=.25, lo=31, hi=43, h=.3)
    s.bass(ba, subb, P, "R/1.5' R/.5' ./1 R/1' ./1 R/1' 8/1' 5/1'", 16, 16, unit=.5, lo=31, hi=43, h=.35)
    k = s.ch("kick", lu=-4, chk=False)
    s.dr(k, kick, "X...X...X...X...", 0, 32, kick=True, f0=50, dec=.24, click=.2, drive=1.6)
    sn = s.ch("snap", lu=-11, chk=False, rev={"hall": .25, "room": .2}, jit=4)
    s.dr(sn, snap, "....x.......x...", 0, 32)
    s.dr(sn, rim, ".......o..o.....", 8, 24, v=.6)
    h = s.ch("hat", lu=-17, pan=.25, chk=False, jit=3)
    s.dr(h, hat, "..x...x...x...x.", 4, 12, dec=.045)
    s.dr(h, hat, "o.x.o.xoo.x.o.xo", 16, 16, dec=.04)
    s.dr(h, shaker, "oxoxoxoxoxoxoxox", 8, 24, v=.6)
    s.cut(["kick", "snap", "hat", "line12"], [(126, 128)])  # 收一口气，再接回开头的稀疏
    # Boss 加强层：断崖
    s.slam("X.....X...X.....|X..X..X...X.X.X.", f=48, rev={"room": .15, "hall": .12})
    s.riff(P, "R R ./1 R R b/1 ./1 R R ./1 R 5/1 ./1 t/1 b/1 R", [(sbass, 30, 43, 1, dict(fc=1400, voices=2, cents=14, res=.4, d=.14)), (strings, 42, 55, .6, dict(a=.008, r=.05, low=True, voices=5))], sat=2.0, gate=.8)
    s.clus(P, voice, "X-------........|X-------X---X---", lu=-4, lo=50, iv=(0, 6, 12), vow="o", to="a", a=.03, r=.3, voices=5, vib=.1, rev={"hall": .25})
    dn = s.ch("Bdrone", "boss", lu=-7, eq=[("hp", 100), ("lp", 3500)], rev={"hall": .2}, chk=False)
    s.drone(dn, strings, P, 42, 54, 2, trem=.5, trem_r=11)
    ar = s.ch("Bwob", "boss", lu=-7, pan=-.2, eq=[("hp", 280), ("lp", 4500)], rev={"hall": .15}, dly=(.75, .3, .15), vj=.04)
    s.wob(ar, synpluck, P, lo=66, hi=78, v=.8, gate=.8, fc=3000, res=.3, voices=3, cents=14, pat=(0, 1, 0, 2, 0, 1, 0, 1), rest="xxxxxxxxxxxx....")
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3, "hall": .1}, jit=2)
    s.dr(bs, gated_snare, "....X.......X...")
    return s


def neon():
    """霓虹夜：synthwave。大锯齿低音、门限混响军鼓、十六分琶音、主奏像路灯一盏盏滑过去"""
    s = Song("neon", 112, 32, seed=154, key="升 C 小调", name="霓虹夜", rev={"hall": dict(t60=2.2, bright=.55)})
    A = "C#m | A | C#m7/E | G#m7 | C#m | A | C#m7/E | G#m7 |"
    B = "F#m9 | A^7 | C#m7 | B | F#m9 | A^7 | G#7sus | G#7 |"
    C = "A | B | C#m | E/G# | A | B | G#7sus | G#7 |"
    P = s.pr = prog(A + A + B + C)
    ld = s.ch("lead", lu=-3, pan=.04, eq=[("hp", 200), ("pk", 3200, -2.5, .8), ("lp", 5200)], fx=[lambda x: chorus(x, .7, .003, .012, .6)], rev={"hall": .36}, dly=(.75, .4, .24), jit=2)
    s.play(ld, lead, H("""g#5/3> e5 c#5/2 d#5/2 | e5/3 c#5 a4/2 b4/2 | b4/2 e5/2 g#5/3~ f#5 | f#5/3 d#5 b4/2 r/2 | c#5/2> g#5 f#5 g#5 c#6 b5 g#5 | a5/3~ g#5 e5/2 c#5/2 | b4 e5 g#5 b5/3~ g#5/2 | f#5/4 d#5/2 r/2 |
        a5/3 g#5 f#5/2 c#5/2 | e5/3 c#5 a4/2 e5/2 | g#5/3 f#5 e5/2 b4/2 | d#5/3 f#5 b5/4~ | a5/2 a5 g#5 f#5/2 c#6/2~ | c#6/3 b5 a5/2 g#5/2 | g#5/3 f#5 c#5/2 d#5/2 | c5/2 d#5/2 f#5/2 g#5/2 |
        c#6/3> b5 a5/2 e5/2 | d#5/2 f#5/2 b5/3~ f#5 | e6/3> d#6 c#6/2 g#5/2 | b5/3 g#5 e5/4 | a5/2 c#6/2 e6/2 c#6/2 | d#6/3 b5 f#5/2 d#5/2 | c#6/2 g#5/2 f#5/2 g#5/2 | c6/2 d#6/2 g#5/2 r/2 |"""), 8, fc=2000, sub=.6, voices=4, gate=.98)
    be = s.ch("bells", lu=-9, pan=-.3, eq=[("lp", 3200)], rev={"hall": .35}, dly=(.75, .4, .25), jit=3)
    s.play(be, lambda m, d, v, **k: fm(m, d, v, ratio=3.5, idx=1.6, idx_d=.25, idx_s=.02, d=.9, s=.02, r=.4), H("""r/2 g#5 c#6 e6/2 c#6 g#5 | r/2 e5 a5 c#6/2 a5 e5 | r/2 g#5 b5 e6/2 b5 g#5 | r/2 f#5 b5 d#6/2 b5 f#5 | r/2 g#5 c#6 e6/2 c#6 g#5 | r/2 e5 a5 c#6/2 a5 e5 | r/2 g#5 b5 e6/2 b5 g#5 | r/2 f#5 b5 d#6/4 |"""), 0, oct=-1)
    ar = s.ch("arp", lu=-8, pan=.35, eq=[("hp", 260)], rev={"hall": .12}, dly=(.75, .3, .14), duck=.4, vj=.03)
    s.arp(ar, synpluck, P, [0, 1, 2, 3, 4, 3, 2, 1], 0, 32, .25, 61, 75, 3, .62, .8, acc=[1, .6, .75, .65], fc=3400, shape=1, pw=.35)
    pd = s.ch("pad", lu=-7, eq=[("hp", 170)], fx=[lambda x: chorus(x, .4, .003, .012, .6)], rev={"hall": .25}, duck=.55, width=1.25)
    s.comp(pd, pad, P, "x---------------", 0, 32, 54, 71, 4, .62, 1.02, fc=2100, voices=6, cents=15, a=.12, r=.6)
    ba = s.ch("bass", lu=-3, eq=[("hp", 36)], sat=1.5, duck=.45, vj=.03)
    s.bass(ba, sbass, P, "R/2' R/1' 8/1'", 0, 24, unit=.25, lo=32, hi=44, fc=1300, voices=2, cents=10, d=.14)
    s.bass(ba, sbass, P, "R R 8 R", 24, 8, unit=.25, lo=32, hi=44, fc=1500, gate=.7, voices=2, cents=10, d=.12)
    k = s.ch("kick", lu=-5, chk=False)
    s.dr(k, kick, "X...X...X...X...", 0, 32, kick=True, f0=50, dec=.24, drive=1.8)
    sn = s.ch("snare", lu=-5, chk=False, eq=[("pk", 3000, -2, .8)], rev={"hall": .06})
    s.dr(sn, gated_snare, "....X.......X...", 0, 32)
    tm = s.ch("tom", lu=-10, chk=False, rev={"hall": .15})
    for b0 in (7, 15, 23, 31):
        for i, (o, f, p) in enumerate(((2.5, 175, -.5), (2.75, 175, -.5), (3, 135, 0), (3.25, 135, 0), (3.5, 98, .5), (3.75, 98, .5))):
            s.hit(tm, tom(.85, f, .26), b0 * 4 + o, pan=p)
    h = s.ch("hat", lu=-16, pan=.2, chk=False, jit=2)
    s.dr(h, hat, "xoxoxoxoxoxoxoxo", 0, 32, dec=.03)
    s.dr(h, ohat, "..x...x...x...x.", 16, 16, dec=.12, v=.8)
    cr = s.ch("cym", lu=-14, chk=False, rev={"hall": .2})
    s.hits(cr, crash, [0, 32, 64, 96], .9)
    cr.put(s.sec(64) - 1.8, revcym(.8, 1.8))
    # Boss 加强层：红灯
    s.slam("X.....X...X.....|X.....X...X.X.X.", f=50, rev={"hall": .08, "room": .12})
    s.riff(P, "R R b/1 R R ./1 R R 7/1 R R b/1 ./1 t/1 5/1 b/1", [(sbass, 32, 44, 1, dict(fc=2000, res=.5, voices=3, cents=18, d=.12)), (lambda m, d, v, **k: eguitar(m, d, v, gain=12, tone=1900, fifth=True), 32, 44, .5, {})], sat=2.2, gate=.8, eq=[("hp", 36), ("pk", 3000, -4, .8), ("lp", 6000)])
    s.clus(P, lead, "X--X--X-........|X-----------....", lu=-3, lo=54, iv=(0, 6, 7, 12), fc=2600, voices=5, cents=18, vib=0, shape=0, rev={"hall": .2}, eq=[("hp", 150), ("lp", 4500)])
    ar = s.ch("Bwob", "boss", lu=-7, pan=.2, eq=[("hp", 280), ("lp", 4200)], rev={"hall": .12}, dly=(.75, .3, .15), vj=.03)
    s.wob(ar, synpluck, P, lo=66, hi=78, v=.8, gate=.8, fc=2800, res=.35, voices=2, pat=(0, 0, 1, 0, 2, 0, 1, 0), rest="xxxxxxxxxxxxxx..")
    bs = s.ch("Bsnare", "boss", lu=-9, chk=False, rev={"room": .3})
    s.dr(bs, snare, "....X.......X...|....X.......X.xx", f=170, dec=.16)
    return s


def micro():
    """显微切片：半拍感 IDM。水泡和颗粒当鼓，音高全落在和弦里；软铃唱主旋律"""
    s = Song("micro", 132, 32, seed=165, key="降 E 利底亚", name="显微切片", rev={"hall": dict(t60=1.9, bright=.6), "room": dict(t60=.4)})
    P = s.pr = prog("Eb^7#11|%|Gm9|%|Cm9|%|Dm7|%|Eb^7#11|%|Bb^9|%|Cm9|%|F9sus|%|Gm9|%|Eb^9|%|Bb^9|%|F6|%|Cm9|%|Dm7|%|Eb^7#11|%|F9sus|%")
    ld = s.ch("lead", lu=-1, pan=.06, eq=[("hp", 220), ("lp", 5000)], rev={"hall": .3}, dly=(.75, .4, .24), jit=6)
    mm = H("""r/2 g5/2 a5/2 d6/2 | bb5/6 r/2 | r/2 f5/2 a5/2 d5/2 | bb4/3 d5/5 | r/2 eb5/2 g5/2 d6/2 | c6/3 bb5/3 g5/2 | a5/4 f5/2 c5/2 | d5/6 r/2 |
        eb5/2> bb5 a5 bb5 eb6 d6 bb5 | g5/4 a5/4 | f5/3 d5 c5/2 a4/2 | bb4/2 c5/2 d5/2 f5/2 | g5/3 eb5 d5/2 bb4/2 | c5/4 eb5/2 g5/2 | f5/3 g5 bb5/2 c6/2 | g5/4 f5/2 r/2 |
        d6/3 bb5 a5/2 f5/2 | g5/4 a5/2 bb5/2 | g5/3 f5 d5/2 bb4/2 | f5/4 g5/2 d5/2 | d5 f5 a5 c6/3 a5/2 | bb5/4 a5/2 f5/2 | a5/3 f5 d5/2 c5/2 | c5/4 d5/2 f5/2 |
        eb5/2 g5/2 bb5/2 d6/2 | c6/4 bb5/2 g5/2 | f5/3 a5 c6/2 a5/2 | d5/4 r/4 | eb5 g5 a5 d6 bb5/2 g5/2 | a5/4 g5/4 | f5/2 g5/2 c6/2 bb5/2 | g5/4 c5/2 r/2 |""")
    s.play(ld, softbell, mm, t60=2.2)
    s.play(ld, lambda m, d, v, **k: fm(m, d, v, 2.0, 1.1, .35, .1, d=.9, s=.15, r=.25), mm, gain=.55)
    fl = s.ch("shadow", lu=-9, pan=-.25, rev={"hall": .35}, jit=8)
    s.play(fl, voice, [x for x in mm if x[0] >= 64], 0, oct=-1, vow="u", a=.08, r=.25, voices=3)
    # 颗粒分解和弦：随机跳八度、随机漏拍、偶尔连打（种子固定，每次生成一样）
    gr = s.ch("grains", lu=-10, pan=0, eq=[("hp", 250), ("lp", 4200)], rev={"hall": .2, "room": .15}, dly=(.375, .3, .16), vj=.1)
    for i in range(32 * 16):
        if (i // 16) % 4 != 3 and s.rng.random() < (.25 if i % 4 else .7):  # 每四小节留一小节空
            c = chord_at(P, i * .25 + .01)
            q = 63 + (c.pcs[int(s.rng.integers(len(c.pcs)))] - 63) % 12 + 12 * int(s.rng.integers(0, 2))
            n = int(s.rng.choice([1, 1, 1, 1, 1, 2, 3, 4])) if i % 8 > 3 else 1
            pn = s.rng.uniform(-.8, .8)
            for j in range(n):
                x = fm(q, .05, .75 - j * .1, s.rng.choice([1, 2, 3, 5]), 1.8, .03, 0, d=.08, s=0, r=.06)
                gr.put(s.sec(i * .25 + j * .25 / n), x, 1, pn)
    pd = s.ch("pad", lu=-9, eq=[("hp", 160)], fx=[lambda x: chorus(x, .3, .003, .013, .5)], rev={"hall": .3}, duck=.4, width=1.3)
    s.comp(pd, pad, P, "x" + "-" * 31, 0, 32, 55, 72, 4, .55, 1.02, fc=1700, voices=5, cents=12, a=.7, r=1.0)
    ba = s.ch("bass", lu=-3, eq=[("hp", 32)], jit=2)
    s.bass(ba, subb, P, "R/5 ./1 8/1' ./1 R/3 ./1 5/2 7/1' R/1'", 0, 32, unit=.25, lo=31, hi=43, h=.45)
    k = s.ch("kick", lu=-5, chk=False)
    s.dr(k, kick, "X.....x.X.......|X.....x.X..x....", 0, 32, kick=True, f0=50, dec=.24, drive=1.9)
    sn = s.ch("snare", lu=-7, chk=False, rev={"room": .3, "hall": .08}, jit=2)
    s.dr(sn, snare, "........X......o|........X...o.xo", 0, 32, f=215, dec=.1)
    s.dr(sn, clap, "........x.......", 8, 24, dec=.06, f=1500)
    bb = s.ch("bubble", lu=-12, pan=0, chk=False, eq=[("lp", 3500)], rev={"hall": .2}, dly=(.5, .25, .12))
    for bar in range(32):  # 水泡
        for b in (0.5, 1.25, 1.5, 2.75, 3.25, 3.5):
            if s.rng.random() < .45:
                c = chord_at(P, bar * 4 + b)
                q = 60 + (c.pcs[int(s.rng.integers(len(c.pcs)))] - 60) % 12 + 12 * int(s.rng.integers(2))
                s.hit(bb, drop(.8, float(mf(q)), 1.0, .035), bar * 4 + b, pan=s.rng.uniform(-.7, .7))
    gl = s.ch("glitch", lu=-17, pan=0, chk=False, eq=[("lp", 7500)], rev={"room": .25})
    for bar in range(32):
        for st0 in range(16):
            r = s.rng.random()
            b = bar * 4 + st0 * .25
            pn = s.rng.uniform(-.8, .8)
            if r < .34:
                s.hit(gl, hat(.7 if st0 % 4 == 2 else .45, .018), b, pan=pn * .5)
            elif r < .39:
                n = int(s.rng.choice([3, 4, 6]))
                for j in range(n):
                    s.hit(gl, grain(.5 + .1 * j, 1500 + 700 * j, .015, 4), b + j * .25 / n, pan=pn)
            elif r < .42:
                s.hit(gl, zap(.5, 3800, 300, .05), b, pan=pn)
            elif r < .46:
                s.hit(gl, crush(rim(.7), 4, 6), b, pan=pn)
    # Boss 加强层：培养皿翻了
    s.slam("X.......X.....X.|X.......X...X.X.", f=48, bright=.7)
    s.riff(P, "R/4 ./2 b/2 R/3 t/1 5/2 b/2", [(lambda m, d, v, **k: fm(m, d, v, 1.0, 5.0, .12, .15, d=.3, s=.5, r=.03), 31, 43, 1, {}), (sbass, 31, 43, .8, dict(fc=1300, res=.4))], sat=2.0, gate=.85, eq=[("hp", 36), ("lp", 4500)])
    s.clus(P, pad, "X-----------....|................", lu=-5, lo=53, iv=(0, 6, 11, 12), fc=1800, voices=5, cents=20, a=.03, r=.3, rev={"hall": .2})
    al = s.ch("Bacid", "boss", lu=-5, pan=-.1, eq=[("hp", 220), ("lp", 4200)], sat=1.5, rev={"room": .15}, dly=(.75, .3, .16), vj=.04)
    s.wob(al, synpluck, P, lo=58, hi=70, v=.85, gate=.8, fc=2600, res=.6, voices=1, d=.1, pat=(0, 0, 1, 0, 2, 0, 1, 0), rest="xx.xx.xxxx.xx...")
    bs = s.ch("Bbreak", "boss", lu=-9, chk=False, rev={"room": .25}, jit=2, eq=[("lp", 7000)])
    s.dr(bs, snare, "........X......x|........X..x..xx", f=200, dec=.13)
    for bar in range(7, 32, 8):  # 连打加花
        for j in range(12):
            s.hit(bs, snare(.35 + .05 * j, 230 + 14 * j, .05), bar * 4 + 3 + j / 12)
    return s


SONGS = [riso, infra, topo, neon, micro]
