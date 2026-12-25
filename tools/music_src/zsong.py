# 《砸屋》编曲框架：谱子 → 环形音轨 → 两层（base 平时 / boss 打 Boss 时叠加）混音。
# 谱子写法见 mel()；和弦进行写法见 prog()；鼓点用字符串格子。
import re
import numpy as np
from zsynth import *
import zsynth as Z

NOTE = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}
QUAL = {
    "": [0, 4, 7], "m": [0, 3, 7], "5": [0, 7], "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "69": [0, 4, 7, 9, 14],
    "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "^7": [0, 4, 7, 11], "m^7": [0, 3, 7, 11], "m7b5": [0, 3, 6, 10], "dim7": [0, 3, 6, 9], "dim": [0, 3, 6],
    "9": [0, 4, 7, 10, 14], "m9": [0, 3, 7, 10, 14], "^9": [0, 4, 7, 11, 14], "add9": [0, 4, 7, 14], "madd9": [0, 3, 7, 14], "m11": [0, 3, 7, 10, 14, 17],
    "sus4": [0, 5, 7], "sus2": [0, 2, 7], "7sus": [0, 5, 7, 10], "9sus": [0, 5, 7, 10, 14], "7#9": [0, 4, 7, 10, 15], "7b9": [0, 4, 7, 10, 13], "13": [0, 4, 10, 14, 21],
    "^7#11": [0, 4, 7, 11, 18], "7#11": [0, 4, 7, 10, 18], "9#11": [0, 4, 10, 14, 18], "aug": [0, 4, 8], "7#5": [0, 4, 8, 10], "9#5": [0, 4, 8, 10, 14], "7b13": [0, 4, 7, 10, 20],
}


def note(s):
    m = re.fullmatch(r"([a-g])([#b]*)(-?\d)", s)
    if not m:
        raise ValueError("看不懂的音名：" + s)
    return 12 * (int(m[3]) + 1) + NOTE[m[1]] + m[2].count("#") - m[2].count("b")


def mel(s, unit=0.5, bar=None, at=0.0, vel=0.8, tr=0):
    """旋律谱：'a4/2 c5 r e5+g5/1.5 | ...'。/后面是几个 unit；r 休止；+ 叠音；
    后缀 > 重音 ' 断奏 ~ 从上个音滑进来 * 装饰音 v 弱。| 处检查小节长度对不对。返回 [(拍, [音], 拍长, 力度, 标记)]"""
    out = []
    p = 0.0
    for tok in s.replace("|", " | ").split():
        if tok == "|":
            if bar and abs(p / bar - round(p / bar)) > 1e-6:
                raise ValueError("小节长度不对：到 %.3f 拍，附近 %s ：%s" % (p, tok, s[:60]))
            continue
        fl = ""
        while tok[-1] in ">'~*v^":
            fl += tok[-1]
            tok = tok[:-1]
        ln = 1.0
        if "/" in tok:
            tok, q = tok.split("/", 1)
            ln = eval(q) if "/" in q else float(q)
        d = ln * unit
        if tok != "r":
            v = vel + (0.17 if ">" in fl else 0) - (0.25 if "v" in fl else 0)
            out.append((at + p, [note(x) + tr for x in tok.split("+")], d * (0.45 if "'" in fl else 1.0), min(v, 1.0), fl))
        p += d
    if bar and abs(p / bar - round(p / bar)) > 1e-6:
        raise ValueError("结尾小节长度不对：共 %.3f 拍：%s" % (p, s[:60]))
    return out


def length(s, unit=0.5):
    p = 0.0
    for tok in s.replace("|", " | ").split():
        if tok != "|":
            q = tok.rstrip(">'~*v^").split("/", 1)
            p += (float(eval(q[1])) if len(q) > 1 else 1.0) * unit
    return p


class Chord:
    def __init__(s, name):
        s.name = name
        m = re.fullmatch(r"([A-G][#b]?)([^/]*)(?:/([A-G][#b]?))?", name)
        if not m or m[2] not in QUAL:
            raise ValueError("看不懂的和弦：" + name)
        pc = lambda x: (NOTE[x[0].lower()] + x.count("#") - x.count("b")) % 12
        s.root = pc(m[1])
        s.iv = QUAL[m[2]]
        s.bass = pc(m[3]) if m[3] else s.root
        s.pcs = [(s.root + i) % 12 for i in s.iv]

    def third(s):
        for i in (3, 4, 5, 2):
            if i in s.iv:
                return i
        return 7

    def fifth(s):
        for i in (7, 6, 8):
            if i in s.iv:
                return i
        return 7

    def sev(s):
        for i in (10, 11, 9):
            if i in s.iv:
                return i
        return 12


def prog(s, beats=4, at=0.0):
    """'Am7 | Dm9 G7 | F^7:3 E7:1' → [(拍, 拍长, Chord)]；% 重复上一小节"""
    out = []
    p = at
    last = None
    for b in s.split("|"):
        t = b.split()
        if not t:
            continue
        if t == ["%"]:
            t = last
        last = t
        free = [x for x in t if ":" not in x]
        used = sum(float(x.split(":")[1]) for x in t if ":" in x)
        for x in t:
            if ":" in x:
                n, d = x.split(":")
                d = float(d)
            else:
                n, d = x, (beats - used) / len(free)
            out.append((p, d, Chord(n)))
            p += d
    return out


def triads(pr):
    """去掉色彩音，只留三和弦（给低声部和节奏伴奏用，免得糊）"""
    out = []
    for b, d, c in pr:
        x = Chord(c.name)
        x.iv = [i for i in x.iv if i in (0, 2, 3, 4, 5, 6, 7, 8)][:3] if len(x.iv) > 2 else x.iv
        x.pcs = [(x.root + i) % 12 for i in x.iv]
        out.append((b, d, x))
    return out


def chord_at(pr, beat):
    for b, d, c in pr:
        if b - 1e-6 <= beat < b + d - 1e-6:
            return c
    return pr[-1][2]


def voicing(c, lo, hi, n=4, prev=None, noroot=False):
    """在 [lo,hi] 里挑 n 个和弦音，尽量贴着上一个和弦（平滑连接）"""
    pcs = list(dict.fromkeys(c.pcs))
    if noroot and len(pcs) > 3:
        pcs = [p for p in pcs if p != c.root]
    if len(pcs) > n:  # 去掉五音，留三七音和色彩音
        f = (c.root + c.fifth()) % 12
        pcs = [p for p in pcs if p != f] if len(pcs) - 1 >= n else pcs
        pcs = pcs[:1] * 0 + pcs[-n:] if len(pcs) > n else pcs
    best, bs = None, 1e9
    import itertools
    cand = [m for m in range(lo, hi + 1) if m % 12 in pcs]
    # 起始音逐个试，往上按紧凑排列叠
    for i in range(len(cand)):
        v = []
        j = i
        seen = set()
        while j < len(cand) and len(v) < min(n, len(pcs)):
            if cand[j] % 12 not in seen:
                v.append(cand[j])
                seen.add(cand[j] % 12)
            j += 1
        if len(v) < min(n, len(pcs)):
            continue
        mid = np.mean(v)
        s = abs(mid - (np.mean(prev) if prev else (lo + hi) / 2)) + 0.1 * abs(mid - (lo + hi) / 2)
        if prev:
            s += 0.5 * np.mean([min(abs(x - y) for y in prev) for x in v])
        for x, y in itertools.combinations(v, 2):
            if abs(x - y) == 1:
                s += 1.5
        if s < bs:
            best, bs = v, s
    if best is None:
        best = cand[:n]
    return best


BASE_DUCK = 10 ** (-7.0 / 20)  # 打 Boss 时平时层降低的量，和 fx/music.gd 里的 BASE_DUCK_DB 对应
VEL = {"X": 1.0, "x": 0.78, "o": 0.48, ",": 0.3}


class Channel:
    def __init__(s, song, name, layer, lu, pan=0.0, eq=(), rev=None, dly=None, fx=(), duck=0.0, width=1.0, jit=0.0, vj=0.06, sat=0.0, chk=True):
        s.song, s.name, s.layer, s.lu, s.pan, s.eq, s.rev, s.dly, s.fx = song, name, layer, lu, pan, list(eq), rev or {}, dly, list(fx)
        s.duck, s.width, s.jit, s.vj, s.sat, s.chk = duck, width, jit, vj, sat, chk
        s.buf = np.zeros((2, song.N))
        s.notes = []
        s.cache = {}
        s.auto = None

    def put(s, sec, x, g=1.0, pan=0.0):
        N = s.song.N
        i = int(round(sec * SR)) % N
        y = panst(x, np.clip(pan, -1, 1)) * g
        p = 0
        L = y.shape[1]
        while p < L:
            m = min(L - p, N - i)
            s.buf[:, i:i + m] += y[:, p:p + m]
            p += m
            i = 0


class Song:
    def __init__(s, id, bpm, bars, beats=4, swing=0.5, sw=0.5, seed=1, key="", name="", lufs_db=-16.5, boss_db=-14.9, rev=None, warm=0.0, tilt=0.0):
        s.warm, s.tilt = warm, tilt
        s.id, s.bpm, s.bars, s.beats, s.swing, s.sw, s.key, s.name = id, bpm, bars, beats, swing, sw, key, name
        s.N = sfft.next_fast_len(int(round(bars * beats * 60 / bpm * SR)), real=True)  # 凑成好算的长度，速度只差万分之几
        s.spb = s.N / SR / (bars * beats)
        s.chs = {}
        s.target, s.boss_target = lufs_db, boss_db
        s.revs = {"room": dict(t60=0.7, pre=0.004, bright=0.5, size=0.5, seed=11), "hall": dict(t60=2.4, pre=0.022, bright=0.4, size=1.0, seed=12), "plate": dict(t60=1.4, pre=0.01, bright=0.65, size=0.7, seed=13)}
        for k, v in (rev or {}).items():
            s.revs[k] = {**s.revs.get(k, {}), **v}
        s.rng = np.random.default_rng(seed)
        s.kicks = {"base": [], "boss": []}
        s.master_eq = []
        s.master_fx = []
        s.boss_fx = []
        s.has_boss = True  # 封面、漫画这类曲子没有加强层
        s.pr = []
        s.seed = seed
        reseed(seed)

    # ---- 时间
    def sec(s, beat):
        u = s.sw
        if s.swing != 0.5:
            k = np.floor(beat / u + 1e-9)
            f = beat / u - k
            f = f / 0.5 * s.swing if f < 0.5 else s.swing + (f - 0.5) / 0.5 * (1 - s.swing)
            beat = (k + f) * u
        return beat * s.spb

    def ch(s, name, layer="base", lu=-8, **k):
        s.chs[name] = c = Channel(s, name, layer, lu, **k)
        return c

    def human(s, c, v):
        dt = s.rng.normal(0, c.jit / 1000) if c.jit else 0.0
        return np.clip(dt, -0.02, 0.02), v * (1 + s.rng.normal(0, c.vj) if c.vj else 1)

    # ---- 音高类
    def play(s, c, inst, notes, at=0, gain=1.0, gate=0.92, oct=0, strum=0.0, pan=0.0, grace=2, spread=0.0, **kw):
        """notes 是 mel() 的结果；at 是第几小节（0 起）"""
        prev = None
        for b, ps, d, v, fl in notes:
            beat = b + at * s.beats
            t0 = s.sec(beat)
            t1 = s.sec(beat + d)
            dt, v2 = s.human(c, v)
            for i, m in enumerate(ps):
                m = m + 12 * oct
                k = dict(kw)
                if "~" in fl and prev is not None:
                    k["frm"] = prev[min(i, len(prev) - 1)] + 12 * oct
                if "*" in fl:
                    g = inst(m + grace, 0.07, min(v2 * 0.75, 1), **{q: w for q, w in kw.items()})
                    c.put(t0 + dt - 0.055, g, gain, pan)
                x = inst(m, max((t1 - t0) * gate, 0.03), min(max(v2, 0.05), 1), **k)
                c.put(t0 + dt + i * strum, x, gain, pan + spread * (i / max(len(ps) - 1, 1) - 0.5) * 2 * (len(ps) > 1))
                c.notes.append((beat, d, m))
            prev = ps

    def comp(s, c, inst, pr, pat, at=0, bars=None, lo=52, hi=70, n=4, v=0.75, gate=0.9, strum=0.0, grid=None, noroot=False, spread=0.3, start=None, **kw):
        """和弦伴奏：pat 是一小节（或几小节）的格子，x 弹 - 延续 . 停"""
        pat = pat.replace(" ", "").replace("|", "")
        grid = grid or 4
        step = 1.0 / grid
        bars = bars or s.bars - at
        P = len(pat)
        prev = start
        vc = {}
        tot = int(round(bars * s.beats * grid))
        for i in range(tot):
            ch = pat[i % P]
            if ch in VEL:
                L = 1
                while i + L < tot and pat[(i + L) % P] == "-":
                    L += 1
                beat = at * s.beats + i * step
                co = chord_at(pr, beat + 1e-4)
                vs = voicing(co, lo, hi, n, prev, noroot)
                prev = vs
                s.play(c, inst, [(beat, vs, L * step, v * VEL[ch] / 0.8, "")], 0, gate=gate, strum=strum, spread=spread, **kw)

    def arp(s, c, inst, pr, order, at=0, bars=None, step=0.25, lo=55, hi=80, n=4, v=0.7, gate=0.9, acc=None, pan=0.0, panw=0.0, skip=None, noroot=False, **kw):
        """分解和弦。order 是下标序列（可超出 n，自动升八度）；acc 是力度循环"""
        bars = bars or s.bars - at
        prev = None
        cur = None
        tot = int(round(bars * s.beats / step))
        for i in range(tot):
            beat = at * s.beats + i * step
            co = chord_at(pr, beat + 1e-4)
            if co is not cur:
                prev = voicing(co, lo, hi, n, prev, noroot)
                cur = co
            o = order[i % len(order)]
            if o is None or (skip and skip(i)):
                continue
            q, r = divmod(o, len(prev))
            m = prev[r] + 12 * q
            a = v * (acc[i % len(acc)] if acc else 1.0)
            s.play(c, inst, [(beat, [m], step, a, "")], 0, gate=gate, pan=pan + panw * np.sin(i * 0.9), **kw)

    def bass(s, c, inst, pr, pat, at=0, bars=None, lo=28, hi=43, v=0.85, gate=0.9, unit=0.5, **kw):
        """贝斯：R 根音 3 5 7 八度8 低五度L c/C 半音从下/上接近下一个根音 .休止；'R/1.5 5 8>' 循环铺满"""
        bars = bars or s.bars - at
        toks = pat.replace("|", " ").split()
        seq = []
        for t in toks:
            fl = ""
            while t[-1] in ">'~v":
                fl += t[-1]
                t = t[:-1]
            q = t.split("/")
            seq.append((q[0], (float(q[1]) if len(q) > 1 else 1.0) * unit, fl))
        beat = 0.0
        end = bars * s.beats
        i = 0
        prev = None
        while beat < end - 1e-6:
            k, d, fl = seq[i % len(seq)]
            i += 1
            b0 = at * s.beats + beat
            co = chord_at(pr, b0 + 1e-4)
            root = lo + (co.bass - lo) % 12
            nx = chord_at(pr, (b0 + d + 1e-4) % (s.bars * s.beats))
            nr = lo + (nx.bass - lo) % 12
            m = {"R": root, "3": root + co.third(), "5": root + co.fifth(), "7": root + co.sev(), "8": root + 12, "L": root + co.fifth() - 12, "c": nr - 1, "C": nr + 1, "9": root + 14, "6": root + 9, "4": root + 5, "2": root + 2, "b": root + 1, "t": root + 6, "-7": root - 2 if 10 in co.iv else root - 1}.get(k)
            if m is not None:
                while m > hi + 7:
                    m -= 12
                while m < lo - 5:
                    m += 12
                vv = v + (0.12 if ">" in fl else 0) - (0.25 if "v" in fl else 0)
                kk = dict(kw)
                if "~" in fl and prev is not None:
                    kk["frm"] = prev
                s.play(c, inst, [(b0, [m], d * (0.4 if "'" in fl else 1), min(vv, 1), "")], 0, gate=gate, **kk)
                prev = m
            beat += d

    # ---- Boss 的“凶”：不靠更密，靠更重、更不协和
    def drone(s, c, inst, pr, lo=36, hi=48, every=2, v=0.8, second=1, **kw):
        """低音持续 + 上面压一个小二度慢慢涨起来的“脏”和声，每 every 小节涨一次"""
        for bar in range(0, s.bars, every):
            b0 = bar * s.beats
            co = chord_at(pr, b0 + .01)
            r = lo + (co.bass - lo) % 12
            L = every * s.beats
            s.play(c, inst, [(b0, [r], L, v * .8, "")], 0, gate=.98, **kw)
            s.play(c, inst, [(b0 + L * .5, [r + 12 + second], L * .5, v, "")], 0, gate=.95, **{**kw, "a": L * .5 * s.spb * .85})

    def wob(s, c, inst, pr, step=0.25, lo=64, hi=78, v=0.7, pat=(0, 1, 0, 1, 0, 1, 2, 1), rest=None, **kw):
        """五度音和它上面的小二度来回磨（5-b6-5-b6），惊悚片式的不安"""
        n = int(round(s.bars * s.beats / step))
        for i in range(n):
            if rest and rest[i % len(rest)] == ".":
                continue
            b = i * step
            co = chord_at(pr, b + .01)
            q = lo + (co.root + co.fifth() - lo) % 12
            m = q + (0, 1, 3)[pat[i % len(pat)]]
            s.play(c, inst, [(b, [m], step, v * (1.0 if i % 4 == 0 else .68), "")], 0, **kw)

    def cut(s, names, spans):
        """把某些轨在指定拍段里掐掉（停顿、留白、“砰”之前的吸气）。混响和延迟照样拖尾"""
        for a0, b0 in spans:
            i, j = int(s.sec(a0) * SR), int(s.sec(b0) * SR)
            f = int(0.006 * SR)
            g = np.zeros(j - i)
            g[:f] = np.linspace(1, 0, f)
            g[-f:] = np.linspace(0, 1, f)
            for nme in names:
                s.chs[nme].buf[:, i:j] *= g

    def slam(s, pat, lu=-1, f=54, grid=4, boomb=(0,), every=8, rev=None, bright=.5):
        """Boss 重拍轨：重击 + 每 every 小节一次低频坠落"""
        c = s.ch("Bslam", "boss", lu=lu, chk=False, rev=rev or {"room": .18, "hall": .06}, jit=2)
        s.dr(c, slamhit, pat, grid=grid, kick=True, f=f, bright=bright)
        for b in range(0, s.bars, every):
            for o in boomb:
                s.hit(c, boom(.9), (b + o) * s.beats)
        return c

    def riff(s, pr, toks, insts, lu=0, unit=0.25, eq=(), sat=1.6, rev=None, fx=(), gate=.8, name="Briff", pan=0.0):
        """Boss 低音齐奏：几种乐器一起走同一条凶狠的低音线。insts=[(乐器, 音域低, 音域高, 音量, 参数)]"""
        c = s.ch(name, "boss", lu=lu, pan=pan, eq=list(eq) or [("hp", 36), ("pk", 3000, -3, .8)], sat=sat, rev=rev or {"room": .14}, fx=list(fx), jit=3, vj=.04)
        for inst, lo, hi, g, kw in insts:
            s.bass(c, inst, pr, toks, unit=unit, lo=lo, hi=hi, gain=g, **{"gate": gate, **kw})
        return c

    def clus(s, pr, inst, pat, lu=-4, lo=50, iv=(0, 3, 6), name="Bclus", grid=4, eq=(), rev=None, fx=(), gate=.85, v=.92, pan=0.0, **kw):
        """不协和重音：根音上的减三和弦（或给定音程）"""
        c = s.ch(name, "boss", lu=lu, pan=pan, eq=list(eq) or [("hp", 120), ("pk", 3000, -3, .8)], rev=rev or {"room": .25, "hall": .08}, fx=list(fx), jit=4)
        pat = pat.replace(" ", "").replace("|", "")
        tot = int(round(s.bars * s.beats * grid))
        for i in range(tot):
            k = pat[i % len(pat)]
            if k in VEL:
                L = 1
                while i + L < tot and pat[(i + L) % len(pat)] == "-":
                    L += 1
                co = chord_at(pr, i / grid + .01)
                r = lo + (co.root - lo) % 12
                s.play(c, inst, [(i / grid, [r + x for x in iv], L / grid, v * VEL[k], "")], 0, gate=gate, spread=.35, **kw)
        return c

    # ---- 打击类
    def dr(s, c, fn, pat, at=0, bars=None, v=1.0, pan=0.0, grid=4, kick=False, rr=4, every=None, **kw):
        """鼓点格子：X 重 x 中 o 轻 , 鬼音 . 空；grid 每拍几格；pat 自动循环铺满 bars 小节"""
        pat = pat.replace(" ", "").replace("|", "")
        bars = bars or s.bars - at
        tot = int(round(bars * s.beats * grid))
        for i in range(tot):
            k = pat[i % len(pat)]
            if k not in VEL:
                continue
            beat = at * s.beats + i / grid
            dt, vv = s.human(c, VEL[k] * v)
            key = (fn, round(VEL[k], 2), tuple(sorted(kw.items())), int(s.rng.integers(rr)))
            if key not in c.cache:
                c.cache[key] = fn(1.0, **kw)
            c.put(s.sec(beat) + dt, c.cache[key], vv, pan)
            if kick:
                s.kicks[c.layer].append(s.sec(beat))

    def hit(s, c, x, beat, v=1.0, pan=0.0):
        """放一个单独的声音，beat 从 0 起（整首歌的拍数）"""
        c.put(s.sec(beat), x, v, pan)

    def hits(s, c, fn, lst, v=1.0, pan=0.0, **kw):
        for b in lst:
            b, vv = b if isinstance(b, tuple) else (b, 1.0)
            c.put(s.sec(b), fn(1.0, **kw), v * vv, pan)

    # ---- 出成品
    def _duck(s, layer, depth, rel=0.22):
        ks = s.kicks["base"] + (s.kicks["boss"] if layer == "boss" else [])
        t = np.zeros(s.N)
        n = int((rel * 2.2) * SR)
        x = tt(n)
        e = np.where(x < 0.006, x / 0.006, np.exp(-(x - 0.006) / rel * 2.4)) * np.clip((rel * 2.2 - x) / 0.05, 0, 1)
        for k in ks:
            i = int(k * SR) % s.N
            idx = (i + np.arange(n)) % s.N
            t[idx] = np.maximum(t[idx], e)
        return 1 - depth * t

    def bus(s, layer, solo=None):
        out = np.zeros((2, s.N))
        snd = {}
        for c in s.chs.values():
            if c.layer != layer or (solo and c.name not in solo):
                continue
            x = c.buf
            if not np.any(x):
                print("  ! 空轨", c.name)
                continue
            if c.sat:
                x = x / (np.sqrt(np.mean(x[np.abs(x) > 1e-4] ** 2)) + 1e-9) * 0.25
                x = np.tanh(x * c.sat) / c.sat
            if c.eq:
                x = cfilter(x, c.eq)
            for f in c.fx:
                x = f(x)
            if c.dly:
                x = pingpong(x, c.dly[0] * s.spb, c.dly[1], c.dly[2])
            if c.auto is not None:
                x = x * c.auto
            x = widen(x, c.width) if c.width != 1 else x
            l = lufs(x)
            g = 10 ** ((c.lu - l) / 20)
            x = panst(x * g, c.pan)
            if c.duck:
                x = x * s._duck(layer, c.duck)
            c.meas = l
            out += x
            for r, a in c.rev.items():
                snd.setdefault(r, np.zeros((2, s.N)))
                snd[r] += x * a
        for r, x in snd.items():
            kw = s.revs[r]
            x = cfilter(x, [("hp", 220 if r != "room" else 140), ("lp", 9000)])
            out += cconv(x, make_ir(**kw))
        return out

    def tone(s, x, warm=0.0, strength=0.65):
        """按目标音色曲线做柔和的整体均衡：低频够厚、300~2k 不糊、2~5k 给砸击声让位。
        目标是每 1/3 倍频程的相对电平（大致每倍频程 -4 dB，3k 处再挖一点）"""
        N = s.N
        X = sfft.rfft(x, axis=-1, workers=2)
        p = (np.abs(X) ** 2).sum(0)
        f = np.arange(len(p)) * SR / N
        cen = 1000 * 2.0 ** (np.arange(-14, 13) / 3)
        cs = np.concatenate([[0], np.cumsum(p)])
        lv = []
        for c in cen:
            a, b = np.searchsorted(f, [c * 2 ** (-1 / 6), c * 2 ** (1 / 6)])
            lv.append(10 * np.log10(cs[b] - cs[a] + 1e-9))
        lv = np.array(lv) - 10 * np.log10(p.sum())
        lv = np.convolve(np.pad(lv, 2, "edge"), [.12, .22, .32, .22, .12], "valid")
        tg = np.interp(np.log2(cen), np.log2([40, 60, 90, 200, 500, 1200, 3000, 8000, 16000]), [-13, -10.2, -10, -12, -14.5, -18, -24.8, -28.5, -36])
        tg = tg + np.where(cen < 160, s.warm + warm, 0) + s.tilt * np.log2(cen / 600)
        g = np.clip((tg - lv), -8, 8)
        g = np.clip((g - np.average(g, weights=10 ** (lv / 10) + 1e-3)) * strength, -5.5, 5.0)
        g = np.where(cen > 9000, np.minimum(g, 1.5), g)
        G = np.interp(np.log2(np.maximum(f, 20)), np.log2(cen), g)
        s.eqcurve = np.round(g, 1)
        return sfft.irfft(X * 10 ** (G / 20), N, axis=-1, workers=2)

    def master(s, x, target, ceil, glue=True, warm=0.0):
        N = s.N
        x = cfilter(x, [("hp", 32, 0.7)])
        m, d = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
        d = cfilter(d[None], [("hp", 130, 0.7)])[0]  # 低频并成单声道
        x = np.stack([m + d, m - d])
        x = x * 10 ** ((-18 - lufs(x)) / 20)
        if glue:
            x = comp(x, -19, 1.8, 0.025, 0.2, 8)
        x = s.tone(x, warm)
        x = cfilter(x, [("pk", 3000, -1.0, 0.7)] + list(s.master_eq))  # 给砸击声让位
        for _ in range(3):
            x = x * 10 ** ((target - lufs(x)) / 20)
            x = limiter(x, ceil)
        x = x * 10 ** ((min(target - lufs(x), 0.0)) / 20)
        return x

    def render(s):
        b = s.bus("base")
        for f in s.master_fx:
            b = f(b)
        b = s.master(b, s.target, -2.0)
        if not s.has_boss:
            return b, np.zeros_like(b)
        k = s.bus("boss")
        for f in s.boss_fx:
            k = f(k)
        k = s.master(cfilter(k, [("pk", 300, -2.5, .9)]), s.boss_target, -2.5, warm=0.8)
        from scipy.ndimage import minimum_filter1d, uniform_filter1d
        b2 = b * BASE_DUCK
        g = np.minimum(1, np.maximum(0.966 - np.abs(b2), 0.05) / np.maximum(np.abs(k), 1e-9)).min(0)
        if g.min() < 1:
            g = uniform_filter1d(minimum_filter1d(g, 401, mode="wrap"), 401, mode="wrap")
            k = k * g
        return b, k

    def fill_auto(s, c, pts):
        """给轨道画音量自动化：pts=[(拍, 增益), ...]，首尾要一样才能循环"""
        b = np.array([p[0] for p in pts], float) * s.spb * SR
        c.auto = np.interp(np.arange(s.N), b, [p[1] for p in pts])

    # ---- 自检：有没有互相打架的半音（和弦外的长半音，或小九度压在旋律根音下面）
    def clashes(s, min_beats=0.9):
        ev = []
        for c in s.chs.values():
            if c.chk:
                ev += [(b, b + d, m, c.name, c.layer) for b, d, m in c.notes]
        ev.sort()
        bad = {}
        for i, (a0, a1, m, n1, l1) in enumerate(ev):
            for j in range(i + 1, len(ev)):
                b0, b1, k, n2, l2 = ev[j]
                if b0 >= a1:
                    break
                ov = min(a1, b1) - b0
                if ov < min_beats or n1 == n2 or abs(m - k) not in (1, 13):
                    continue
                c = chord_at(s.pr, b0 + 1e-3)
                both = m % 12 in c.pcs and k % 12 in c.pcs
                if both and not (abs(m - k) == 13 and max(m, k) % 12 == c.root):
                    continue
                bad.setdefault(tuple(sorted((n1, n2))), []).append((round(b0 / s.beats, 2), m, k, round(ov, 2)))
        return bad

    def outside(s, names):
        """旋律轨里不属于当前和弦、又落在正拍且拉长的音：人工复核用"""
        out = []
        for n in names:
            for b, d, m in s.chs[n].notes:
                c = chord_at(s.pr, b + 1e-3)
                if d >= 0.9 and abs(b - round(b)) < 0.05 and m % 12 not in c.pcs:
                    iv = (m - c.root) % 12
                    if any((m - p) % 12 == 1 for p in c.pcs):  # 比和弦音高半音，最刺耳
                        out.append((n, round(b / s.beats, 2), m, c.name, iv))
        return out

    def outscale(s, name, scale_pcs):
        c = s.chs[name]
        return [(round(b / s.beats, 2), m) for b, d, m in c.notes if m % 12 not in scale_pcs]
