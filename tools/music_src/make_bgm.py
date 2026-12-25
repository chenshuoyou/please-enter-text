# 砸屋 BGM 试作：纯代码合成，不用任何采样，不联网。
# 风格：滑稽的"怪盗/飞车追逐"放克，A 小调，152 BPM，16 小节无缝循环。
# 前 8 小节"偷偷摸摸"，后 8 小节"追逐"，最后一小节下滑的"哇哇哇"收尾再接回开头。
import numpy as np
from scipy.signal import lfilter
import wave, sys

SR = 44100
BPM = 152
STEP = 60.0 / BPM / 4  # 十六分音符时长
BARS = 16
LOOP_LEN = int(round(BARS * 16 * STEP * SR))
TAIL = SR * 2
L = np.zeros(LOOP_LEN + TAIL)
R = np.zeros(LOOP_LEN + TAIL)
rng = np.random.default_rng(7)


def mf(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def t_of(bar, step):
    return int(round((bar * 16 + step) * STEP * SR))


def lp(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    return lfilter([1 - a], [1, -a], x)


def hp(x, cutoff):
    return x - lp(x, cutoff)


def saw(f, n, vib=0.0, vib_delay=0.12):
    t = np.arange(n) / SR
    if vib > 0:
        depth = np.clip((t - vib_delay) / 0.15, 0, 1) * vib
        fm = f * (1 + depth * np.sin(2 * np.pi * 5.5 * t))
        phase = 2 * np.pi * np.cumsum(fm) / SR
    else:
        phase = 2 * np.pi * f * t
    out = np.zeros(n)
    kmax = int(min(40, (SR / 2) / f))
    for k in range(1, kmax + 1):
        out += np.sin(k * phase) / k
    return out * 0.6


def square(f, n, vib=0.0):
    t = np.arange(n) / SR
    if vib > 0:
        depth = np.clip((t - 0.12) / 0.15, 0, 1) * vib
        fm = f * (1 + depth * np.sin(2 * np.pi * 5.5 * t))
        phase = 2 * np.pi * np.cumsum(fm) / SR
    else:
        phase = 2 * np.pi * f * t
    out = np.zeros(n)
    kmax = int(min(40, (SR / 2) / f))
    for k in range(1, kmax + 1, 2):
        out += np.sin(k * phase) / k
    return out * 0.8


def env(n, a=0.005, d=0.08, s=0.6, r=0.04, hold=None):
    hold = n if hold is None else hold
    e = np.zeros(n)
    ai, di, ri = int(a * SR), int(d * SR), int(r * SR)
    for i in range(n):
        pass
    t = np.arange(n)
    e = np.where(t < ai, t / max(ai, 1), 0.0)
    dpart = (t >= ai) & (t < ai + di)
    e = np.where(dpart, 1 - (1 - s) * (t - ai) / max(di, 1), e)
    e = np.where(t >= ai + di, s, e)
    rel = t >= hold
    e = np.where(rel, e * np.clip(1 - (t - hold) / max(ri, 1), 0, 1), e)
    return e


def add(buf_pos, sig, gain=1.0, pan=0.0):
    end = min(buf_pos + len(sig), len(L))
    s = sig[: end - buf_pos] * gain
    L[buf_pos:end] += s * (1 - pan) * 0.5 * 2 ** 0.5
    R[buf_pos:end] += s * (1 + pan) * 0.5 * 2 ** 0.5


# ---------- 乐器 ----------
def lead(bar, step, m, ln, gain=0.22):
    hold = int(ln * STEP * SR * 0.85)
    n = hold + int(0.06 * SR)
    f = mf(m)
    vib = 0.012 if ln >= 3 else 0.0
    sig = 0.55 * square(f, n, vib) + 0.45 * saw(f, n, vib)
    sig = lp(sig, 3200) * env(n, 0.004, 0.09, 0.65, 0.05, hold)
    add(t_of(bar, step), sig, gain, 0.12)


def stab(bar, step, chord, gain=0.07, length=0.11):
    n = int((length + 0.05) * SR)
    sig = np.zeros(n)
    for m in chord:
        sig += saw(mf(m) * (1 + rng.uniform(-0.002, 0.002)), n)
    e = env(n, 0.003, 0.06, 0.45, 0.05, int(length * SR))
    sig = lp(sig, 2200) * e
    add(t_of(bar, step), sig, gain, -0.25)


def bass(bar, step, m, ln, gain=0.30):
    hold = int(ln * STEP * SR * 0.8)
    n = hold + int(0.03 * SR)
    f = mf(m)
    t = np.arange(n) / SR
    sig = saw(f, n) * 0.7 + np.sin(2 * np.pi * f * t) * 0.6
    # 滤波包络：拨弦感
    sig = lp(sig, 700) * 0.6 + lp(sig, 2500) * 0.4 * np.exp(-t * 18)
    sig *= env(n, 0.003, 0.05, 0.75, 0.025, hold)
    add(t_of(bar, step), sig, gain, 0.0)


def kick(bar, step, gain=0.85):
    n = int(0.32 * SR)
    t = np.arange(n) / SR
    f = 45 + 110 * np.exp(-t * 32)
    sig = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    sig[: int(0.004 * SR)] += rng.uniform(-0.4, 0.4, int(0.004 * SR))
    add(t_of(bar, step), sig, gain)


def snare(bar, step, gain=0.42, ghost=False):
    n = int(0.2 * SR)
    t = np.arange(n) / SR
    noise = hp(rng.uniform(-1, 1, n), 1200) * np.exp(-t * (28 if ghost else 17))
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    sig = noise * 0.8 + tone * 0.5
    add(t_of(bar, step), sig, gain * (0.35 if ghost else 1.0), 0.08)


def hat(bar, step, gain=0.10, open_=False):
    n = int((0.22 if open_ else 0.045) * SR)
    t = np.arange(n) / SR
    sig = hp(rng.uniform(-1, 1, n), 7000) * np.exp(-t * (14 if open_ else 80))
    add(t_of(bar, step), sig, gain, -0.3)


def crash(bar, step, gain=0.18):
    n = int(1.4 * SR)
    t = np.arange(n) / SR
    sig = hp(rng.uniform(-1, 1, n), 4500) * np.exp(-t * 3.2)
    add(t_of(bar, step), sig, gain, 0.25)


# ---------- 编曲 ----------
CH = {
    "Am": ([57, 60, 64], 45), "F": ([57, 60, 65], 41), "G": ([55, 59, 62], 43),
    "Dm": ([57, 62, 65], 38), "E": ([56, 59, 64], 40), "Em": ([55, 59, 64], 40),
}
prog = ["Am", "Am", "F", "G", "Am", "Am", "Dm", "E",
        "F", "G", "Em", "Am", "F", "G", "E", "E"]

A0 = [(0, 69, 2), (3, 72, 1), (4, 76, 2), (7, 74, 1), (8, 72, 1), (10, 69, 2), (14, 68, 1), (15, 69, 1)]
B8 = [(0, 81, 1), (2, 81, 1), (3, 79, 1), (4, 81, 2), (6, 84, 2), (8, 81, 1), (10, 79, 1), (11, 77, 1), (12, 79, 4)]
B9 = [(0, 83, 1), (2, 83, 1), (3, 81, 1), (4, 83, 2), (6, 86, 2), (8, 83, 1), (10, 81, 1), (11, 79, 1), (12, 81, 4)]
melody = {
    0: A0,
    1: [(0, 76, 3), (4, 74, 1), (6, 72, 1), (8, 71, 2), (12, 69, 1), (14, 71, 1)],
    2: [(0, 72, 2), (3, 77, 1), (4, 81, 2), (7, 79, 1), (8, 77, 1), (10, 72, 2), (14, 76, 1), (15, 77, 1)],
    3: [(0, 79, 3), (4, 77, 1), (6, 76, 1), (8, 74, 2), (12, 71, 2)],
    4: A0,
    5: [(0, 76, 2), (2, 81, 2), (4, 79, 1), (5, 76, 1), (6, 72, 2), (8, 76, 4)],
    6: [(0, 77, 2), (2, 74, 1), (4, 69, 2), (8, 74, 1), (10, 77, 1), (12, 81, 2)],
    7: [(0, 80, 2), (2, 83, 1), (4, 80, 1), (6, 76, 2), (8, 74, 1), (10, 71, 1), (12, 68, 2), (15, 71, 1)],
    8: B8, 9: B9,
    10: [(0, 79, 2), (2, 83, 2), (4, 88, 4), (8, 86, 2), (10, 83, 2), (12, 79, 2), (14, 78, 2)],
    11: [(0, 76, 2), (2, 81, 2), (4, 84, 4), (8, 83, 2), (10, 81, 2), (12, 76, 4)],
    12: B8, 13: B9,
    # 半音一路往上冲
    14: [(0, 80, 1), (1, 81, 1), (2, 83, 1), (3, 84, 1), (4, 86, 1), (5, 88, 1), (6, 89, 1), (7, 92, 1), (8, 88, 3), (12, 83, 2)],
    # 滑稽下行"哇——哇——哇——"
    15: [(0, 88, 3), (4, 87, 3), (8, 86, 3), (12, 85, 3)],
}

for bar, name in enumerate(prog):
    chord, root = CH[name]
    chase = bar >= 8
    # 旋律
    for st, m, ln in melody[bar]:
        lead(bar, st, m, ln, 0.24 if chase else 0.21)
    # 和弦短促的"铜管"
    for st in ([0, 3, 6, 10, 12] if chase else [2, 6, 10, 14]):
        if bar == 15 and st >= 4:
            continue
        stab(bar, st, chord, 0.075 if chase else 0.055)
    # 贝斯
    if not chase:
        pat = [(0, 0, 2), (3, 12, 1), (4, 0, 1), (6, 7, 1), (8, 0, 2), (11, 12, 1), (12, 0, 1), (14, 10, 1)]
    elif bar == 15:
        pat = [(0, 0, 3), (4, -1, 3), (8, -2, 3), (12, -3, 3)]
    else:
        pat = [(s, 12 if (s // 2) % 2 else 0, 1) for s in range(0, 16, 2)]
    for st, iv, ln in pat:
        bass(bar, st, root + iv, ln)
    # 鼓
    if chase:
        for st in [0, 3, 8, 10]:
            kick(bar, st)
        for st in range(16):
            hat(bar, st, 0.07 if st % 2 else 0.1, open_=(st % 4 == 2))
    else:
        for st in [0, 6, 8]:
            kick(bar, st)
        for st in range(0, 16, 2):
            hat(bar, st, 0.09, open_=(st % 8 == 6))
    for st in [4, 12]:
        snare(bar, st)
    snare(bar, 15, ghost=True)
    if bar in (7, 14):
        for st in [13, 14, 15]:
            snare(bar, st, 0.3)
    if bar in (0, 8, 12):
        crash(bar, 0)

# ---------- 混音：简单回声 + 无缝循环 ----------
def echo(x, delay_s=STEP * 3, fb=0.28, mix=0.18):
    d = int(delay_s * SR)
    y = x.copy()
    for i in range(1, 5):
        y[d * i:] += x[: len(x) - d * i] * mix * (fb ** (i - 1))
    return y

L2, R2 = echo(L), echo(R, STEP * 3 + 0.011)
# 把尾音折回开头，循环时不断层
for buf in (L2, R2):
    buf[:TAIL] += buf[LOOP_LEN:LOOP_LEN + TAIL]
L2, R2 = L2[:LOOP_LEN], R2[:LOOP_LEN]
peak = max(np.abs(L2).max(), np.abs(R2).max())
L2, R2 = np.tanh(L2 / peak * 1.1) * 0.85, np.tanh(R2 / peak * 1.1) * 0.85
pcm = (np.stack([L2, R2], 1) * 32767).astype(np.int16)

out = sys.argv[1] if len(sys.argv) > 1 else "bgm_demo.wav"
with wave.open(out, "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(pcm.tobytes())
# 连放两遍方便试听循环接缝
with wave.open(out.replace(".wav", "_试听两遍.wav"), "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(np.concatenate([pcm, pcm]).tobytes())
print("done", LOOP_LEN / SR, "s")
