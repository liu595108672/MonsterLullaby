#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""程序化生成《小小骑士》的全部音效与循环氛围音乐（纯标准库，无需 numpy）。"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
random.seed(7)


def write(name, samples, peak=0.85):
    m = max(1e-9, max(abs(s) for s in samples))
    k = peak / m
    data = array_i16([int(max(-1.0, min(1.0, s * k)) * 32767) for s in samples])
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print("wrote", name, "%.2fs" % (len(samples) / SR))


def array_i16(vals):
    return struct.pack("<%dh" % len(vals), *vals)


def silence(sec):
    return [0.0] * int(SR * sec)


def add(buf, other, at=0.0, gain=1.0):
    off = int(at * SR)
    need = off + len(other)
    if len(buf) < need:
        buf.extend([0.0] * (need - len(buf)))
    for i, s in enumerate(other):
        buf[off + i] += s * gain


def env_ad(n, attack=0.004, power=2.0):
    a = max(1, int(attack * SR))
    out = []
    for i in range(n):
        if i < a:
            out.append(i / a)
        else:
            out.append((1.0 - (i - a) / max(1, n - a)) ** power)
    return out


def tone(freq, dur, wave_type="sine", detune=0.0, vibrato=0.0):
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = freq * (1.0 + vibrato * math.sin(2 * math.pi * 4.5 * t))
        ph += 2 * math.pi * f / SR
        if wave_type == "sine":
            v = math.sin(ph)
        elif wave_type == "saw":
            v = 2.0 * ((ph / (2 * math.pi)) % 1.0) - 1.0
        else:  # square-ish
            v = 1.0 if math.sin(ph) >= 0 else -1.0
        if detune:
            v += 0.5 * math.sin(ph * (1.0 + detune))
        out.append(v)
    return out


def noise(dur, lo=0.0, hi=1.0):
    """简单一阶低通噪声，cutoff 用 lo/hi 粗调。"""
    n = int(SR * dur)
    out = []
    y = 0.0
    a = max(0.01, min(0.99, hi))
    for i in range(n):
        x = random.uniform(-1, 1)
        y = y + a * (x - y)
        out.append(y * (1.0 - lo) + x * lo)
    return out


def apply_env(sig, attack=0.004, power=2.0):
    e = env_ad(len(sig), attack, power)
    return [s * g for s, g in zip(sig, e)]


def mix(*parts):
    n = max(len(p) for p in parts)
    out = [0.0] * n
    for p in parts:
        for i, s in enumerate(p):
            out[i] += s
    return out


def sweep(f0, f1, dur, wave_type="sine", power=1.6):
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** t
        ph += 2 * math.pi * f / SR
        out.append(math.sin(ph) if wave_type == "sine" else (2.0 * ((ph / (2 * math.pi)) % 1.0) - 1.0))
    return apply_env(out, 0.003, power)


# ---------------------------------------------------------------- 音效
write("ui", apply_env(mix(sweep(1250, 880, 0.07), [s * 0.35 for s in apply_env(noise(0.03, 0, 0.5), 0.0005)]), 0.001, 3.0), 0.5)

write("swing", apply_env(mix(noise(0.22, 0.02, 0.30), [s * 0.35 for s in sweep(320, 90, 0.22)]), 0.005, 2.6), 0.55)

write("shoot", mix(sweep(1150, 340, 0.16), [s * 0.4 for s in apply_env(noise(0.12, 0.05, 0.45), 0.001)]), 0.5)

thump = apply_env(tone(150, 0.09, "sine"), 0.001, 3.0)
write("hit", mix([s * 0.7 for s in apply_env(noise(0.07, 0.0, 0.6), 0.0005)], [s * 0.9 for s in thump]), 0.55)

write("hit_crit", mix(sweep(2100, 1500, 0.16), [s * 0.5 for s in sweep(3100, 2400, 0.12)], [s * 0.4 for s in apply_env(noise(0.1, 0.2, 0.8), 0.0005)]), 0.6)

write("hurt", mix(sweep(190, 75, 0.28, "saw"), [s * 0.5 for s in apply_env(noise(0.18, 0.0, 0.35), 0.001, 1.6)]), 0.65)

pick = tone(880, 0.10) + [s * 0.9 for s in tone(1320, 0.12)]
write("pickup", apply_env(pick, 0.002, 2.2), 0.45)

coin = [s * 0.9 for s in tone(1568, 0.07)] + [s * 0.9 for s in tone(2093, 0.12)]
write("coin", apply_env(coin, 0.001, 2.6), 0.4)

lv = []
for i, f in enumerate([523, 659, 784, 1046]):
    lv += [s * 0.8 for s in apply_env(tone(f, 0.16), 0.002, 1.6)]
write("levelup", lv, 0.6)

write("explode", mix([s * 1.0 for s in apply_env(noise(0.55, 0.0, 0.18), 0.004, 1.6)], [s * 0.7 for s in sweep(150, 40, 0.5)]), 0.75)

write("death", mix(sweep(240, 55, 0.7, "saw"), [s * 0.35 for s in apply_env(noise(0.5, 0.0, 0.2))]), 0.6)

roar = []
n = int(SR * 1.2)
ph = 0.0
for i in range(n):
    t = i / SR
    f = 88 + 16 * math.sin(2 * math.pi * 5.5 * t) + 6 * math.sin(2 * math.pi * 13 * t)
    ph += 2 * math.pi * f / SR
    v = math.sin(ph) + 0.5 * math.sin(ph * 2.01) + 0.25 * math.sin(ph * 3.02)
    roar.append(v)
roar = apply_env(roar, 0.12, 1.5)
write("boss_roar", mix(roar, [s * 0.5 for s in apply_env(noise(1.2, 0.0, 0.12), 0.15, 1.4)]), 0.8)

rev = mix(tone(392, 0.9), [s * 0.7 for s in tone(523, 0.9)], [s * 0.6 for s in tone(659, 0.9)], [s * 0.25 for s in tone(1568, 0.9, vibrato=0.01)])
write("revive", apply_env(rev, 0.01, 1.3), 0.65)

win = []
for i, f in enumerate([523, 659, 784, 1046, 1318]):
    win += [s * 0.75 for s in apply_env(tone(f, 0.26), 0.003, 1.4)]
write("win", win, 0.7)

# ---------------------------------------------------------------- 循环氛围音乐（48s）
DUR = 48.0
n = int(SR * DUR)
print("rendering ambience %d samples..." % n)
buf = [0.0] * n
# 低频持续音
for i in range(n):
    t = i / SR
    lfo = 0.72 + 0.28 * math.sin(2 * math.pi * 0.037 * t)
    lfo2 = 0.7 + 0.3 * math.sin(2 * math.pi * 0.021 * t + 1.3)
    v = (0.55 * math.sin(2 * math.pi * 55.0 * t) * lfo
         + 0.32 * math.sin(2 * math.pi * 82.4 * t + 0.7) * lfo2
         + 0.16 * math.sin(2 * math.pi * 110.0 * t) * (0.6 + 0.4 * math.sin(2 * math.pi * 0.05 * t)))
    buf[i] += v
# 风声
y = 0.0
for i in range(n):
    t = i / SR
    x = random.uniform(-1, 1)
    y = y + 0.025 * (x - y)
    swell = 0.5 + 0.5 * math.sin(2 * math.pi * 0.017 * t + 2.0)
    buf[i] += y * 3.2 * swell
# 远处的钟声
for start in [5.0, 17.0, 29.5, 41.0]:
    for k, f in enumerate([220.0, 330.0, 440.0]):
        length = 3.4
        nn = int(SR * length)
        off = int(start * SR)
        for i in range(nn):
            if off + i >= n:
                break
            t = i / SR
            e = math.exp(-1.35 * t)
            buf[off + i] += 0.16 / (k + 1) * e * math.sin(2 * math.pi * f * t)
# 首尾淡入淡出，避免循环爆音
fade = int(SR * 0.6)
for i in range(fade):
    g = i / fade
    buf[i] *= g
    buf[n - 1 - i] *= g
write("ambience", buf, 0.5)
print("all audio done")
