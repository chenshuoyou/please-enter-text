# 生成十九张画 + 终曲的背景音乐：python make_worlds.py [曲名...] --out=目录 [--wav]
# 每首两层：<id>_base.ogg（平时）、<id>_boss.ogg（打 Boss 时叠加），等长、同起点、无缝循环。
import sys, os, json, time, subprocess, wave
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from zsynth import SR, lufs
from zsong import BASE_DUCK
import importlib

FF = r"D:/tool/videodown/Nickvision Parabolic/Release/ffmpeg.exe"
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../audio/music/worlds"))


def songs():
    d = {}
    for f in ("score_a", "score_b", "score_c", "score_d", "score_e"):
        try:
            mod = importlib.import_module(f)
        except ModuleNotFoundError as e:
            if e.name != f:
                raise
            continue
        for fn in mod.SONGS:
            d[fn.__name__] = fn
    return d


def wav(p, x):
    rg = np.random.default_rng(1)
    d = (rg.random(x.shape) - rg.random(x.shape)) / 32768  # 抖动
    y = np.clip(np.round((x + d) * 32767), -32768, 32767).astype(np.int16)
    with wave.open(p, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(y.T.tobytes())


def main():
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    o = dict(x[2:].split("=", 1) if "=" in x else (x[2:], "1") for x in sys.argv[1:] if x.startswith("--"))
    wd = o.get("wav", os.path.join(os.environ.get("TEMP", "."), "bgm_wav"))
    out = o.get("out", OUT)
    os.makedirs(wd, exist_ok=True); os.makedirs(out, exist_ok=True)
    S = songs()
    for id in a or list(S):
        t0 = time.time()
        s = S[id]()
        t1 = time.time()
        b, k = s.render()
        assert b.shape == k.shape == (2, s.N) and np.all(np.isfinite(b)) and np.all(np.isfinite(k))
        for n, x in (("base", b), ("boss", k)):
            if n == "boss" and not s.has_boss:
                continue
            p = "%s/%s_%s.wav" % (wd, id, n)
            wav(p, x)
            if o.get("ogg", "1") != "0":
                subprocess.run([FF, "-nostdin", "-y", "-loglevel", "error", "-i", p, "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", o.get("q", "4"), "%s/%s_%s.ogg" % (out, id, n)], check=True)
        info = dict(id=id, name=s.name, bpm=s.bpm, bars=s.bars, beats=s.beats, key=s.key, sec=s.N / SR, n=s.N, base=round(lufs(b), 2), boss=round(lufs(k), 2) if s.has_boss else 0, sum=round(lufs(b * BASE_DUCK + k), 2), pk=round(float(np.abs(b * BASE_DUCK + k).max()), 3))
        json.dump(info, open("%s/%s.json" % (wd, id), "w", encoding="utf-8"), ensure_ascii=False)
        print("%-7s %5.1fs 平时 %.1f Boss %.1f 叠加 %.1f 峰 %.2f | 谱 %.0fs 混 %.0fs" % (id, s.N / SR, info["base"], info["boss"], info["sum"], info["pk"], t1 - t0, time.time() - t1), flush=True)
        for kk, v in s.clashes().items():
            print("    半音相撞", kk, len(v), v[:4])
        lead = [c.name for c in s.chs.values() if c.chk and c.layer == "base" and c.lu >= -5]
        o2 = s.outside(lead)
        if o2:
            print("    长音刺耳？", o2[:8])


if __name__ == "__main__":
    main()
