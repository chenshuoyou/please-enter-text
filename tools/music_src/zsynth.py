# 《砸屋》音乐合成器库：纯代码合成，不用任何采样，不联网。
# 三块内容：① DSP 小零件（振荡器/滤波/包络）② 乐器（每个函数吐出一段波形）③ 混音（循环缓冲、混响、响度）。
# 所有效果都按“环形缓冲”来算：混响尾巴、延迟回声自动绕回开头，所以每首曲子天然无缝循环。
import numpy as np
import numba as nb
import scipy.fft as sfft
from functools import lru_cache

SR = 44100
TAU = 2 * np.pi


def mf(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69) / 12)


def tt(n):
    return np.arange(int(n)) / SR


# ============================================================ ① DSP 小零件
@nb.njit(cache=True, fastmath=True)
def _osc(freq, ph, shape, pw):
    """带限振荡器（polyBLEP）。shape 0 锯齿 1 脉冲 2 三角"""
    n = len(freq)
    out = np.empty(n)
    p = ph
    tri = 0.0
    for i in range(n):
        dt = freq[i] / 44100.0
        if dt > 0.45:
            dt = 0.45
        if shape == 0:
            v = 2 * p - 1
            if p < dt:
                x = p / dt
                v -= x + x - x * x - 1
            elif p > 1 - dt:
                x = (p - 1) / dt
                v -= x * x + x + x + 1
        else:
            w = pw[i]
            v = 1.0 if p < w else -1.0
            if p < dt:
                x = p / dt
                v += x + x - x * x - 1
            elif p > 1 - dt:
                x = (p - 1) / dt
                v += x * x + x + x + 1
            q = p - w
            if q < 0:
                q += 1
            if q < dt:
                x = q / dt
                v -= x + x - x * x - 1
            elif q > 1 - dt:
                x = (q - 1) / dt
                v -= x * x + x + x + 1
            v -= 2 * w - 1
            if shape == 2:
                tri = tri * (1 - dt * 0.25) + 4 * dt * v
                v = tri
        out[i] = v
        p += dt
        if p >= 1:
            p -= 1
    return out


@nb.njit(cache=True, fastmath=True)
def _svf(x, fc, q, mode, drive):
    """二阶状态变量滤波（Zavalishin TPT），截止频率可逐样本变。mode 0 低通 1 带通 2 高通"""
    n = len(x)
    out = np.empty(n)
    s1 = 0.0
    s2 = 0.0
    k = 1.0 / q
    g = 0.0
    for i in range(n):
        if (i & 15) == 0:
            f = fc[i]
            if f > 19000:
                f = 19000.0
            if f < 15:
                f = 15.0
            g = np.tan(np.pi * f / 44100.0)
        u = x[i]
        if drive > 0:
            u = np.tanh(u * drive) / drive
        a1 = 1.0 / (1.0 + g * (g + k))
        hp = (u - (g + k) * s1 - s2) * a1
        bp = g * hp + s1
        lp = g * bp + s2
        s1 = g * hp + bp
        s2 = g * bp + lp
        out[i] = lp if mode == 0 else (bp * k if mode == 1 else hp)
    return out


@nb.njit(cache=True, fastmath=True)
def _modal(phase, n, ratio, amp, dec, amp2, dec2, det, ph0):
    """模态合成：每个分音 = 快衰减 + 慢衰减两段；det 是第二根弦的失谐（拍频）。phase 是基频相位(弧度)"""
    out = np.zeros(n)
    K = len(ratio)
    dt = 1.0 / 44100.0
    for k in range(K):
        r = ratio[k]
        a = amp[k]
        b = amp2[k]
        ea = np.exp(-dec[k] * dt)
        eb = np.exp(-dec2[k] * dt)
        p0 = ph0[k]
        d = det[k]
        for i in range(n):
            p = phase[i] * r + p0
            v = a * np.sin(p)
            if b != 0.0:
                v += b * np.sin(p * (1.0 + d) + 0.7)
            out[i] += v
            a *= ea
            b *= eb
            if a < 1e-6 and abs(b) < 1e-6:
                break
    return out


@nb.njit(cache=True, fastmath=True)
def _ladder(x, fc, res, drive):
    """四阶低通（类 Moog），res 0~1，带饱和，用来做合成贝斯/铜管/主奏"""
    n = len(x)
    out = np.empty(n)
    a = b = c = d = 0.0
    g = 0.0
    fb = res * 3.9
    for i in range(n):
        if (i & 7) == 0:
            f = fc[i]
            if f > 16000:
                f = 16000.0
            if f < 20:
                f = 20.0
            w = np.tan(np.pi * f / 44100.0)
            g = w / (1 + w)
        u = np.tanh((x[i] * (1 + res * 0.7) - fb * d) * drive) / drive
        # 四级 TPT 一阶低通
        v = (u - a) * g
        y1 = v + a
        a = y1 + v
        v = (y1 - b) * g
        y2 = v + b
        b = y2 + v
        v = (y2 - c) * g
        y3 = v + c
        c = y3 + v
        v = (y3 - d) * g
        y4 = v + d
        d = y4 + v
        out[i] = y4
    return out


@nb.njit(cache=True, fastmath=True)
def _onepole_noise(n, seed):
    np.random.seed(seed)
    out = np.empty(n)
    for i in range(n):
        out[i] = np.random.random() * 2 - 1
    return out


@nb.njit(cache=True, fastmath=True)
def _vdelay(x, d):
    """可变延迟（线性插值，环形读取），做合唱/磁带抖动"""
    n = len(x)
    out = np.empty(n)
    for i in range(n):
        p = i - d[i]
        j = int(np.floor(p))
        f = p - j
        out[i] = x[j % n] * (1 - f) + x[(j + 1) % n] * f
    return out


@nb.njit(cache=True, fastmath=True)
def _comp_gain(lev, thr, ratio, att, rel, knee):
    """压缩器的增益曲线，lev 是电平(dB)。跑两圈取第二圈，保证循环处连续"""
    n = len(lev)
    out = np.empty(n)
    g = 0.0
    for r in range(2):
        for i in range(n):
            o = lev[i] - thr
            if o <= -knee / 2:
                t = 0.0
            elif o >= knee / 2:
                t = o * (1 - 1 / ratio)
            else:
                t = (o + knee / 2) ** 2 / (2 * knee) * (1 - 1 / ratio)
            g = g + (t - g) * (att if t > g else rel)
            out[i] = -g
    return out


@nb.njit(cache=True, fastmath=True)
def _phaser(x, lfo, stages, fb):
    n = len(x)
    s = np.zeros(stages)
    out = np.empty(n)
    last = 0.0
    for i in range(n):
        w = np.tan(np.pi * lfo[i] / 44100.0)
        c = (w - 1) / (w + 1)
        v = x[i] + last * fb
        for k in range(stages):
            y = c * v + s[k]
            s[k] = v - c * y
            v = y
        last = v
        out[i] = 0.5 * (x[i] + v)
    return out


@nb.njit(cache=True, fastmath=True)
def _playback(x, pos):
    """按任意位置曲线读一段波形（刮碟、磁带变速用）"""
    n = len(pos)
    m = len(x)
    out = np.empty(n)
    for i in range(n):
        p = pos[i]
        if p < 0 or p >= m - 1:
            out[i] = 0.0
            continue
        j = int(p)
        f = p - j
        out[i] = x[j] * (1 - f) + x[j + 1] * f
    return out


_seed = [1]


def reseed(s):
    _seed[0] = int(s) * 7919 % 2147483647


def _ns():
    _seed[0] = (_seed[0] * 48271) % 2147483647
    return _seed[0]


def rnd(a=0.0, b=1.0):
    return a + (b - a) * (_ns() / 2147483647.0)


def noise(n):
    return _onepole_noise(int(n), _ns())


def filt(x, fc, q=0.707, mode="lp", drive=0.0):
    fcs = np.full(len(x), float(fc)) if np.isscalar(fc) else fc
    return _svf(np.ascontiguousarray(x, dtype=float), np.asarray(fcs, dtype=float), q, {"lp": 0, "bp": 1, "hp": 2}[mode], drive)


def lad(x, fc, res=0.2, drive=1.0):
    fcs = np.full(len(x), float(fc)) if np.isscalar(fc) else fc
    return _ladder(np.ascontiguousarray(x, dtype=float), np.asarray(fcs, dtype=float), res, drive)


def adsr(dur, a=0.005, d=0.1, s=0.7, r=0.08, curve=4.0):
    """起音是余弦上升，衰减和释放是指数，听起来比直线自然"""
    n = int((dur + r) * SR)
    t = tt(n)
    e = np.where(t < a, 0.5 - 0.5 * np.cos(np.pi * np.minimum(t / max(a, 1e-5), 1)), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4) * 2.2))
    h = int(dur * SR)
    if h < n:
        rt = (np.arange(n - h) / SR) / max(r, 1e-4)
        e[h:] = e[min(h, n - 1)] * (np.exp(-rt * curve) - np.exp(-curve)) / (1 - np.exp(-curve)) * 1.0
    return e


def adn(n, dur, *a):
    e = adsr(dur, *a)
    return e[:n] if len(e) >= n else np.concatenate([e, np.zeros(n - len(e))])


def pcurve(m, n, scoop=0.0, scoop_t=0.05, vib=0.0, vr=5.3, vdel=0.2, frm=None, slide_t=0.06, fall=0.0, fall_t=0.2, drift=2.0, dur=None):
    """音高曲线(Hz)：起音上滑、延迟颤音、从上一个音滑入、尾巴掉落、几音分的漂移"""
    t = tt(n)
    c = np.zeros(n)
    if scoop:
        c -= scoop * np.exp(-t / scoop_t * 2)
    if frm is not None and frm != m:
        x = np.clip(t / slide_t, 0, 1)
        c += (frm - m) * (0.5 + 0.5 * np.cos(np.pi * x))
    if vib:
        c += vib * np.clip((t - vdel) / 0.25, 0, 1) * np.sin(TAU * vr * rnd(0.95, 1.05) * t + rnd(0, 1.0))
    if fall and dur:
        x = np.clip((t - (dur - fall_t)) / fall_t, 0, 1.6)
        c -= fall * x * x
    if drift:
        c += drift / 100 * np.sin(TAU * rnd(0.3, 0.9) * t + rnd(0, 6))
    return mf(m + c)


def phase_of(freq):
    return TAU * np.cumsum(freq) / SR


def fade(x, a=0.001, r=0.005):
    n = x.shape[-1]
    ai, ri = max(1, int(a * SR)), max(1, int(r * SR))
    ai, ri = min(ai, n), min(ri, n)
    x[..., :ai] *= np.linspace(0, 1, ai)
    x[..., n - ri:] *= np.linspace(1, 0, ri)
    return x


# ============================================================ ② 乐器
# ---- 拨弦 / 击弦（模态合成，音准精确）
def string(m, dur, v=0.8, B=8e-5, t60=3.0, th=0.35, pw=1.2, pick=0.13, bright=5000, slope=1.0, kmax=46, rel=0.09,
           frm=None, slide_t=0.07, scoop=0.0, scoop_t=0.03, vib=0.0, vdel=0.25, vr=5.0, noise_amt=0.0, noise_f=3000, two=0.0, det=0.0012, buzz=0.0):
    """拨弦通用模型：pick 拨弦点，bright 亮度(Hz)，t60 低频余音秒数，th 5kHz 处余音秒数，buzz 沙哇里/琴马嗡声"""
    f = float(mf(m))
    n = int((dur + rel) * SR)
    k = np.arange(1, int(min(kmax, 15000 / f)) + 1)
    ratio = k * np.sqrt(1 + B * k * k)
    fk = f * ratio
    br = bright * (0.45 + 0.75 * v)
    amp = np.abs(np.sin(np.pi * k * pick)) / k ** slope * np.exp(-fk / br)
    s0, s1 = 6.91 / t60, 6.91 / th
    dec = s0 + (s1 - s0) * (fk / 5000.0) ** pw
    ph = np.array([rnd(0, 0.6) for _ in k])
    if frm is None and not scoop and not vib:
        phase = TAU * f * tt(n)
    else:
        phase = phase_of(pcurve(m, n, scoop=scoop, scoop_t=scoop_t, vib=vib, vdel=vdel, vr=vr, frm=frm, slide_t=slide_t, drift=0))
    if buzz > 0:  # 嗡声：高次分音先弱后强再衰减
        t = tt(n)
        base = _modal(phase, n, ratio, amp, dec, amp * two, dec * 0.5, np.full(len(k), det), ph)
        hb = np.where(k > 5, 1.0 / k ** 0.35, 0) * np.exp(-fk / 5200)
        bz = _modal(phase, n, ratio, hb, s0 * 1.6 + 0 * dec, hb * 0, dec, np.zeros(len(k)), ph * 3)
        x = base + bz * buzz * (1 - np.exp(-t / 0.02)) * np.exp(-t * 3.0) * 0.25
    else:
        x = _modal(phase, n, ratio, amp, dec, amp * two, dec * 0.35, np.full(len(k), det), ph)
    if noise_amt:
        nn = int(0.03 * SR)
        x[:nn] += filt(noise(nn), noise_f, 1.0, "bp") * np.exp(-tt(nn) / 0.006) * noise_amt * v
    h = int(dur * SR)
    if h < n:
        x[h:] *= np.exp(-np.arange(n - h) / SR / (rel * 0.28))
    return fade(x, 0.0008, 0.004) * v


def nylon(m, dur, v=0.8, **k):  # 尤克里里/尼龙弦
    return string(m, dur, v, **{**dict(B=5e-5, t60=1.5, th=0.16, pick=0.22, bright=2600, slope=1.15, noise_amt=0.08, noise_f=1800, rel=0.12), **k})


def steel(m, dur, v=0.8, **k):
    return string(m, dur, v, **{**dict(B=9e-5, t60=3.2, th=0.5, pick=0.12, bright=4600, slope=1.0, noise_amt=0.1, rel=0.1), **k})


def harp(m, dur, v=0.8, **k):
    return string(m, max(dur, 0.7), v, **{**dict(B=4e-5, t60=2.6, th=0.28, pick=0.38, bright=2400, slope=1.25, rel=0.5, two=0.25), **k})


def pizz(m, dur, v=0.8, **k):  # 弦乐拨奏
    x = string(m, max(dur, 0.35), v, **{**dict(B=5e-5, t60=0.62, th=0.09, pick=0.24, bright=1900, slope=1.05, rel=0.12, noise_amt=0.12, noise_f=900, two=0.35, det=0.004), **k})
    return x


def upright(m, dur, v=0.8, **k):  # 低音提琴拨奏
    x = string(m, dur, v, **{**dict(B=3e-5, t60=1.9, th=0.09, pick=0.19, bright=1100, slope=0.75, rel=0.07, two=0.2, det=0.003, scoop=0.15), **k})
    nn = min(len(x), int(0.05 * SR))
    x[:nn] += filt(noise(nn), 420, 1.2, "bp") * np.exp(-tt(nn) / 0.012) * 0.35 * v
    return x


def ebass(m, dur, v=0.8, bright=1900, **k):  # 指弹电贝斯
    x = string(m, dur, v, **{**dict(B=4e-5, t60=2.8, th=0.2, pick=0.16, bright=bright, slope=0.7, rel=0.05, scoop=0.08, noise_amt=0.05, noise_f=1500), **k})
    return np.tanh(x * 1.1)


def guqin(m, dur, v=0.8, **k):  # 古琴：余音长、偏暗、带滑音吟猱
    x = string(m, dur, v, **{**dict(B=2.5e-5, t60=5.5, th=0.3, pick=0.09, bright=1900, slope=0.95, rel=0.5, two=0.3, det=0.0008, noise_amt=0.16, noise_f=700), **k})
    return x


def pipa(m, dur, v=0.8, **k):  # 琵琶：亮、短、颗粒感
    return string(m, dur, v, **{**dict(B=1.2e-4, t60=1.3, th=0.22, pick=0.07, bright=3800, slope=0.85, rel=0.1, noise_amt=0.22, noise_f=2300, scoop=0.12, scoop_t=0.015), **k})


def shami(m, dur, v=0.8, **k):  # 三味线：皮膜拍击 + 沙哇里嗡声
    x = string(m, dur, v, **{**dict(B=8e-5, t60=0.95, th=0.16, pick=0.06, bright=3600, slope=0.75, rel=0.08, buzz=0.55, scoop=0.1, scoop_t=0.012), **k})
    nn = min(len(x), int(0.06 * SR))
    t = tt(nn)
    x[:nn] += (np.sin(TAU * 310 * t) * np.exp(-t / 0.012) * 0.5 + filt(noise(nn), 1700, 0.9, "bp") * np.exp(-t / 0.008) * 0.8) * v
    return x


def koto(m, dur, v=0.8, **k):
    return string(m, max(dur, 0.5), v, **{**dict(B=6e-5, t60=2.4, th=0.3, pick=0.1, bright=3200, slope=0.95, rel=0.35, noise_amt=0.12, noise_f=2600, scoop=0.1), **k})


def sitar(m, dur, v=0.8, **k):
    return string(m, dur, v, **{**dict(B=5e-5, t60=2.8, th=0.5, pick=0.08, bright=3200, slope=0.85, rel=0.2, buzz=0.7, scoop=0.25, scoop_t=0.03), **k})


def clav(m, dur, v=0.8, **k):  # 击弦古钢琴（放克）
    x = string(m, dur, v, **{**dict(B=1.5e-4, t60=1.6, th=0.3, pick=0.09, bright=4200, slope=0.7, rel=0.025, noise_amt=0.1), **k})
    n = len(x)
    f = float(mf(m))
    d = max(1, int(SR / f * 0.24))  # 拾音器梳状
    y = x.copy()
    y[d:] -= 0.75 * x[:-d]
    return np.tanh(y * 1.4)


def piano(m, dur, v=0.7, tone=1.0, rel=0.16, hard=0.0):
    """钢琴：非谐分音 + 双段衰减 + 三弦拍频 + 琴槌敲击声"""
    f = float(mf(m))
    n = int((min(dur, 7.0) + rel) * SR)
    B = np.clip(1.1e-4 * 2 ** ((m - 50) / 8.5), 9e-5, 9e-3)
    k = np.arange(1, int(min(40, 11000 / f)) + 1)
    ratio = k * np.sqrt(1 + B * k * k)
    fk = f * ratio
    fc = (700 + 3300 * v ** 1.4 + hard * 1500) * tone * (1 + (m - 60) / 90)
    amp = (np.abs(np.sin(np.pi * k / 8.3)) + 0.05) / k ** 0.75 * np.exp(-fk / max(fc, 300))
    amp /= np.sqrt(np.sum(amp ** 2)) + 1e-9
    t60 = np.clip(13 * 2 ** (-(m - 40) / 15), 0.7, 16)
    dec = 6.91 / t60 * (2.6 + 0.35 * k) + (fk / 6000) ** 1.3 * 5
    dec2 = 6.91 / t60 * (0.8 + 0.12 * k) + (fk / 6000) ** 1.3 * 3
    ph = np.array([rnd(0, 6.28) for _ in k])
    x = _modal(TAU * f * tt(n), n, ratio, amp * 0.75, dec, amp * 0.32, dec2, np.full(len(k), rnd(0.0002, 0.0005)), ph)
    nn = min(n, int(0.09 * SR))
    t = tt(nn)
    x[:nn] += (filt(noise(nn), 320 + 4 * m, 0.8, "bp") * np.exp(-t / 0.014) * 0.5 + filt(noise(nn), 1700, 0.7, "bp") * np.exp(-t / 0.004) * 0.25) * (0.25 + 0.5 * v)
    h = int(min(dur, 7.0) * SR)
    if h < n:
        x[h:] *= np.exp(-np.arange(n - h) / SR / (rel * 0.25))
    return fade(x, 0.0012, 0.006) * (0.25 + 0.75 * v) * 0.8


def bars(m, dur, v, ratios, amps, t60s, knock=0.0, knock_f=800, bright=1.0, trem=0.0, trem_r=5.0, rel=0.3, ring=True):
    """音条/铃类：给出模态比例、强度、余音"""
    f = float(mf(m))
    L = max(t60s) if ring else min(max(t60s), dur + rel)
    n = int(min(L, 5.0) * SR)
    ok = [i for i, r in enumerate(ratios) if f * r < 15000]
    ra = np.array([ratios[i] for i in ok], float)
    am = np.array([amps[i] * (1 if i == 0 else (0.4 + 0.75 * v) * bright) for i in ok], float)
    de = np.array([6.91 / t60s[i] for i in ok], float)
    ph = np.array([rnd(0, 0.5) for _ in ok])
    x = _modal(TAU * f * tt(n), n, ra, am, de, am * 0, de, am * 0, ph)
    if trem:
        x *= 1 - trem * (0.5 + 0.5 * np.sin(TAU * trem_r * tt(n) + rnd(0, 6)))
    if knock:
        nn = min(n, int(0.03 * SR))
        x[:nn] += filt(noise(nn), knock_f, 1.0, "bp") * np.exp(-tt(nn) / 0.005) * knock * v
    if not ring:
        h = int(dur * SR)
        if h < n:
            x[h:] *= np.exp(-np.arange(n - h) / SR / (rel * 0.3))
    return fade(x, 0.0008, 0.01) * v


def marimba(m, dur, v=0.8):
    d = np.clip(1.1 * 2 ** (-(m - 60) / 20), 0.25, 2.2)
    return bars(m, dur, v, [1, 3.93, 9.6], [1, 0.22, 0.09], [d, d * 0.3, d * 0.1], knock=0.5, knock_f=500)


def xylo(m, dur, v=0.8):
    d = np.clip(0.6 * 2 ** (-(m - 72) / 20), 0.15, 1.0)
    return bars(m, dur, v, [1, 3.0, 6.1, 10.2], [1, 0.35, 0.14, 0.05], [d, d * 0.35, d * 0.16, d * 0.1], knock=0.6, knock_f=1300)


def vibes(m, dur, v=0.8, motor=0.35):
    return bars(m, dur, v, [1, 4.0, 10.1], [1, 0.16, 0.05], [4.2, 1.1, 0.3], knock=0.16, knock_f=600, trem=motor, trem_r=5.4, rel=0.4, ring=False)


def glock(m, dur, v=0.8):
    return bars(m, dur, v, [1, 2.756, 5.404], [1, 0.3, 0.12], [2.2, 0.8, 0.3], knock=0.2, knock_f=3000)


def mbox(m, dur, v=0.8):  # 八音盒：梳齿簧片
    return bars(m, dur, v, [1, 2.0, 6.27, 9.1], [1, 0.12, 0.16, 0.05], [1.9, 0.9, 0.22, 0.1], knock=0.25, knock_f=2600)


def toyp(m, dur, v=0.8):  # 玩具钢琴：细钢棒，音头叮当、带木槌声
    return bars(m, dur, v, [1, 2.03, 3.98, 5.42, 8.2], [1, 0.32, 0.2, 0.16, 0.06], [0.95, 0.5, 0.28, 0.16, 0.08], knock=0.7, knock_f=1100)


def bell(m, dur, v=0.8, t60=3.5):
    return bars(m, dur, v, [0.5, 1, 1.19, 1.5, 2, 2.67, 3.01, 4.1], [0.25, 1, 0.35, 0.2, 0.5, 0.2, 0.16, 0.1],
                [t60, t60 * 0.8, t60 * 0.6, t60 * 0.5, t60 * 0.45, t60 * 0.3, t60 * 0.25, t60 * 0.15], knock=0.1, knock_f=2000)


def softbell(m, dur, v=0.8, t60=3.0):
    return bars(m, dur, v, [1, 2.0, 3.0, 4.98], [1, 0.22, 0.12, 0.05], [t60, t60 * 0.5, t60 * 0.25, t60 * 0.12])


def fm(m, dur, v=0.8, ratio=1.0, idx=2.0, idx_d=0.3, idx_s=0.2, a=0.003, d=0.6, s=0.3, r=0.12, fb=0.0, tine=0.0, **pc):
    """两算子 FM"""
    n = int((dur + r) * SR)
    t = tt(n)
    ph = phase_of(pcurve(m, n, drift=1.0, **pc))
    I = idx * (0.35 + 0.8 * v) * (idx_s + (1 - idx_s) * np.exp(-t / idx_d))
    x = np.sin(ph + I * np.sin(ph * ratio + fb))
    if tine:
        x += tine * v * np.sin(ph * 14.0) * np.exp(-t / 0.045)
    return x * adn(n, dur, a, d, s, r) * v


def rhodes(m, dur, v=0.7):
    x = fm(m, dur, v, ratio=1.0, idx=1.35, idx_d=0.5, idx_s=0.25, d=2.2, s=0.05, r=0.16, tine=0.09)
    return np.tanh(x * 1.5) * 0.7


def organ(m, dur, v=0.8, bars_=(8, 6, 8, 3, 0, 2, 0, 0, 2), perc=0.4, leslie=6.6, depth=1.0, click=0.12, drive=1.2):
    """音轮风琴：九根拉杆 + 打击音 + 键击声 + 旋转音箱，返回立体声"""
    n = int((dur + 0.05) * SR)
    t = tt(n)
    f = float(mf(m))
    rr = [0.5, 1.498, 1, 2, 2.997, 4, 5.04, 5.99, 8]
    lf = np.sin(TAU * leslie * t + rnd(0, 6))
    ph = TAU * f * t + 0
    x = np.zeros(n)
    for r, b in zip(rr, bars_):
        if b and f * r < 9000:
            x += np.sin(ph * r + depth * 0.0009 * f * r * lf + r) * (b / 8.0) ** 1.3
    x += perc * np.sin(ph * 3) * np.exp(-t / 0.13)
    e = adn(n, dur, 0.004, 0.02, 1.0, 0.03)
    x *= e
    nn = min(n, int(0.008 * SR))
    x[:nn] += filt(noise(nn), 2400, 0.7, "bp") * click
    x = np.tanh(x * 0.35 * drive) / drive * 2
    am = 0.16 * depth
    return np.stack([x * (1 + am * lf), x * (1 - am * lf)]) * v * 0.6


def reed(m, dur, v=0.8, amps=(1, .62, .4, .3, .17, .1, .06, .035, .02), wob=0.2, wr=5.2, det=5, a=0.03, **pc):
    """口琴/手风琴/口风琴：簧片，双簧轻微失谐"""
    n = int((dur + 0.07) * SR)
    t = tt(n)
    pc = {**dict(scoop=0.25, scoop_t=0.05), **pc}
    p = phase_of(pcurve(m, n, **pc))
    f = float(mf(m))
    x = np.zeros(n)
    for i, am in enumerate(amps):
        k = i + 1
        if f * k > 9000:
            break
        x += am * (0.6 + 0.4 * v) ** i * (np.sin(p * k + i) + 0.55 * np.sin(p * k * (1 + det / 1731.0) + 2 * i))
    x *= 1 - wob * np.clip((t - 0.15) / 0.3, 0, 1) * (0.5 + 0.5 * np.sin(TAU * wr * t))
    x += filt(noise(n), 2200, 0.7, "bp") * 0.05
    return x * adn(n, dur, a, 0.15, 0.85, 0.07) * v * 0.35


def flute(m, dur, v=0.8, amps=(1, .42, .2, .08, .04), breath=0.12, chiff=0.3, vib=0.2, vr=5.0, vdel=0.22, a=0.045, r=0.12, trem=0.15, **pc):
    """气鸣：长笛/竖笛/箫/尺八。breath 气声，chiff 起音喷气；颤音的快慢深浅每个音都不一样，免得像机器"""
    n = int((dur + r) * SR)
    t = tt(n)
    f = float(mf(m))
    vr = vr * rnd(0.9, 1.1)
    sp = vr * (1 + 0.08 * np.sin(TAU * rnd(0.4, 0.9) * t + rnd(0, 6)))  # 颤音速度也在漂
    vp = TAU * np.cumsum(sp) / SR + rnd(0, 1.5)
    grow = np.clip((t - vdel) / 0.35, 0, 1) * rnd(0.65, 1.15) * np.clip((dur + r - t) / 0.12, 0.3, 1)
    fr = pcurve(m, n, vib=0, dur=dur, drift=4, **pc) * 2 ** (vib * grow * np.sin(vp) / 12)
    p = phase_of(fr)
    dull = np.clip((1250 / f) ** 0.5, 0.45, 1.0)  # 越高越圆，不扎耳
    en = adn(n, dur, a, 0.25, 0.82, r)
    sw = (0.7 + 0.3 * np.clip(t / 0.25, 0, 1)) * (1 + 0.25 * trem / 0.15 * grow * np.sin(vp + 0.6) * 0.5)
    x = np.zeros(n)
    for i, am in enumerate(amps):
        x += am * dull ** i * np.sin(p * (i + 1) + i * 0.7) * sw ** (i + 1)
    x *= 1 + trem * grow * np.sin(vp + 0.6)
    ns = noise(n)
    br = filt(ns, np.minimum(fr * 2.02, 5200), 2.5, "bp") * 0.9 + filt(ns, 2300, 0.5, "bp") * 0.2
    br *= 0.45 + 0.55 * (0.5 + 0.5 * np.sin(p + 0.8))  # 气声随声管振动一开一合，才和音高粘得住
    x += br * breath * 1.3 * (1 + chiff / max(breath, 0.01) * np.exp(-t / 0.03))
    x *= 1 + 0.10 * filt(noise(n), 5.0, 0.7) * 6  # 气息的不规则起伏
    return x * en * v * 0.6


def xiao(m, dur, v=0.8, **k):
    return flute(m, dur, v, **{**dict(amps=(1, .3, .2, .06, .03), breath=0.26, chiff=0.35, vib=0.22, vr=4.6, vdel=0.35, a=0.07, r=0.2, scoop=0.6, scoop_t=0.09), **k})


def shaku(m, dur, v=0.8, **k):  # 尺八：气声更重，起音猛
    return flute(m, dur, v, **{**dict(amps=(1, .5, .24, .1, .05), breath=0.36, chiff=0.8, vib=0.3, vr=4.4, vdel=0.3, a=0.03, r=0.18, scoop=1.1, scoop_t=0.08, trem=0.28), **k})


def recorder(m, dur, v=0.8, **k):
    return flute(m, dur, v, **{**dict(amps=(1, .1, .22, .03, .06), breath=0.07, chiff=0.35, vib=0.12, vr=5.2, vdel=0.3, a=0.02, r=0.07, scoop=0.3, scoop_t=0.03, trem=0.08), **k})


def whistle(m, dur, v=0.8, **k):
    return flute(m, dur, v, **{**dict(amps=(1, .04, .01), breath=0.1, chiff=0.15, vib=0.28, vr=5.6, vdel=0.15, a=0.03, r=0.08, scoop=0.7, scoop_t=0.05), **k})


def unison(m, n, voices=5, cents=12, shape=0, pw=0.5, spread=0.8, freq=None, pwm=0.0, pwm_r=0.4):
    """多声部失谐叠加，返回立体声"""
    base = np.full(n, float(mf(m))) if freq is None else freq
    L = np.zeros(n)
    R = np.zeros(n)
    t = tt(n)
    pws = np.full(n, pw) if not pwm else pw + pwm * np.sin(TAU * pwm_r * t + rnd(0, 6))
    for i in range(voices):
        x = 0.0 if voices == 1 else (i / (voices - 1) * 2 - 1)
        c = x * cents + 1.5 * np.sin(TAU * rnd(0.15, 0.5) * t + rnd(0, 6))
        y = _osc(base * 2 ** (c / 1200), rnd(), shape, pws)
        p = 0.5 + 0.5 * x * spread * (1 if i % 2 else -1)
        L += y * np.cos(p * np.pi / 2)
        R += y * np.sin(p * np.pi / 2)
    g = 1.0 / np.sqrt(voices)
    return np.stack([L * g, R * g])


def st(fn, x, *a, **k):
    """对立体声两路分别做同一处理"""
    return np.stack([fn(x[0], *a, **k), fn(x[1], *a, **k)])


def pad(m, dur, v=0.7, fc=1400, res=0.1, voices=5, cents=14, a=0.6, r=0.9, shape=0, env=0.4, spread=1.0, sub=0.0, pwm=0.0):
    n = int((dur + r) * SR)
    x = unison(m, n, voices, cents, shape, spread=spread, pwm=pwm)
    if sub:
        x += np.sin(TAU * float(mf(m - 12)) * tt(n)) * sub
    e = adn(n, dur, a, 0.6, 0.85, r, 3.0)
    c = fc * (1 - env + env * e) * (0.7 + 0.4 * v)
    return st(lad, x, c, res) * e * v


def _bump(f, c, w):
    return np.exp(-((f - c) / w) ** 2)


_FORM = {  # 人声各元音的共振峰：(频率, 宽度, 强度)
    "a": ((700, 160, 1.0), (1120, 170, .6), (2600, 300, .16), (3300, 400, .07)),
    "o": ((480, 130, 1.0), (840, 140, .42), (2500, 300, .06)),
    "u": ((330, 110, 1.0), (720, 140, .16), (2300, 300, .03)),
    "e": ((500, 130, 1.0), (1750, 230, .32), (2500, 300, .16)),
    "i": ((300, 90, 1.0), (2150, 260, .22), (2900, 350, .14)),
    "m": ((250, 90, 1.0), (900, 200, .06)),
}


@lru_cache(700)
def _padtab(kind, m, bw, seed):
    """PADsynth：把每个泛音摊成一小团频率，随机相位反变换，得到“一群人一起拉/唱”的可循环波形"""
    N = 131072
    rg = np.random.default_rng(seed * 1000 + int(m * 10))
    f0 = float(mf(m))
    df = SR / N
    spec = np.zeros(N // 2 + 1)
    for k in range(1, int(min(60, 14000 / f0)) + 1):
        fk = k * f0
        if kind == "str":
            A = (1 / k ** 0.85) * (0.55 + .8 * _bump(fk, 290, 110) + .9 * _bump(fk, 480, 150) + .55 * _bump(fk, 1050, 260) + .55 * _bump(fk, 2600, 800)) / (1 + (fk / 4300) ** 3)
        elif kind == "cel":
            A = (1 / k ** 0.8) * (0.55 + .9 * _bump(fk, 190, 80) + .7 * _bump(fk, 420, 140) + .5 * _bump(fk, 900, 260) + .3 * _bump(fk, 1900, 600)) / (1 + (fk / 3300) ** 3)
        else:
            A = (1 / k ** 0.75) * (sum(g * _bump(fk, c, w) for c, w, g in _FORM[kind]) + 0.025 / (1 + (fk / 1500) ** 2))
        w = max((2 ** (bw / 1200) - 1) * fk * k ** 0.15 / 2, 0.35)
        lo, hi = int(max(1, (fk - 4 * w) / df)), int(min(N // 2, (fk + 4 * w) / df + 2))
        x = (np.arange(lo, hi) * df - fk) / w
        spec[lo:hi] += (A / np.sqrt(w) * np.exp(-x * x)) ** 2
    spec = np.sqrt(spec)
    out = np.empty((2, N), np.float32)
    for c in range(2):
        y = np.fft.irfft(spec * np.exp(1j * rg.uniform(0, TAU, N // 2 + 1)), N)
        out[c] = y / np.sqrt(np.mean(y ** 2)) * 0.3
    return out


@nb.njit(cache=True, fastmath=True)
def _loopread(x, rate, start):
    n = len(rate)
    m = x.shape[1]
    out = np.empty((2, n))
    p = start
    for i in range(n):
        j = int(p)
        f = p - j
        j2 = j + 1 if j + 1 < m else 0
        out[0, i] = x[0, j] * (1 - f) + x[0, j2] * f
        out[1, i] = x[1, j] * (1 - f) + x[1, j2] * f
        p += rate[i]
        if p >= m:
            p -= m
    return out


def strings(m, dur, v=0.7, a=0.09, r=0.25, fc=5200, voices=6, cents=11, trem=0.0, trem_r=11.0, vib=0.12, low=False, **pc):
    """弦乐组。trem 为碎弓；a 很小时是断弓"""
    n = int((dur + r) * SR)
    t = tt(n)
    kind = "cel" if (low or m < 55) else "str"
    bw = 10 + voices * 3.2
    rate = pcurve(m, n, vib=vib * 0.5, vr=rnd(4.9, 5.7), vdel=0.15, drift=3, **pc) / float(mf(m))
    x = _loopread(_padtab(kind, float(m), bw, 1), rate, rnd(0, 131070))
    # 弓的不规则：力度起伏 + 起音擦弦
    x *= 1 + 0.5 * filt(noise(n), 6.0, 0.7) * 5
    x += filt(noise(n), 2400, 0.7, "bp") * (0.05 * np.exp(-t / 0.05) + 0.008)
    e = adn(n, dur, a, 0.5, 0.9, r, 3.5)
    if a < 0.03:
        e = e * (0.75 + 0.6 * np.exp(-t / 0.05))
    if trem:
        ph = np.cumsum(trem_r * (1 + 0.06 * filt(noise(n), 3.0, 0.7) * 8)) / SR
        e = e * (1 - trem * (0.5 + 0.5 * np.sin(TAU * ph)) ** 1.5)
    x = st(filt, x, fc * (0.45 + 0.6 * v) * (0.35 + 0.65 * np.clip(e, 0, 1.2)), 0.6)
    return x * e * v * 1.15


def brass(m, dur, v=0.8, voices=3, cents=9, a=0.022, r=0.07, fc=3000, base=350, scoop=0.7, scoop_t=0.03, fall=0.0, fall_t=0.18, bite=0.8, vib=0.0, vdel=0.3, res=0.08, drive=1.6, growl=0.0, frm=None):
    """铜管组：每个乐手各吹各的（起音差几毫秒、各自上滑），频谱到截止频率前几乎是平的（锯齿补高频），
    吹得越用力越亮、越“撕”，再加铜管特有的 1.2k/2k 共鸣峰"""
    pad_ = int(0.016 * SR)
    n = int((dur + r) * SR)
    N = n + pad_
    t = tt(n)
    out = np.zeros((2, N))
    one = np.full(n, 0.5)
    for i in range(voices):
        fr = pcurve(m + rnd(-cents, cents) / 100, n, scoop=scoop * rnd(0.6, 1.5), scoop_t=scoop_t * rnd(0.7, 1.4), vib=vib, vr=rnd(5.0, 5.8), vdel=vdel, fall=fall, fall_t=fall_t, dur=dur, drift=3, frm=frm, slide_t=0.05)
        fr = fr * (1 + 0.004 * filt(noise(n), 25, 0.7) * np.exp(-t / 0.06) * 6)  # 起音时嘴唇还没稳住
        if growl:
            fr = fr * (1 + growl * 0.01 * np.sin(TAU * 27 * t))
        x = _osc(fr, rnd(), 0, one)
        y = np.empty(n)  # 补平频谱
        y[0] = 0
        y[1:] = x[1:] - 0.90 * x[:-1]
        x = 0.35 * x + 1.5 * y
        e = adn(n, dur, a * rnd(0.8, 1.3), 0.14, 0.7, r)
        c = base + fc * (0.30 + 0.75 * v) * e ** 1.3 * (1 + bite * np.exp(-t / 0.05))
        z = lad(x, np.minimum(c, 7500), res, 1.0)
        z = np.tanh(z * drive * (0.8 + 0.9 * v * e)) / drive
        z = (z + 0.7 * filt(z, 1180, 1.6, "bp") + 0.35 * filt(z, 2050, 2.0, "bp") + 0.35 * filt(z, float(mf(m)) * 1.02, 0.9, "bp")) * e
        z += filt(noise(n), 1500, 0.8, "bp") * 0.05 * np.exp(-t / 0.03)  # 吐音气流
        d = int(rnd(0, 0.011 if voices > 1 else 0.001) * SR)
        p = 0.5 if voices == 1 else 0.2 + 0.6 * i / (voices - 1)
        out[0, d:d + n] += z * np.cos(p * np.pi / 2)
        out[1, d:d + n] += z * np.sin(p * np.pi / 2)
    return out / np.sqrt(voices) * v * 1.5


def mute_tpt(m, dur, v=0.8, vib=0.3, wah=0.0, **pc):
    """弱音小号：铜管频谱 + 弱音器的窄共鸣，收掉 3k 以上的刺"""
    n = int((dur + 0.08) * SR)
    t = tt(n)
    pc = {**dict(scoop=0.6, scoop_t=0.05), **pc}
    fr = pcurve(m, n, vib=vib, vr=rnd(5.0, 5.7), vdel=0.25, dur=dur, **pc)
    x = _osc(fr, rnd(), 0, np.full(n, 0.5))
    y = np.empty(n)
    y[0] = 0
    y[1:] = x[1:] - 0.85 * x[:-1]
    x = 0.45 * x + 0.9 * y
    e = adn(n, dur, 0.022, 0.2, 0.8, 0.08)
    c = 1250 if not wah else 800 + wah * np.sin(np.pi * np.clip(t / max(dur, 0.1), 0, 1)) ** 2
    z = filt(x, c, 1.3, "bp") + filt(x, 620, 0.8, "bp") * 0.8 + filt(x, 2200, 2.0, "bp") * 0.18
    z = filt(z, 1500 + 2600 * v * e, 0.6)
    z += filt(noise(n), 1500, 1.0, "bp") * (0.02 + 0.08 * np.exp(-t / 0.02))
    return np.tanh(z * 1.5) * e * v * 0.8


def clarinet(m, dur, v=0.8, vib=0.1, a=0.045, r=0.09, low=1.0, **pc):
    """单簧管/巴松感：奇次分音为主。越轻越暗，长音会自己鼓起来再收，气声跟着簧片振动走"""
    n = int((dur + r) * SR)
    t = tt(n)
    fr = pcurve(m, n, vib=vib, vdel=0.3, dur=dur, **{**dict(scoop=0.35, scoop_t=0.045, drift=4), **pc})
    p = phase_of(fr)
    f = float(mf(m))
    e = adn(n, dur, a * rnd(0.8, 1.3), 0.25, 0.86, r)
    sw = 0.72 + 0.28 * np.sin(np.pi * np.clip((t + 0.12) / max(dur + 0.2, 0.3), 0, 1)) ** 0.7
    br = np.clip(e * sw * (0.55 + 0.5 * v), 0, 1.1)
    x = np.zeros(n)
    for k, am in zip(range(1, 14), (1, .05, .46, .07, .24, .07, .13, .05, .07, .03, .04, .02, .02)):
        if f * k > 7000:
            break
        x += am * low ** (k > 4) / np.sqrt(1 + (f * k / 2300) ** 4) * np.sin(p * k + k * 1.3) * br ** (0.55 * (k - 1))
    ns = noise(n)
    x += filt(ns, np.minimum(fr * 3, 3600), 1.5, "bp") * (0.035 + 0.16 * np.exp(-t / 0.025)) * (0.5 + 0.5 * np.sin(p))
    return x * e * sw * v * 0.62


def bassoon(m, dur, v=0.8, **k):
    n = int((dur + 0.06) * SR)
    fr = pcurve(m, n, vib=0.08, dur=dur, scoop=0.3, scoop_t=0.03)
    x = _osc(fr, rnd(), 1, np.full(n, 0.2))
    y = filt(x, 480, 2.4, "bp") + 0.5 * filt(x, 1150, 2.2, "bp") + 0.45 * filt(x, 260, 0.8, "lp")
    return y * adn(n, dur, 0.02, 0.15, 0.7, 0.06) * v


def tuba(m, dur, v=0.8, **k):
    x = brass(m, dur, v, voices=2, cents=5, fc=520, base=160, bite=0.3, scoop=0.8, scoop_t=0.04, res=0.05, drive=1.0)
    return x


def voice(m, dur, v=0.7, vow="a", to=None, voices=4, cents=12, a=0.25, r=0.45, vib=0.25, air=0.05, **pc):
    """人声：一群人唱元音（PADsynth + 共振峰），可以从一个元音滑到另一个"""
    n = int((dur + r) * SR)
    t = tt(n)
    pc = {**dict(scoop=0.3, scoop_t=0.1), **pc}
    rate = pcurve(m, n, vib=vib, vr=rnd(4.7, 5.5), vdel=rnd(0.2, 0.4), drift=5, **pc) / float(mf(m))
    bw = 6 + cents * 1.4 + voices * 1.5
    st0 = rnd(0, 131070)
    x = _loopread(_padtab(vow, float(m), bw, 2), rate, st0)
    if to and to != vow:
        w = np.clip(t / max(dur * 0.7, 0.08), 0, 1)
        x = x * np.sqrt(1 - w) + _loopread(_padtab(to, float(m), bw, 2), rate, st0) * np.sqrt(w)
    br = filt(noise(n), 1900, 0.6, "bp") * air * (0.35 + 1.2 * np.exp(-t / 0.08))
    return (x + br) * adn(n, dur, a, 0.4, 0.9, r, 3.0) * v * 1.2


def lead(m, dur, v=0.8, shape=0, voices=3, cents=9, fc=3200, res=0.15, a=0.006, d=0.25, s=0.75, r=0.1, env=0.5, vib=0.18, vdel=0.22, frm=None, slide_t=0.05, pw=0.5, sub=0.0, drive=1.0, **pc):
    n = int((dur + r) * SR)
    t = tt(n)
    fr = pcurve(m, n, vib=vib, vdel=vdel, frm=frm, slide_t=slide_t, dur=dur, **pc)
    x = unison(m, n, voices, cents, shape, pw, 0.7, freq=fr)
    if sub:
        x += _osc(fr * 0.5, 0.0, 1, np.full(n, 0.5)) * sub
    e = adn(n, dur, a, d, s, r)
    c = fc * (1 - env + env * np.exp(-t / d)) * (0.6 + 0.5 * v)
    return st(lad, x, c, res, drive) * e * v


def chip(m, dur, v=0.8, pw=0.25, vib=0.15, arp=None, arp_r=30.0, a=0.002, d=0.15, s=0.6, r=0.02, **pc):
    """芯片方波：可带和弦琶音"""
    n = int((dur + r) * SR)
    fr = pcurve(m, n, vib=vib, vr=6.0, vdel=0.15, drift=0, dur=dur, **pc)
    if arp:
        k = (tt(n) * arp_r).astype(int) % len(arp)
        fr = fr * 2.0 ** (np.array(arp)[k] / 12.0)
    x = _osc(fr, 0.0, 1, np.full(n, pw))
    x = np.round(x * 7) / 7  # 低位深
    return filt(x, 5200, 0.6) * adn(n, dur, a, d, s, r) * v * 0.6


def synpluck(m, dur, v=0.8, shape=0, fc=4200, base=260, d=0.12, res=0.25, voices=2, cents=8, amp_d=0.35, r=0.15, pw=0.4):
    n = int((max(dur, 0.12) + r) * SR)
    t = tt(n)
    x = unison(m, n, voices, cents, shape, pw, 0.7)
    c = base + fc * (0.3 + 0.8 * v) * np.exp(-t / d)
    return st(lad, x, c, res) * adsr(max(dur, 0.12), 0.002, amp_d, 0.15, r)[:n] * v


def sbass(m, dur, v=0.8, shape=0, fc=900, base=120, d=0.16, res=0.3, drive=1.6, sub=0.5, voices=1, cents=0, a=0.003, s=0.7, r=0.04, pw=0.5, frm=None):
    """合成贝斯，低音单声道"""
    n = int((dur + r) * SR)
    t = tt(n)
    fr = pcurve(m, n, frm=frm, slide_t=0.05, drift=0)
    x = unison(m, n, voices, cents, shape, pw, 0.0, freq=fr)[0] * 1.4
    c = base + fc * (0.35 + 0.75 * v) * (0.25 + 0.75 * np.exp(-t / d))
    y = lad(x, c, res, drive)
    y += np.sin(phase_of(fr)) * sub
    return np.tanh(y * 1.1) * adn(n, dur, a, 0.2, s, r) * v


def subb(m, dur, v=0.8, h=0.18, a=0.008, r=0.06, frm=None, d=1.5, s=0.8):
    n = int((dur + r) * SR)
    p = phase_of(pcurve(m, n, frm=frm, slide_t=0.08, drift=0))
    return np.tanh((np.sin(p) + h * np.sin(2 * p) + h * 0.5 * np.sin(3 * p)) * 1.2) * adn(n, dur, a, d, s, r) * v


def eguitar(m, dur, v=0.8, gain=6.0, tone=2600, vib=0.0, frm=None, scoop=0.0, rel=0.05, mute=False, fifth=False, **k):
    """电吉他：弦 → 失真 → 箱体低通"""
    kw = dict(t60=4.0, th=0.7, pick=0.14, bright=4000, slope=0.8, rel=rel, vib=vib, frm=frm, scoop=scoop, scoop_t=0.05, noise_amt=0.1)
    if mute:
        kw.update(t60=0.35, th=0.06, bright=2200)
    x = string(m, dur, v, **{**kw, **k})
    if fifth:
        y = string(m + 7, dur, v, **{**kw, **k})
        x = x[:min(len(x), len(y))] + y[:min(len(x), len(y))]
    x = filt(x, 110, 0.7, "hp")
    x = np.tanh(x * gain)
    x = filt(filt(x, tone, 0.8), tone * 1.3, 0.6)
    n = len(x)
    h = int(dur * SR)
    if h < n:
        x[h:] *= np.exp(-np.arange(n - h) / SR / (rel * 0.3))
    return fade(x, 0.001, 0.004) * 0.45 * (0.4 + 0.6 * v)


def theremin(m, dur, v=0.7, frm=None, vib=0.35, **pc):
    n = int((dur + 0.2) * SR)
    p = phase_of(pcurve(m, n, vib=vib, vr=5.6, vdel=0.15, frm=frm, slide_t=0.16, **pc))
    x = np.sin(p) + 0.28 * np.sin(2 * p + 0.5) + 0.12 * np.sin(3 * p) + 0.05 * np.sin(4 * p)
    return x * adn(n, dur, 0.08, 0.3, 0.9, 0.2) * v * 0.6


# ---- 鼓和打击
def kick(v=1.0, f0=48, f1=150, sweep=0.03, dec=0.28, click=0.3, drive=1.4, tone=0.0):
    n = int((dec * 2.2 + 0.05) * SR)
    t = tt(n)
    f = f0 + f1 * np.exp(-t / sweep) + 500 * np.exp(-t / 0.0035) * click
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / dec * 1.6) * (1 - np.exp(-t / 0.0006))
    nn = int(0.012 * SR)
    x[:nn] += filt(noise(nn), 2600, 0.7, "bp") * np.exp(-tt(nn) / 0.0025) * click
    return fade(np.tanh(x * drive) / np.tanh(drive), 0.0003, 0.02) * v


def snare(v=1.0, f=190, dec=0.16, snap=1.0, tone=0.55, nf=2400, bright=7500, ring=0.09):
    n = int((dec * 2.6 + 0.05) * SR)
    t = tt(n)
    x = (np.sin(TAU * np.cumsum(f * (1 + 0.5 * np.exp(-t / 0.008))) / SR) + 0.55 * np.sin(TAU * f * 1.62 * t)) * np.exp(-t / ring * 1.6) * tone
    ns = noise(n)
    w = filt(filt(ns, nf * 0.45, 0.6, "hp"), bright, 0.6)
    x += w * (np.exp(-t / dec * 2.0) * 0.55 + np.exp(-t / 0.012) * 0.5) * snap
    return fade(np.tanh(x * 1.3), 0.0004, 0.02) * v


def gated_snare(v=1.0, gate=0.24, **k):
    """八十年代门限混响军鼓：大房间尾巴被一刀切断"""
    d = snare(1.0, **{**dict(f=172, dec=0.15, tone=0.8, snap=0.9), **k})
    n = int((gate + 0.05) * SR)
    t = tt(n)
    tail = filt(filt(noise(n), 260, 0.7, "hp"), 4200, 0.6)
    tailR = filt(filt(noise(n), 260, 0.7, "hp"), 4200, 0.6)
    g = (0.85 * np.exp(-t / 0.35)) * np.clip((gate - t) / 0.025, 0, 1) * np.clip(t / 0.004, 0, 1)
    out = np.stack([tail * g, tailR * g]) * 0.42
    m = min(n, len(d))
    out[:, :m] += d[:m]
    return out * v


def rim(v=1.0):
    n = int(0.07 * SR)
    t = tt(n)
    return fade((np.sin(TAU * 1720 * t) * np.exp(-t / 0.006) + np.sin(TAU * 820 * t) * np.exp(-t / 0.011) + filt(noise(n), 2500, 1, "bp") * np.exp(-t / 0.003)) * 0.8, 0.0002, 0.01) * v


def clap(v=1.0, dec=0.11, f=1250):
    n = int(0.32 * SR)
    t = tt(n)
    e = np.zeros(n)
    for d0 in (0, 0.0095 + rnd(0, .002), 0.019 + rnd(0, .003)):
        i = int(d0 * SR)
        e[i:] += np.exp(-t[:n - i] / 0.0035)
    i = int(0.027 * SR)
    e[i:] += np.exp(-t[:n - i] / dec * 1.8) * 0.75
    a = filt(noise(n), f, 1.1, "bp") + 0.35 * filt(noise(n), f * 2.4, 0.8, "bp")
    b = filt(noise(n), f * 1.06, 1.1, "bp") + 0.35 * filt(noise(n), f * 2.3, 0.8, "bp")
    return fade(np.stack([a, b]) * e * 1.3, 0.0003, 0.02) * v


def snap(v=1.0):
    n = int(0.12 * SR)
    t = tt(n)
    return fade((filt(noise(n), 1750, 3.0, "bp") * 1.6 + np.sin(TAU * 1500 * t) * 0.3) * np.exp(-t / 0.014), 0.0004, 0.02) * v


_HATF = np.array([205.3, 304.4, 369.6, 522.7, 540.0, 800.0])


def _metal(n, mul=1.9):
    t = tt(n)
    x = np.zeros(n)
    for f in _HATF:
        x += np.sign(np.sin(TAU * f * mul * t * rnd(0.995, 1.005) + rnd(0, 6)))
    return x / 6


def hat(v=1.0, dec=0.035, bright=1.0, hp=7000):
    n = int((dec * 5 + 0.01) * SR)
    t = tt(n)
    x = 0.45 * _metal(n) + 0.8 * noise(n)
    x = filt(filt(x, hp * bright, 0.8, "hp"), 13000, 0.6)
    return fade(x * np.exp(-t / dec), 0.0004, 0.01) * v


def ohat(v=1.0, dec=0.2, **k):
    return hat(v, dec, **k)


def shaker(v=1.0, dec=0.045, f=6200, a=0.018):
    n = int((dec * 4 + a) * SR)
    t = tt(n)
    e = np.where(t < a, (t / a) ** 2, np.exp(-(t - a) / dec * 1.5))
    return fade(filt(noise(n), f, 1.0, "bp") * e, 0.001, 0.01) * v


def tamb(v=1.0, dec=0.12):
    n = int(dec * 4 * SR)
    t = tt(n)
    x = filt(noise(n), 7800, 1.8, "bp")
    for f in (5230, 6870, 8110, 9340):
        x += 0.25 * np.sin(TAU * f * t + rnd(0, 6)) * np.exp(-t / dec * rnd(0.8, 1.6))
    return fade(x * (np.exp(-t / dec * 1.6) * 0.6 + np.exp(-t / 0.012)), 0.001, 0.02) * v


@lru_cache(None)
def _cym(kind, seed):
    reseed(seed)
    L, lo, hi, dec, nz = {"ride": (1.6, 420, 11000, 0.55, 0.12), "crash": (2.6, 300, 12500, 0.8, 0.7), "splash": (0.9, 700, 13000, 0.25, 0.6)}[kind]
    n = int(L * SR)
    t = tt(n)
    out = np.zeros((2, n))
    K = 90
    for i in range(K):
        f = lo * (hi / lo) ** rnd() ** 0.75
        a = rnd(0.3, 1) * (1.0 if f > 2500 else 0.45)
        y = np.sin(TAU * f * t + rnd(0, 6)) * np.exp(-t / (dec * rnd(0.4, 1.4) * (3500 / (f + 1800)) ** 0.4))
        p = rnd()
        out[0] += y * a * np.cos(p * np.pi / 2)
        out[1] += y * a * np.sin(p * np.pi / 2)
    out /= np.sqrt(K)
    for c in range(2):
        out[c] += filt(noise(n), 5200, 0.6, "hp") * np.exp(-t / (dec * 0.5)) * nz
    k = int(0.02 * SR)
    if kind == "ride":
        out[:, :k] += filt(noise(k), 4200, 1.5, "bp") * np.exp(-tt(k) / 0.004) * 0.9
    return st(lambda z: fade(z, 0.0008 if kind == "ride" else 0.003, 0.15), out)


def ride(v=1.0, sd=1):
    return _cym("ride", 100 + sd % 3) * v * 0.55


def crash(v=1.0, sd=1):
    return _cym("crash", 200 + sd % 3) * v * 0.5


def splash(v=1.0, sd=1):
    return _cym("splash", 300 + sd % 2) * v * 0.5


def revcym(v=1.0, L=1.6):
    """倒放镲：拉进下一段用"""
    n = int(L * SR)
    c = _cym("crash", 201)[:, :n]
    e = np.exp(-np.arange(n) / SR / (L * 0.33))
    return (c * e)[:, ::-1] * v


def brush(v=1.0, dur=0.22, f=3600):
    n = int(dur * SR)
    t = tt(n) / dur
    return filt(filt(noise(n), 1200, 0.7, "hp"), f, 0.6) * np.sin(np.pi * t ** 0.7) ** 1.5 * v * 0.6


def tom(v=1.0, f=110, dec=0.3, nz=0.25):
    n = int(dec * 2.8 * SR)
    t = tt(n)
    fr = f * (1 + 0.55 * np.exp(-t / 0.025))
    p = TAU * np.cumsum(fr) / SR
    x = np.sin(p) * np.exp(-t / dec * 1.8) + 0.35 * np.sin(p * 1.59) * np.exp(-t / dec * 3.4) + 0.2 * np.sin(p * 2.14) * np.exp(-t / dec * 5)
    x += filt(noise(n), 1400, 0.6, "bp") * np.exp(-t / 0.012) * nz * 2
    return fade(np.tanh(x * 1.2), 0.0005, 0.02) * v


def taiko(v=1.0, f=62, dec=0.7, stick=0.5):
    """大太鼓/堂鼓：膜的非谐振型 + 桶身 + 鼓槌"""
    n = int(dec * 2.6 * SR)
    t = tt(n)
    p = TAU * np.cumsum(f * (1 + 0.35 * np.exp(-t / 0.03))) / SR
    x = np.zeros(n)
    for r, a, d in ((1, 1, 1), (1.59, .6, .62), (2.14, .42, .45), (2.3, .3, .4), (2.65, .25, .33), (2.92, .2, .3), (3.5, .16, .22), (4.1, .1, .18)):
        x += a * np.sin(p * r + r) * np.exp(-t / (dec * d) * 2.0)
    x += filt(noise(n), 260, 0.8, "bp") * np.exp(-t / 0.05) * 0.9
    x += filt(noise(n), 1500, 0.8, "bp") * np.exp(-t / 0.006) * stick * 2
    return fade(np.tanh(x * 0.9), 0.0006, 0.04) * v


def shime(v=1.0, f=330, dec=0.09):
    n = int(0.35 * SR)
    t = tt(n)
    x = sum(a * np.sin(TAU * f * r * t + r) * np.exp(-t / (dec * d) * 1.4) for r, a, d in ((1, 1, 1), (1.6, .7, .7), (2.2, .5, .5), (2.9, .4, .4)))
    x += filt(noise(n), 2100, 0.9, "bp") * np.exp(-t / 0.008) * 1.2
    return fade(x * 0.6, 0.0004, 0.02) * v


def tsuzumi(v=1.0, f=235, bend=0.5):
    """小鼓“哺”：打完音高往上提"""
    n = int(0.5 * SR)
    t = tt(n)
    fr = f * (1 + bend * (1 - np.exp(-t / 0.07)) * 0.6)
    p = TAU * np.cumsum(fr) / SR
    x = np.sin(p) * np.exp(-t / 0.14) + 0.25 * np.sin(p * 1.6) * np.exp(-t / 0.04)
    x += filt(noise(n), 1100, 1, "bp") * np.exp(-t / 0.005)
    return fade(x, 0.0006, 0.03) * v * 0.8


def block(v=1.0, f=900, dec=0.035, r2=2.42):
    """木鱼/梆子/拍子木"""
    n = int(max(dec * 7, 0.06) * SR)
    t = tt(n)
    x = np.sin(TAU * f * t) * np.exp(-t / dec) + 0.4 * np.sin(TAU * f * r2 * t) * np.exp(-t / dec * 2) + filt(noise(n), f * 1.8, 1.2, "bp") * np.exp(-t / 0.0025) * 0.8
    return fade(x, 0.0003, 0.01) * v * 0.8


def bongo(v=1.0, f=330, dec=0.09):
    n = int(dec * 5 * SR)
    t = tt(n)
    p = TAU * np.cumsum(f * (1 + 0.25 * np.exp(-t / 0.008))) / SR
    x = np.sin(p) * np.exp(-t / dec) + 0.35 * np.sin(p * 1.83) * np.exp(-t / dec * 2.2) + filt(noise(n), 1900, 0.9, "bp") * np.exp(-t / 0.004) * 0.8
    return fade(x, 0.0004, 0.01) * v * 0.8


def cowbell(v=1.0, f=562):
    n = int(0.3 * SR)
    t = tt(n)
    x = np.sign(np.sin(TAU * f * t)) + np.sign(np.sin(TAU * f * 1.504 * t))
    return fade(filt(x, f * 2.2, 1.6, "bp") * (np.exp(-t / 0.02) + 0.35 * np.exp(-t / 0.09)), 0.0005, 0.02) * v * 0.6


def triangle(v=1.0, dec=0.7):
    n = int(dec * 3 * SR)
    t = tt(n)
    x = sum(a * np.sin(TAU * f * t + f) * np.exp(-t / dec * d) for f, a, d in ((1290, .15, 1.2), (3470, .5, 1.4), (5230, .6, 1.2), (7150, .45, 1.8), (8900, .3, 2.4)))
    return fade(x, 0.0008, 0.05) * v * 0.45


def fcym(v=1.0, f=2480, dec=0.9):  # 指钹/碰铃
    n = int(dec * 3 * SR)
    t = tt(n)
    x = sum(a * np.sin(TAU * f * r * t + r) * np.exp(-t / dec * d) for r, a, d in ((1, .8, 1.2), (1.003, .5, 1.2), (2.71, .4, 2.5), (5.2, .15, 5)))
    return fade(x, 0.0008, 0.05) * v * 0.45


def gong(v=1.0, f=88, dec=2.2, bend=-0.03, bright=1.0):
    """锣：音高先跳再滑；bend 为正是小锣（往上），为负是大锣（往下）"""
    n = int(min(dec * 2.2, 5) * SR)
    t = tt(n)
    p = TAU * np.cumsum(f * (1 + bend * (1 - np.exp(-t / 0.18)))) / SR
    x = np.zeros(n)
    for r, a, d in ((1, 1, 1), (1.52, .5, .8), (2.03, .6, .7), (2.74, .5, .6), (3.36, .5, .5), (4.18, .45, .42), (5.43, .4, .34), (6.79, .32, .27), (8.21, .25, .2), (11.3, .16, .14)):
        x += a * (bright if r > 2 else 1) * np.sin(p * r + r * 2) * np.exp(-t / (dec * d) * 2) * (1 - 0.5 * np.exp(-t / (0.01 * r)))
    x += filt(noise(n), 1800, 0.5, "bp") * np.exp(-t / 0.09) * 0.4 * bright
    return fade(np.tanh(x * 0.5), 0.001, 0.2) * v


def timp(m, dur=0.8, v=1.0):
    f = float(mf(m))
    n = int(1.5 * SR)
    t = tt(n)
    p = TAU * np.cumsum(f * (1 + 0.02 * np.exp(-t / 0.04))) / SR
    x = sum(a * np.sin(p * r + r) * np.exp(-t / d) for r, a, d in ((1, 1, .5), (1.504, .6, .4), (1.98, .4, .3), (2.44, .2, .22), (0.63, .25, .1)))
    x += filt(noise(n), 300, 0.7, "bp") * np.exp(-t / 0.03)
    return fade(x * 0.6, 0.001, 0.1) * v


def drop(v=1.0, f=700, up=1.8, dec=0.05):
    """水泡/水滴：频率往上翘的衰减正弦"""
    n = int(dec * 6 * SR)
    t = tt(n)
    fr = f * (1 + up * t / (dec * 4))
    return fade(np.sin(TAU * np.cumsum(fr) / SR) * np.exp(-t / dec), 0.001, 0.01) * v


def chalk(v=1.0, f=2300, dec=0.018, drag=0.0):
    """粉笔：点在黑板上“笃”，drag 秒数为拖笔的沙沙声"""
    n = int((max(dec * 7, 0.05) + drag) * SR)
    t = tt(n)
    ns = noise(n)
    x = (filt(ns, f, 4, "bp") * 1.5 + np.sin(TAU * 540 * t) * 0.8 + np.sin(TAU * f * 0.72 * t) * 0.3) * np.exp(-t / dec)
    if drag:
        g = np.clip(t / 0.02, 0, 1) * np.clip((drag - t) / 0.03, 0, 1)
        x += filt(ns, f * 1.35, 2.2, "bp") * g * (0.6 + 0.4 * np.sin(TAU * 31 * t)) * 0.35
    return fade(x, 0.0003, 0.01) * v


def paper(v=1.0, dur=0.16, f=3800):
    """纸片/翻页：一串随机细碎爆裂"""
    n = int(dur * SR)
    t = tt(n)
    x = noise(n) * np.abs(filt(noise(n), 60, 0.7)) * 9
    return fade(filt(x, f, 0.8, "bp") * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.8, 0.001, 0.01) * v


def ruler(v=1.0, f=150, up=1.6, dur=0.5):
    """弹尺子“嘚楞楞”"""
    n = int(dur * SR)
    t = tt(n)
    fr = f * up ** (t / dur)
    p = TAU * np.cumsum(fr) / SR
    x = np.sin(p) + 0.5 * np.sin(2 * p) + 0.35 * np.sin(3 * p) * np.sign(np.sin(p)) + 0.3 * np.clip(np.sin(p), 0, 1) ** 8
    return fade(x * np.exp(-t / dur * 3.2), 0.001, 0.02) * v * 0.6


def zap(v=1.0, f0=2400, f1=120, dur=0.12):
    n = int(dur * SR)
    t = tt(n)
    f = f1 + (f0 - f1) * np.exp(-t / dur * 5)
    return fade(np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / dur * 3), 0.0004, 0.01) * v


def grain(v=1.0, f=1800, dur=0.02, q=5):
    n = int(dur * SR)
    return fade(filt(noise(n), f, q, "bp") * np.hanning(n) * 2.2, 0.0005, 0.002) * v


def crush(x, bits=6, hold=4):
    """降位深降采样"""
    q = 2 ** (bits - 1)
    y = x[..., (np.arange(x.shape[-1]) // hold) * hold]
    return np.round(y * q) / q


def scratch(pat, v=1.0, kind="ah"):
    """刮碟：先合成一声“啊—飒”，再按推拉曲线来回读。pat=[(时长秒, 起点0~1, 终点0~1), ...]"""
    L = int(0.55 * SR)
    t = tt(L)
    src = _osc(155 * (1 + 0.12 * np.sin(TAU * 3 * t)), 0.0, 0, t)
    src = (filt(src, 760, 4, "bp") + filt(src, 1250, 5, "bp") + 0.5 * filt(src, 2500, 5, "bp")) * np.exp(-t / 0.4) + filt(noise(L), 2600, 1.2, "bp") * 0.5 * np.exp(-t / 0.25)
    seg = []
    for d, a, b in pat:
        n = int(d * SR)
        x = 0.5 - 0.5 * np.cos(np.pi * np.arange(n) / n)
        seg.append((a + (b - a) * x) * (L - 2))
    pos = np.concatenate(seg)
    spd = np.abs(np.gradient(pos))
    y = _playback(src, pos) * np.clip(spd * 1.6, 0, 1)
    return fade(filt(y, 5200, 0.6), 0.002, 0.006) * v * 1.2


# ============================================================ ③ 混音
def biquad(kind, f, g=0.0, q=0.707):
    """返回 (b, a)，RBJ 公式"""
    w = TAU * f / SR
    A = 10 ** (g / 40)
    c, s = np.cos(w), np.sin(w)
    al = s / (2 * q)
    if kind == "hp":
        b, a = [(1 + c) / 2, -(1 + c), (1 + c) / 2], [1 + al, -2 * c, 1 - al]
    elif kind == "lp":
        b, a = [(1 - c) / 2, 1 - c, (1 - c) / 2], [1 + al, -2 * c, 1 - al]
    elif kind == "bp":
        b, a = [al, 0, -al], [1 + al, -2 * c, 1 - al]
    elif kind == "pk":
        b, a = [1 + al * A, -2 * c, 1 - al * A], [1 + al / A, -2 * c, 1 - al / A]
    elif kind == "ls":
        r = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) - (A - 1) * c + r), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - r)]
        a = [(A + 1) + (A - 1) * c + r, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - r]
    elif kind == "hs":
        r = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)]
        a = [(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r]
    else:
        raise ValueError(kind)
    return np.array(b), np.array(a)


def resp(specs, N):
    """一串滤波器在 N 点环形频域上的响应"""
    w = np.exp(-1j * TAU * np.arange(N // 2 + 1) / N)
    H = np.ones(N // 2 + 1, complex)
    for s in specs:
        kind, f = s[0], s[1]
        if kind in ("hp", "lp", "bp"):
            b, a = biquad(kind, f, 0, s[2] if len(s) > 2 else 0.707)
        else:
            b, a = biquad(kind, f, s[2], s[3] if len(s) > 3 else 0.8)
        H *= (b[0] + b[1] * w + b[2] * w * w) / (a[0] + a[1] * w + a[2] * w * w)
    return H


def cfilter(x, specs):
    """环形滤波（等价于循环放了无数遍之后的稳态）"""
    N = x.shape[-1]
    return sfft.irfft(sfft.rfft(x, axis=-1, workers=2) * resp(specs, N), N, axis=-1, workers=2)


@lru_cache(None)
def make_ir(t60, pre=0.012, bright=0.5, size=1.0, seed=5, low=1.1):
    """合成一条立体声混响：早期反射 + 分频段衰减的扩散尾巴"""
    n = int((t60 * 1.15 + pre + 0.1) * SR)
    rg = np.random.default_rng(seed)
    t = np.arange(n) / SR
    fr = np.fft.rfftfreq(n, 1 / SR)
    out = np.zeros((2, n))
    edges = [0, 180, 400, 900, 2000, 4200, 8000, 22050]
    mult = [low, 1.05, 1.0, 0.85, 0.45 + 0.4 * bright, 0.25 + 0.4 * bright, 0.14 + 0.3 * bright]
    gains = [0.55, 0.9, 1.0, 0.9, 0.45 + 0.5 * bright, 0.2 + 0.6 * bright, 0.06 + 0.5 * bright]
    for c in range(2):
        for b in range(7):
            W = np.fft.rfft(rg.standard_normal(n))
            lo, hi = edges[b], edges[b + 1]
            mask = 1 / (1 + (lo / np.maximum(fr, 1)) ** 8) if lo else np.ones_like(fr)
            mask = mask / (1 + (fr / hi) ** 8)
            out[c] += np.fft.irfft(W * mask, n) * np.exp(-6.91 * t / (t60 * mult[b])) * gains[b]
        out[c] *= 1 - np.exp(-t / (0.012 * size))
        p = int(pre * SR)
        out[c] = np.concatenate([np.zeros(p), out[c][:n - p]])
        for k in range(9):  # 早期反射
            d = int((0.006 + 0.055 * size * rg.random()) * SR)
            out[c][d] += rg.choice([-1, 1]) * (0.8 - k * 0.07) * 3.0
    out /= np.sqrt(np.sum(out ** 2) / 2)
    return out


def cconv(x, ir):
    """环形卷积：混响尾巴自动绕回开头"""
    N = x.shape[-1]
    if ir.shape[-1] > N:
        L = ir.shape[-1]
        z = np.zeros((2, (L // N + 1) * N))
        z[:, :L] = ir
        ir = z.reshape(2, -1, N).sum(1)
    H = sfft.rfft(ir, N, axis=-1, workers=2)
    return sfft.irfft(sfft.rfft(x, axis=-1, workers=2) * H, N, axis=-1, workers=2)


def cyc(rate, N):
    """把 LFO 频率凑成整圈，循环处才接得上"""
    T = N / SR
    return max(1, round(rate * T)) / T


def chorus(x, rate=0.6, depth=0.0025, base=0.012, mix=0.5):
    N = x.shape[-1]
    t = np.arange(N) / SR
    r = cyc(rate, N)
    out = np.empty_like(x)
    for c in range(2):
        d1 = (base + depth * np.sin(TAU * r * t + c * 1.57)) * SR
        d2 = (base * 1.6 + depth * np.sin(TAU * r * t + c * 1.57 + 2.6)) * SR
        out[c] = x[c] * (1 - mix * 0.35) + mix * 0.6 * (_vdelay(x[c], d1) + _vdelay(x[1 - c], d2) * 0.6)
    return out


def wow(x, cents=9, rate=0.55, flutter=2.0):
    """磁带抖晃：整体音高慢慢飘"""
    N = x.shape[-1]
    t = np.arange(N) / SR
    r1, r2 = cyc(rate, N), cyc(6.3, N)
    a1 = (2 ** (cents / 1200) - 1) / (TAU * r1)
    a2 = (2 ** (flutter / 1200) - 1) / (TAU * r2)
    d = (a1 * (1 + np.sin(TAU * r1 * t)) + a2 * (1 + np.sin(TAU * r2 * t)) + 0.001) * SR
    return np.stack([_vdelay(x[0], d), _vdelay(x[1], d)])


def phaser(x, rate=0.2, lo=300, hi=1800, stages=6, fb=0.35):
    N = x.shape[-1]
    t = np.arange(N) / SR
    r = cyc(rate, N)
    out = np.empty_like(x)
    P = min(N, 2 * SR)
    for c in range(2):
        l = lo * (hi / lo) ** (0.5 + 0.5 * np.sin(TAU * r * t + c * 0.8))
        y = _phaser(np.concatenate([x[c, N - P:], x[c]]), np.concatenate([l[N - P:], l]), stages, fb)
        out[c] = y[P:]
    return out


def pingpong(x, d, fb=0.4, mix=0.3, hp=250, lp=3200, taps=7):
    """乒乓延迟，回声越来越暗"""
    D = int(round(d * SR))
    e = cfilter(np.stack([x.mean(0)] * 2), [("hp", hp), ("lp", lp)])[0]
    out = x.copy()
    H = resp([("lp", lp * 1.2, 0.6)], x.shape[-1])
    E = sfft.rfft(e, workers=2)
    N = x.shape[-1]
    for k in range(1, taps + 1):
        y = np.roll(sfft.irfft(E, N, workers=2), D * k) * mix * fb ** (k - 1)
        a, b = (0.95, 0.3) if k % 2 else (0.3, 0.95)
        out[0] += y * a
        out[1] += y * b
        E = E * H
    return out


def widen(x, w=1.0):
    m, s = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2 * w
    return np.stack([m + s, m - s])


def panst(x, p):
    """等功率声像，p -1~1"""
    a = (p + 1) * np.pi / 4
    if x.ndim == 1:
        return np.stack([x * np.cos(a), x * np.sin(a)]) * 1.0
    return np.stack([x[0] * np.cos(a), x[1] * np.sin(a)]) * np.sqrt(2)


_KB = None


def _kw(N):
    # ITU-R BS.1770 K 加权（44.1k 系数由模拟原型重算）
    f0, G, Q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    K = np.tan(np.pi * f0 / SR)
    Vh = 10 ** (G / 20)
    Vb = Vh ** 0.4996667741545416
    a0 = 1 + K / Q + K * K
    b1 = [(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0]
    a1 = [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    f0, Q = 38.13547087602444, 0.5003270373238773
    K = np.tan(np.pi * f0 / SR)
    a0 = 1 + K / Q + K * K
    b2 = [1, -2, 1]
    a2 = [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    w = np.exp(-1j * TAU * np.arange(N // 2 + 1) / N)
    H = 1
    for b, a in ((b1, a1), (b2, a2)):
        H = H * (b[0] + b[1] * w + b[2] * w * w) / (a[0] + a[1] * w + a[2] * w * w)
    return H


def kweight(x):
    N = x.shape[-1]
    return sfft.irfft(sfft.rfft(x, axis=-1, workers=2) * _kw(N), N, axis=-1, workers=2)


def lufs(x):
    """门限积分响度"""
    y = kweight(x)
    h = int(0.1 * SR)
    p = (y ** 2).sum(0)
    m = len(p) // h
    if m < 4:
        return -0.691 + 10 * np.log10(np.mean(p) + 1e-12)
    b = p[:m * h].reshape(m, h).mean(1)
    b = np.concatenate([b, b[:3]])
    z = (b[:-3] + b[1:-2] + b[2:-1] + b[3:]) / 4
    z = z[z > 10 ** ((-70 + 0.691) / 10)]
    if len(z) == 0:
        return -99.0
    g = np.mean(z)
    z = z[z > g * 0.1]
    return -0.691 + 10 * np.log10(np.mean(z))


def comp(x, thr=-18, ratio=2.0, att=0.02, rel=0.18, knee=6, makeup=0.0):
    """立体声联动压缩，环形"""
    N = x.shape[-1]
    B = 32
    m = N // B
    p = (x ** 2).mean(0)
    l = np.sqrt(np.maximum(p[:m * B].reshape(m, B).mean(1), 1e-12))
    lev = 20 * np.log10(l + 1e-9) + 3
    g = _comp_gain(lev, thr, ratio, 1 - np.exp(-B / SR / att), 1 - np.exp(-B / SR / rel), knee)
    gi = np.interp(np.arange(N), np.arange(m) * B + B / 2, g, period=N)
    return x * 10 ** ((gi + makeup) / 20)


def limiter(x, ceil=-1.5, look=0.004, rel=0.09):
    """前瞻限幅（按 4 倍过采样真峰值算），环形"""
    N = x.shape[-1]
    c = 10 ** (ceil / 20)
    X = sfft.rfft(x, axis=-1, workers=2)
    Z = np.zeros((2, 4 * N // 2 + 1), complex)
    Z[:, :X.shape[1]] = X
    up = np.abs(sfft.irfft(Z, 4 * N, axis=-1, workers=2) * 4).max(0).reshape(N, 4).max(1)
    need = np.maximum(up / c, 1.0)
    if need.max() <= 1.0:
        return x
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    L = int(look * SR) | 1
    pk = maximum_filter1d(np.log(need), 2 * L + 1, mode="wrap")
    # 释放：指数回落，跑两圈
    pk = _rel(pk, np.exp(-1 / SR / rel))
    g = uniform_filter1d(pk, L, mode="wrap")
    return x * np.exp(-g)


@nb.njit(cache=True, fastmath=True)
def _rel(p, k):
    n = len(p)
    out = np.empty(n)
    g = 0.0
    for r in range(2):
        for i in range(n):
            g = max(p[i], g * k)
            out[i] = g
    return out


# ---- 琴身共鸣：给拨弦、弓弦、钢琴“装上木头箱子”
_BODY = {
    "guitar": ((104, .9, .16), (207, 1.0, .11), (285, .5, .08), (398, .7, .07), (545, .55, .05), (790, .4, .04), (1130, .3, .03), (1620, .22, .02), (2350, .15, .015)),
    "violin": ((275, .8, .07), (445, 1.0, .06), (560, .8, .05), (890, .6, .035), (1210, .6, .03), (1700, .4, .02), (2500, .6, .015), (3050, .4, .012)),
    "cello": ((98, .8, .12), (178, 1.0, .09), (235, .8, .08), (420, .6, .05), (610, .5, .04), (980, .4, .03), (1600, .3, .02)),
    "skin": ((290, .7, .03), (410, 1.0, .035), (640, .9, .028), (900, .7, .022), (1350, .6, .016), (1950, .4, .012), (2700, .25, .008)),
    "qin": ((72, .7, .22), (128, 1.0, .18), (193, .7, .14), (310, .6, .10), (470, .4, .08), (720, .3, .05), (1150, .2, .03)),
    "toy": ((420, .8, .04), (760, 1.0, .035), (1240, .6, .025), (1900, .4, .018)),
    "horn": ((420, .5, .02), (980, 1.0, .015), (1500, .7, .012), (2300, .35, .008)),
}


@lru_cache(None)
def body_ir(kind, amt, seed=4):
    rg = np.random.default_rng(seed)
    n = int(0.55 * SR)
    t = tt(n)
    out = np.zeros((2, n))
    if kind == "piano":  # 音板：密集的短扩散
        for c in range(2):
            w = rg.standard_normal(n)
            lo = filt(w, 900, 0.6) * np.exp(-t / 0.11) * 1.6 + filt(w, 2600, 0.6) * np.exp(-t / 0.045)
            out[c] = lo * (1 - np.exp(-t / 0.002))
    else:
        for c in range(2):
            for f, a, d in _BODY[kind]:
                out[c] += a * np.sin(TAU * f * (1 + rg.uniform(-.01, .01)) * t + rg.uniform(0, 6)) * np.exp(-t / d) * np.sqrt(0.05 / d)
            out[c] += 0.25 * filt(rg.standard_normal(n), 1800, 0.6) * np.exp(-t / 0.012)
    out /= np.sqrt(np.sum(out ** 2) / 2)
    out *= amt
    out[:, 0] += 1.0
    return out


def body(kind, amt=0.7):
    ir = body_ir(kind, amt)
    return lambda x: cconv(x, ir)


def boom(v=1.0, f=38, dec=0.9):
    """低频坠落：给 Boss 段的重拍垫底"""
    n = int(dec * 2 * SR)
    t = tt(n)
    fr = f * (1 + 1.6 * np.exp(-t / 0.09))
    x = np.sin(TAU * np.cumsum(fr) / SR) * np.exp(-t / dec * 2.2)
    x = np.tanh(x * 2.2) / 1.1 + filt(noise(n), 240, 0.7) * np.exp(-t / 0.12) * 0.5
    return fade(x, 0.002, 0.05) * v


def slamhit(v=1.0, f=54, bright=0.5):
    """Boss 重击：大鼓 + 失真底鼓 + 房间里的一声“轰”"""
    a = taiko(1.0, f, 0.5, 0.4)
    b = kick(1.0, 42, 170, 0.035, 0.34, 0.35, 3.0)
    n = max(len(a), len(b))
    x = np.zeros(n)
    x[:len(a)] += a * 0.8
    x[:len(b)] += b
    t = tt(n)
    x += filt(filt(noise(n), 150, 0.7, "hp"), 1400, 0.6) * np.exp(-t / 0.09) * bright
    return fade(np.tanh(x * 1.1), 0.0004, 0.05) * v
