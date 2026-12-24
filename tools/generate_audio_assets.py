#!/usr/bin/env python3
"""
《次元暴走：梗王肉鸽》零依赖音频资产生成器（Python 3 标准库，无需 pip 安装任何包）。
在项目根目录运行：
    python tools/generate_audio_assets.py
即可在 assets/audio/sfx/ 与 assets/audio/bgm/ 中生成 19 个高辨识度赛博街机音效（WAV, 44.1kHz 16-bit）
与 1 首无缝循环电子合成器备用战斗 BGM（WAV）。
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 44100


def _clamp(x: float) -> float:
    if x > 1.0:
        return 1.0
    if x < -1.0:
        return -1.0
    return x


def _soft_clip(x: float, drive: float = 1.6) -> float:
    return math.tanh(x * drive) / math.tanh(drive)


def _write_wav(path: str, samples: list[float], sample_rate: int = SAMPLE_RATE) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max((abs(s) for s in samples), default=1.0)
    norm = 0.92 / peak if peak > 0.92 else 1.0
    frames = bytearray()
    for s in samples:
        v = int(_clamp(s * norm) * 32767.0)
        frames += struct.pack("<h", v)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(bytes(frames))


def _env_ad(t: float, attack: float, duration: float, curve: float = 2.0) -> float:
    if t < 0.0 or t >= duration:
        return 0.0
    if attack > 0.0 and t < attack:
        return t / attack
    rem = (duration - t) / max(duration - attack, 1e-6)
    return max(rem, 0.0) ** curve


def _synth_hit_normal() -> list[float]:
    rng = random.Random(101)
    dur = 0.11
    n = int(SAMPLE_RATE * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 260.0 * math.exp(-t * 28.0) + 55.0
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        body = math.sin(phase) * _env_ad(t, 0.002, dur, 2.2)
        snap = (rng.uniform(-1.0, 1.0)) * _env_ad(t, 0.001, 0.032, 2.8) * 0.55
        out.append(_soft_clip(body * 0.85 + snap, 1.8))
    return out


def _synth_hit_crit() -> list[float]:
    rng = random.Random(102)
    dur = 0.20
    n = int(SAMPLE_RATE * dur)
    out = []
    p1 = p2 = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f1 = 420.0 * math.exp(-t * 22.0) + 65.0
        f2 = 1380.0 * math.exp(-t * 14.0) + 620.0
        p1 += 2.0 * math.pi * f1 / SAMPLE_RATE
        p2 += 2.0 * math.pi * f2 / SAMPLE_RATE
        punch = math.sin(p1) * _env_ad(t, 0.002, 0.14, 1.9)
        ring = (math.sin(p2) + 0.5 * math.sin(p2 * 1.5)) * _env_ad(t, 0.001, dur, 2.4) * 0.55
        noise = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.001, 0.045, 2.5) * 0.45
        out.append(_soft_clip(punch * 0.9 + ring + noise, 2.2))
    return out


def _synth_hit_super_crit() -> list[float]:
    rng = random.Random(103)
    dur = 0.30
    n = int(SAMPLE_RATE * dur)
    out = []
    p1 = p2 = p3 = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f1 = 520.0 * math.exp(-t * 16.0) + 52.0
        f2 = 1760.0 + 420.0 * math.sin(t * 95.0)
        f3 = 2637.0 * math.exp(-t * 4.0)
        p1 += 2.0 * math.pi * f1 / SAMPLE_RATE
        p2 += 2.0 * math.pi * f2 / SAMPLE_RATE
        p3 += 2.0 * math.pi * f3 / SAMPLE_RATE
        sub = math.sin(p1) * _env_ad(t, 0.002, 0.22, 1.7)
        shimmer = (math.sin(p2) * 0.45 + math.sin(p3) * 0.35) * _env_ad(t, 0.003, dur, 2.0)
        crack = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.001, 0.06, 2.2) * 0.55
        out.append(_soft_clip(sub * 0.95 + shimmer + crack, 2.5))
    return out


def _synth_wpn_katana() -> list[float]:
    rng = random.Random(201)
    dur = 0.19
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 1450.0 * math.exp(-t * 16.0) + 210.0
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        raw_n = rng.uniform(-1.0, 1.0)
        lp = lp * 0.72 + raw_n * 0.28
        hp = raw_n - lp
        whoosh = hp * _env_ad(t, 0.012, dur, 1.6) * 0.65
        plasma = (math.sin(p) + 0.35 * math.sin(p * 2.03)) * _env_ad(t, 0.004, dur, 2.1) * 0.55
        out.append(_soft_clip(whoosh + plasma, 1.7))
    return out


def _synth_wpn_sword_wave() -> list[float]:
    rng = random.Random(202)
    dur = 0.26
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 920.0 + 780.0 * math.exp(-t * 12.0) - 340.0 * t
        p += 2.0 * math.pi * max(freq, 180.0) / SAMPLE_RATE
        beam = (math.sin(p) + 0.4 * math.sin(p * 1.99)) * _env_ad(t, 0.008, dur, 1.8)
        air = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.015, dur, 2.2) * 0.28
        out.append(_soft_clip(beam * 0.75 + air, 1.9))
    return out


def _synth_wpn_keycap() -> list[float]:
    rng = random.Random(203)
    dur = 0.075
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 1950.0 * math.exp(-t * 42.0) + 290.0
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        click = math.sin(p) * _env_ad(t, 0.001, 0.025, 2.6)
        pop = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.0008, 0.018, 3.0) * 0.6
        thock = math.sin(2.0 * math.pi * 240.0 * t) * _env_ad(t, 0.002, dur, 2.4) * 0.45
        out.append(_soft_clip(click * 0.7 + pop + thock, 1.8))
    return out


def _synth_wpn_muyu() -> list[float]:
    dur = 0.24
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        f1 = 640.0 + 35.0 * math.exp(-t * 45.0)
        f2 = 1520.0
        wood = (
            math.sin(2.0 * math.pi * f1 * t) * _env_ad(t, 0.002, dur, 2.6)
            + 0.42 * math.sin(2.0 * math.pi * f2 * t) * _env_ad(t, 0.001, 0.09, 3.2)
            + 0.22 * math.sin(2.0 * math.pi * 320.0 * t) * _env_ad(t, 0.003, 0.14, 2.2)
        )
        out.append(_soft_clip(wood * 0.9, 1.3))
    return out


def _synth_wpn_truck() -> list[float]:
    rng = random.Random(204)
    dur = 0.52
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = _env_ad(t, 0.025, dur, 1.3)
        h1 = math.sin(2.0 * math.pi * 311.0 * t) + 0.45 * math.sin(2.0 * math.pi * 622.0 * t) + 0.2 * math.sin(2.0 * math.pi * 933.0 * t)
        h2 = math.sin(2.0 * math.pi * 392.0 * t) + 0.45 * math.sin(2.0 * math.pi * 784.0 * t) + 0.2 * math.sin(2.0 * math.pi * 1176.0 * t)
        rumble = (math.sin(2.0 * math.pi * 72.0 * t) + 0.35 * rng.uniform(-1.0, 1.0)) * _env_ad(t, 0.01, dur, 1.1) * 0.35
        out.append(_soft_clip((h1 + h2) * 0.32 * env + rumble, 2.0))
    return out


def _synth_wpn_ding() -> list[float]:
    dur = 0.24
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # 清脆聊天软件“叮-咚”双音弹窗提示（E6 1318.5Hz -> B6 1975.5Hz）
        tone1 = (
            math.sin(2.0 * math.pi * 1318.51 * t)
            + 0.35 * math.sin(2.0 * math.pi * 2637.02 * t)
        ) * _env_ad(t, 0.002, 0.13, 2.2) * 0.72
        tone2 = 0.0
        if t >= 0.055:
            lt = t - 0.055
            tone2 = (
                math.sin(2.0 * math.pi * 1975.53 * lt)
                + 0.28 * math.sin(2.0 * math.pi * 3951.07 * lt)
            ) * _env_ad(lt, 0.002, dur - 0.055, 2.1) * 0.78
        out.append(_soft_clip(tone1 + tone2, 1.45))
    return out


def _synth_enemy_kill() -> list[float]:
    rng = random.Random(301)
    dur = 0.14
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 320.0 + 520.0 * math.exp(-t * 26.0)
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        pop = math.sin(p) * _env_ad(t, 0.002, 0.09, 2.0)
        fizz = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.005, dur, 2.5) * 0.32
        out.append(_soft_clip(pop * 0.8 + fizz, 1.5))
    return out


def _synth_player_hurt() -> list[float]:
    rng = random.Random(302)
    dur = 0.22
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 185.0 * math.exp(-t * 11.0) + 48.0
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        sq = 1.0 if math.sin(p) >= 0.0 else -1.0
        body = (0.65 * math.sin(p) + 0.35 * sq) * _env_ad(t, 0.002, dur, 1.7)
        grit = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.001, 0.05, 2.2) * 0.4
        out.append(_soft_clip(body * 0.8 + grit, 2.2))
    return out


def _synth_dash() -> list[float]:
    rng = random.Random(303)
    dur = 0.16
    n = int(SAMPLE_RATE * dur)
    out = []
    lp = 0.0
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        raw = rng.uniform(-1.0, 1.0)
        lp = lp * 0.65 + raw * 0.35
        whoosh = (raw - lp * 0.5) * _env_ad(t, 0.01, dur, 1.8) * 0.6
        f = 580.0 * math.exp(-t * 18.0) + 140.0
        p += 2.0 * math.pi * f / SAMPLE_RATE
        tone = math.sin(p) * _env_ad(t, 0.005, 0.10, 2.2) * 0.45
        out.append(_soft_clip(whoosh + tone, 1.4))
    return out


def _synth_graze() -> list[float]:
    dur = 0.22
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        n1 = math.sin(2.0 * math.pi * 1567.98 * t) * _env_ad(t, 0.002, 0.12, 2.4)
        n2 = math.sin(2.0 * math.pi * 2349.32 * (t - 0.035)) * _env_ad(t - 0.035, 0.002, 0.185, 2.2)
        sparkle = 0.3 * math.sin(2.0 * math.pi * 3135.96 * t) * _env_ad(t, 0.002, 0.15, 2.8)
        out.append(_soft_clip((n1 + n2 * 1.1 + sparkle) * 0.65, 1.3))
    return out


def _synth_xp_pickup() -> list[float]:
    dur = 0.085
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 740.0 + 780.0 * (t / dur)
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        out.append(math.sin(p) * _env_ad(t, 0.003, dur, 1.8) * 0.72)
    return out


def _synth_level_up() -> list[float]:
    notes = [523.25, 659.25, 783.99, 1046.50]
    step = 0.075
    dur = step * len(notes) + 0.28
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    for idx, freq in enumerate(notes):
        start = int(idx * step * SAMPLE_RATE)
        ndur = 0.28 if idx == len(notes) - 1 else 0.14
        nn = int(ndur * SAMPLE_RATE)
        for j in range(nn):
            if start + j >= n:
                break
            t = j / SAMPLE_RATE
            env = _env_ad(t, 0.004, ndur, 1.9)
            sig = (math.sin(2.0 * math.pi * freq * t) + 0.35 * math.sin(2.0 * math.pi * freq * 2.0 * t)) * env * 0.45
            out[start + j] += sig
    return [_soft_clip(x, 1.4) for x in out]


def _synth_weapon_evolve() -> list[float]:
    chord = [440.0, 554.37, 659.25, 880.0, 1108.73, 1318.51]
    dur = 0.72
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = _env_ad(t, 0.02, dur, 1.6)
        s = 0.0
        for idx, f in enumerate(chord):
            delay = idx * 0.035
            if t >= delay:
                lt = t - delay
                s += math.sin(2.0 * math.pi * f * lt) * _env_ad(lt, 0.008, dur - delay, 1.7) * 0.24
        rise = math.sin(2.0 * math.pi * (220.0 + 880.0 * t) * t) * env * 0.22
        out.append(_soft_clip(s + rise, 1.6))
    return out


def _synth_skill_coffee() -> list[float]:
    dur = 0.34
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 300.0 + 1150.0 * ((t / dur) ** 1.4)
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        sig = (math.sin(p) + 0.4 * math.sin(p * 1.5)) * _env_ad(t, 0.01, dur, 1.5)
        out.append(_soft_clip(sig * 0.75, 1.6))
    return out


def _synth_skill_mute() -> list[float]:
    dur = 0.42
    n = int(SAMPLE_RATE * dur)
    out = []
    p = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 240.0 * math.exp(-t * 5.5) + 46.0
        p += 2.0 * math.pi * freq / SAMPLE_RATE
        wobble = 0.5 + 0.5 * math.sin(2.0 * math.pi * 12.0 * t)
        sig = (math.sin(p) + 0.35 * math.sin(p * 3.0) * wobble) * _env_ad(t, 0.015, dur, 1.4)
        out.append(_soft_clip(sig * 0.85, 2.0))
    return out


def _synth_ult_cutin() -> list[float]:
    rng = random.Random(401)
    dur = 0.78
    n = int(SAMPLE_RATE * dur)
    out = []
    p_sub = 0.0
    p_ring = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f_sub = 380.0 * math.exp(-t * 7.5) + 42.0
        p_sub += 2.0 * math.pi * f_sub / SAMPLE_RATE
        sub = math.sin(p_sub) * _env_ad(t, 0.008, 0.55, 1.4)
        f_ring = 2093.0 + 260.0 * math.exp(-t * 10.0)
        p_ring += 2.0 * math.pi * f_ring / SAMPLE_RATE
        ring = (math.sin(p_ring) + 0.45 * math.sin(p_ring * 1.498)) * _env_ad(t, 0.012, dur, 1.9) * 0.48
        whoosh = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.005, 0.22, 1.8) * 0.42
        out.append(_soft_clip(sub * 0.9 + ring + whoosh, 2.2))
    return out


def _synth_ui_click() -> list[float]:
    dur = 0.06
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        sig = (math.sin(2.0 * math.pi * 980.0 * t) + 0.4 * math.sin(2.0 * math.pi * 1960.0 * t)) * _env_ad(t, 0.002, dur, 2.5)
        out.append(sig * 0.65)
    return out


def _synth_skill_taunt_pull() -> list[float]:
    rng = random.Random(501)
    dur = 0.38
    n = int(SAMPLE_RATE * dur)
    out = []
    p_pull = 0.0
    p_sub = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        f_pull = 210.0 + 960.0 * (u ** 1.6)
        p_pull += 2.0 * math.pi * f_pull / SAMPLE_RATE
        raw_n = rng.uniform(-1.0, 1.0)
        lp = lp * 0.78 + raw_n * 0.22
        suction = (raw_n - lp * 0.6) * (0.15 + 0.85 * u) * _env_ad(t, 0.02, dur, 1.3) * 0.48
        whoosh = (math.sin(p_pull) + 0.35 * math.sin(p_pull * 1.5)) * _env_ad(t, 0.015, dur, 1.4) * 0.55
        sub = 0.0
        if t >= 0.16:
            lt = t - 0.16
            f_sub = 190.0 * math.exp(-lt * 16.0) + 46.0
            p_sub += 2.0 * math.pi * f_sub / SAMPLE_RATE
            sub = math.sin(p_sub) * _env_ad(lt, 0.003, dur - 0.16, 1.7) * 0.92
        out.append(_soft_clip(suction + whoosh + sub, 1.9))
    return out


def _synth_skill_love_shield() -> list[float]:
    notes = [523.25, 659.25, 783.99, 987.77, 1174.66]
    dur = 0.44
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    for idx, freq in enumerate(notes):
        start = int(idx * 0.032 * SAMPLE_RATE)
        ndur = dur - idx * 0.032
        nn = int(ndur * SAMPLE_RATE)
        for j in range(nn):
            if start + j >= n:
                break
            t = j / SAMPLE_RATE
            env = _env_ad(t, 0.010, ndur, 1.8)
            sig = (math.sin(2.0 * math.pi * freq * t) + 0.30 * math.sin(2.0 * math.pi * freq * 2.0 * t)) * env * 0.32
            out[start + j] += sig
    for i in range(n):
        t = i / SAMPLE_RATE
        pad = math.sin(2.0 * math.pi * 261.63 * t) * _env_ad(t, 0.04, dur, 1.4) * 0.28
        out[i] = _soft_clip(out[i] + pad, 1.4)
    return out


def _synth_skill_time_stop() -> list[float]:
    rng = random.Random(503)
    dur = 0.68
    n = int(SAMPLE_RATE * dur)
    out = []
    p_drop = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # 金属怀表双清脆滴答声（0.00s 与 0.12s）
        tick = 0.0
        for tc, tf in ((0.0, 2960.0), (0.12, 3520.0)):
            if t >= tc and t < tc + 0.055:
                lt = t - tc
                tick += (
                    math.sin(2.0 * math.pi * tf * lt)
                    + 0.45 * math.sin(2.0 * math.pi * tf * 1.48 * lt)
                ) * _env_ad(lt, 0.001, 0.055, 3.0) * 0.68
        # 低沉时停减速重低音下潜（0.18s -> 0.68s）
        drop = 0.0
        if t >= 0.17:
            lt = t - 0.17
            u = lt / (dur - 0.17)
            f_drop = 310.0 * ((1.0 - 0.86 * u) ** 1.7) + 34.0
            p_drop += 2.0 * math.pi * f_drop / SAMPLE_RATE
            wob = 0.65 + 0.35 * math.sin(2.0 * math.pi * 16.0 * lt * (1.0 - 0.65 * u))
            drop = (math.sin(p_drop) + 0.42 * math.sin(p_drop * 2.0) * wob) * _env_ad(lt, 0.015, dur - 0.17, 1.25) * 0.92
            drop += rng.uniform(-1.0, 1.0) * _env_ad(lt, 0.005, 0.10, 2.2) * 0.18
        out.append(_soft_clip(tick + drop, 2.1))
    return out


def _synth_skill_escape_smoke() -> list[float]:
    rng = random.Random(504)
    dur = 0.36
    n = int(SAMPLE_RATE * dur)
    out = []
    p_pop = 0.0
    p_jet = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f_pop = 240.0 * math.exp(-t * 32.0) + 55.0
        p_pop += 2.0 * math.pi * f_pop / SAMPLE_RATE
        pop = math.sin(p_pop) * _env_ad(t, 0.002, 0.11, 2.0) * 0.85
        raw = rng.uniform(-1.0, 1.0)
        lp = lp * 0.68 + raw * 0.32
        smoke = (raw - lp * 0.4) * _env_ad(t, 0.004, 0.24, 1.7) * 0.62
        f_jet = 320.0 + 1180.0 * ((t / dur) ** 1.5)
        p_jet += 2.0 * math.pi * f_jet / SAMPLE_RATE
        jet = math.sin(p_jet) * _env_ad(t, 0.03, dur, 1.5) * 0.45
        out.append(_soft_clip(pop + smoke + jet, 1.8))
    return out


def _synth_skill_body_split() -> list[float]:
    rng = random.Random(505)
    dur = 0.34
    n = int(SAMPLE_RATE * dur)
    out = []
    p_cut = 0.0
    p_ring = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f_cut = 2850.0 * math.exp(-t * 22.0) + 180.0
        p_cut += 2.0 * math.pi * f_cut / SAMPLE_RATE
        slice_sig = (math.sin(p_cut) + 0.5 * math.sin(p_cut * 1.98)) * _env_ad(t, 0.001, 0.14, 2.2) * 0.78
        f_ring = 1864.0 + 180.0 * math.exp(-t * 14.0)
        p_ring += 2.0 * math.pi * f_ring / SAMPLE_RATE
        ring = (math.sin(p_ring) + 0.4 * math.sin(p_ring * 1.5)) * _env_ad(t, 0.004, dur, 1.9) * 0.52
        raw = rng.uniform(-1.0, 1.0)
        lp = lp * 0.58 + raw * 0.42
        air = (raw - lp) * _env_ad(t, 0.001, 0.085, 2.5) * 0.65
        out.append(_soft_clip(slice_sig + ring + air, 2.1))
    return out


def _synth_skill_frost_domain() -> list[float]:
    rng = random.Random(506)
    chimes = [1567.98, 2093.00, 2637.02, 3135.96, 3520.00]
    dur = 0.48
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    for idx, freq in enumerate(chimes):
        start = int(idx * 0.036 * SAMPLE_RATE)
        ndur = dur - idx * 0.036
        nn = int(ndur * SAMPLE_RATE)
        for j in range(nn):
            if start + j >= n:
                break
            t = j / SAMPLE_RATE
            env = _env_ad(t, 0.002, ndur, 2.4)
            crystal = (math.sin(2.0 * math.pi * freq * t) + 0.35 * math.sin(2.0 * math.pi * freq * 2.756 * t)) * env * 0.28
            out[start + j] += crystal
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        raw = rng.uniform(-1.0, 1.0)
        lp = lp * 0.84 + raw * 0.16
        wind = (raw - lp * 0.7) * _env_ad(t, 0.035, dur, 1.4) * 0.34
        out[i] = _soft_clip(out[i] + wind, 1.5)
    return out


def _synth_skill_daipai_stomp() -> list[float]:
    rng = random.Random(507)
    dur = 0.46
    n = int(SAMPLE_RATE * dur)
    out = []
    p_whistle = 0.0
    p_slam = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # 0.00s -> 0.13s 高空急坠呼啸
        whistle = 0.0
        if t < 0.14:
            u = t / 0.14
            fw = 1320.0 * math.exp(-u * 2.2) + 220.0
            p_whistle += 2.0 * math.pi * fw / SAMPLE_RATE
            whistle = math.sin(p_whistle) * _env_ad(t, 0.005, 0.14, 1.3) * 0.45
        # 0.11s -> 0.46s 巨脚砸地震地重低音 + 碎石冲击
        slam = 0.0
        if t >= 0.11:
            lt = t - 0.11
            fs = 240.0 * math.exp(-lt * 16.0) + 38.0
            p_slam += 2.0 * math.pi * fs / SAMPLE_RATE
            body = (math.sin(p_slam) + 0.40 * math.sin(p_slam * 2.0)) * _env_ad(lt, 0.002, dur - 0.11, 1.45) * 1.05
            debris = rng.uniform(-1.0, 1.0) * _env_ad(lt, 0.001, 0.13, 2.2) * 0.65
            slam = body + debris
        out.append(_soft_clip(whistle + slam, 2.3))
    return out


def _synth_skill_stamp_erase() -> list[float]:
    rng = random.Random(508)
    dur = 0.34
    n = int(SAMPLE_RATE * dur)
    out = []
    p_thud = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # 厚重公章盖印低频落印（0.00s -> 0.14s）
        f_thud = 175.0 * math.exp(-t * 28.0) + 52.0
        p_thud += 2.0 * math.pi * f_thud / SAMPLE_RATE
        thud = math.sin(p_thud) * _env_ad(t, 0.001, 0.14, 2.1) * 0.92
        snap = rng.uniform(-1.0, 1.0) * _env_ad(t, 0.0008, 0.028, 3.0) * 0.58
        # 档案注销双音电子确认滴声（0.07s 与 0.16s）
        beep = 0.0
        if t >= 0.07 and t < 0.16:
            lt = t - 0.07
            beep += math.sin(2.0 * math.pi * 1318.5 * lt) * _env_ad(lt, 0.002, 0.09, 2.0) * 0.46
        if t >= 0.15:
            lt = t - 0.15
            beep += (math.sin(2.0 * math.pi * 1760.0 * lt) + 0.3 * math.sin(2.0 * math.pi * 880.0 * lt)) * _env_ad(lt, 0.002, dur - 0.15, 2.0) * 0.50
        out.append(_soft_clip(thud + snap + beep, 1.9))
    return out


def _synth_bgm_boss_battle_loop() -> list[float]:
    bpm = 150.0
    beat_sec = 60.0 / bpm
    step_sec = beat_sec / 4.0
    total_steps = 128
    dur = total_steps * step_sec
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    rng = random.Random(9102)

    # 高燃 D 小调 Boss 压迫进行：Dm -> Bb -> C -> A7 -> Dm -> Gm -> Bb -> A7
    bass_roots = [73.42, 73.42, 58.27, 65.41, 73.42, 98.00, 58.27, 110.00]
    lead_ratios = [1.0, 1.0, 1.1892, 1.3348, 1.4983, 1.3348, 1.1892, 1.5874, 2.0, 1.4983, 1.3348, 1.1892, 1.4983, 1.1892, 1.0, 0.8909]

    for step in range(total_steps):
        bar = step // 16
        step_in_bar = step % 16
        root = bass_roots[bar]
        t0 = int(step * step_sec * SAMPLE_RATE)
        step_n = int(step_sec * SAMPLE_RATE)

        # 双踩底鼓 + 反拍鼓点，紧迫感拉满
        if step_in_bar in (0, 4, 8, 10, 12, 14):
            kn = min(int(0.12 * SAMPLE_RATE), n - t0)
            kp = 0.0
            gain = 0.44 if step_in_bar % 4 == 0 else 0.28
            for j in range(kn):
                lt = j / SAMPLE_RATE
                kf = 165.0 * math.exp(-lt * 32.0) + 44.0
                kp += 2.0 * math.pi * kf / SAMPLE_RATE
                out[t0 + j] += math.sin(kp) * _env_ad(lt, 0.0015, 0.12, 2.1) * gain

        if step_in_bar in (4, 12):
            sn = min(int(0.11 * SAMPLE_RATE), n - t0)
            for j in range(sn):
                lt = j / SAMPLE_RATE
                out[t0 + j] += (rng.uniform(-1.0, 1.0) * 0.62 + math.sin(2.0 * math.pi * 235.0 * lt) * 0.38) * _env_ad(lt, 0.001, 0.11, 2.5) * 0.26

        if step_in_bar % 2 == 1:
            hn = min(int(0.035 * SAMPLE_RATE), n - t0)
            for j in range(hn):
                lt = j / SAMPLE_RATE
                out[t0 + j] += rng.uniform(-1.0, 1.0) * _env_ad(lt, 0.0008, 0.035, 3.2) * 0.085

        # 急促 16 分音符强锯齿低音脉冲
        bn = min(step_n, n - t0)
        bf = root * (2.0 if step_in_bar % 2 == 1 else 1.0)
        for j in range(bn):
            lt = j / SAMPLE_RATE
            env = _env_ad(lt, 0.002, step_sec * 0.90, 1.4)
            saw = 2.0 * ((lt * bf) % 1.0) - 1.0
            out[t0 + j] += (0.55 * math.sin(2.0 * math.pi * bf * lt) + 0.45 * saw) * env * 0.24

        # 紧张主旋律合成音
        if step_in_bar in (0, 2, 3, 6, 8, 10, 12, 14, 15):
            lf = root * 4.0 * lead_ratios[step_in_bar]
            ln = min(int(step_sec * 1.45 * SAMPLE_RATE), n - t0)
            for j in range(ln):
                lt = j / SAMPLE_RATE
                env = _env_ad(lt, 0.004, step_sec * 1.45, 1.6)
                sq = 1.0 if math.sin(2.0 * math.pi * lf * lt) >= 0.0 else -1.0
                saw_l = 2.0 * ((lt * lf * 1.003) % 1.0) - 1.0
                out[t0 + j] += (0.55 * sq + 0.45 * saw_l) * env * 0.14

    return [_soft_clip(x, 1.65) * 0.82 for x in out]


def _synth_bgm_stage3_rainforest_loop() -> list[float]:
    bpm = 122.0
    beat_sec = 60.0 / bpm
    step_sec = beat_sec / 4.0
    total_steps = 128
    dur = total_steps * step_sec
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    rng = random.Random(9303)

    # 欢快热带五声大调律动（G 大调五声：G A B D E）
    marimba_scale = [392.00, 440.00, 493.88, 587.33, 659.25, 783.99, 880.00]
    bass_roots = [98.00, 98.00, 130.81, 130.81, 146.83, 146.83, 130.81, 110.00]
    melody_pattern = [0, -1, 2, 3, 4, -1, 3, 2, 5, -1, 4, 3, 2, 3, 4, -1]
    conga_steps = {0: 190.0, 3: 245.0, 6: 210.0, 8: 185.0, 11: 260.0, 14: 225.0}

    for step in range(total_steps):
        bar = step // 16
        step_in_bar = step % 16
        root = bass_roots[bar]
        t0 = int(step * step_sec * SAMPLE_RATE)
        step_n = int(step_sec * SAMPLE_RATE)

        # 部落康加/邦戈打击乐
        if step_in_bar in conga_steps:
            cf0 = conga_steps[step_in_bar]
            cn = min(int(0.14 * SAMPLE_RATE), n - t0)
            cp = 0.0
            for j in range(cn):
                lt = j / SAMPLE_RATE
                cf = cf0 + 65.0 * math.exp(-lt * 32.0)
                cp += 2.0 * math.pi * cf / SAMPLE_RATE
                out[t0 + j] += math.sin(cp) * _env_ad(lt, 0.002, 0.14, 2.2) * 0.30

        # 热带沙锤轻快切分
        if step_in_bar % 2 == 0 or step_in_bar in (3, 7, 11, 15):
            shn = min(int(0.042 * SAMPLE_RATE), n - t0)
            gain = 0.075 if step_in_bar % 4 == 0 else 0.05
            for j in range(shn):
                lt = j / SAMPLE_RATE
                out[t0 + j] += rng.uniform(-1.0, 1.0) * _env_ad(lt, 0.003, 0.042, 2.4) * gain

        # 柔和热带弹跳贝斯
        if step_in_bar in (0, 3, 6, 8, 10, 14):
            bn = min(int(step_sec * 1.8 * SAMPLE_RATE), n - t0)
            bf = root * (1.5 if step_in_bar in (6, 14) else 1.0)
            for j in range(bn):
                lt = j / SAMPLE_RATE
                env = _env_ad(lt, 0.006, step_sec * 1.8, 1.8)
                out[t0 + j] += (math.sin(2.0 * math.pi * bf * lt) + 0.25 * math.sin(2.0 * math.pi * bf * 2.0 * lt)) * env * 0.25

        # 马林巴木琴主旋律（木质基频 + 快速衰减第 4 泛音）
        note_idx = melody_pattern[step_in_bar]
        if note_idx >= 0:
            shift = 1 if (bar % 2 == 1 and step_in_bar >= 8) else 0
            mf = marimba_scale[min(note_idx + shift, len(marimba_scale) - 1)]
            mn = min(int(0.24 * SAMPLE_RATE), n - t0)
            for j in range(mn):
                lt = j / SAMPLE_RATE
                wood = (
                    math.sin(2.0 * math.pi * mf * lt) * _env_ad(lt, 0.002, 0.24, 2.6)
                    + 0.28 * math.sin(2.0 * math.pi * mf * 4.0 * lt) * _env_ad(lt, 0.001, 0.065, 3.2)
                )
                out[t0 + j] += wood * 0.26

        # 轻快合成器热带暖垫（每小节第一拍）
        if step_in_bar == 0:
            pn = min(int(step_sec * 16.0 * SAMPLE_RATE), n - t0)
            for j in range(pn):
                lt = j / SAMPLE_RATE
                env = _env_ad(lt, 0.14, step_sec * 16.0, 1.2)
                chord = (
                    math.sin(2.0 * math.pi * root * 2.0 * lt)
                    + 0.7 * math.sin(2.0 * math.pi * root * 2.5 * lt)
                    + 0.6 * math.sin(2.0 * math.pi * root * 3.0 * lt)
                )
                out[t0 + j] += chord * env * 0.075

    return [_soft_clip(x, 1.35) * 0.82 for x in out]


def _synth_bgm_stage3_new_year_loop() -> list[float]:
    bpm = 136.0
    beat_sec = 60.0 / bpm
    step_sec = beat_sec / 4.0
    total_steps = 128
    dur = total_steps * step_sec
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    rng = random.Random(202601)

    # 赛博国潮新春 C 大调五声音阶（C D E G A C' D' E'）
    guzheng_scale = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 1174.66, 1318.51]
    bass_roots = [130.81, 130.81, 98.00, 98.00, 110.00, 110.00, 98.00, 130.81]
    melody_a = [0, 2, 3, 4, 5, -1, 4, 3, 2, 3, 4, 2, 0, -1, 2, 3]
    melody_b = [5, 4, 5, 7, 5, -1, 4, 3, 4, 5, 3, 2, 3, 2, 0, -1]

    for step in range(total_steps):
        bar = step // 16
        step_in_bar = step % 16
        root = bass_roots[bar]
        t0 = int(step * step_sec * SAMPLE_RATE)
        step_n = int(step_sec * SAMPLE_RATE)

        # 堂鼓重拍底鼓（强拍饱满弹性）
        if step_in_bar in (0, 4, 8, 12, 14):
            kn = min(int(0.15 * SAMPLE_RATE), n - t0)
            kp = 0.0
            gain = 0.44 if step_in_bar in (0, 8) else 0.30
            for j in range(kn):
                lt = j / SAMPLE_RATE
                kf = 155.0 * math.exp(-lt * 24.0) + 52.0
                kp += 2.0 * math.pi * kf / SAMPLE_RATE
                out[t0 + j] += math.sin(kp) * _env_ad(lt, 0.002, 0.15, 1.9) * gain

        # 鞭炮脆响军鼓与小镲切分
        if step_in_bar in (4, 12):
            sn = min(int(0.095 * SAMPLE_RATE), n - t0)
            for j in range(sn):
                lt = j / SAMPLE_RATE
                snap = rng.uniform(-1.0, 1.0) * 0.72 + math.sin(2.0 * math.pi * 310.0 * lt) * 0.28
                out[t0 + j] += snap * _env_ad(lt, 0.0008, 0.095, 2.8) * 0.25
        elif step_in_bar % 2 == 1:
            hn = min(int(0.032 * SAMPLE_RATE), n - t0)
            for j in range(hn):
                lt = j / SAMPLE_RATE
                out[t0 + j] += rng.uniform(-1.0, 1.0) * _env_ad(lt, 0.0006, 0.032, 3.4) * 0.075

        # 赛博电子脉冲贝斯
        bn = min(step_n, n - t0)
        bf = root * (2.0 if step_in_bar % 4 == 2 else 1.0)
        for j in range(bn):
            lt = j / SAMPLE_RATE
            env = _env_ad(lt, 0.003, step_sec * 0.90, 1.5)
            saw = 2.0 * ((lt * bf) % 1.0) - 1.0
            out[t0 + j] += (0.62 * math.sin(2.0 * math.pi * bf * lt) + 0.38 * saw) * env * 0.21

        # 拨弦电子古筝 / 琵琶五声主旋律
        pattern = melody_a if (bar % 2 == 0) else melody_b
        note_idx = pattern[step_in_bar]
        if note_idx >= 0:
            gf = guzheng_scale[note_idx]
            gn = min(int(0.28 * SAMPLE_RATE), n - t0)
            for j in range(gn):
                lt = j / SAMPLE_RATE
                pluck = (
                    math.sin(2.0 * math.pi * gf * lt) * _env_ad(lt, 0.0015, 0.28, 2.3)
                    + 0.42 * math.sin(2.0 * math.pi * gf * 2.0 * lt) * _env_ad(lt, 0.001, 0.14, 2.8)
                    + 0.20 * math.sin(2.0 * math.pi * gf * 3.0 * lt) * _env_ad(lt, 0.001, 0.075, 3.2)
                )
                out[t0 + j] += pluck * 0.24

        # 每 2 小节开头的喜庆铜锣泛音点缀
        if step_in_bar == 0 and bar % 2 == 0:
            gn2 = min(int(0.55 * SAMPLE_RATE), n - t0)
            for j in range(gn2):
                lt = j / SAMPLE_RATE
                gong = (
                    math.sin(2.0 * math.pi * 261.63 * lt)
                    + 0.5 * math.sin(2.0 * math.pi * 392.00 * lt)
                    + 0.35 * math.sin(2.0 * math.pi * 622.25 * lt)
                ) * _env_ad(lt, 0.006, 0.55, 2.0)
                out[t0 + j] += gong * 0.11

    return [_soft_clip(x, 1.45) * 0.84 for x in out]


def _synth_bgm_battle_loop() -> list[float]:
    bpm = 144.0
    beat_sec = 60.0 / bpm
    step_sec = beat_sec / 4.0
    total_steps = 128
    dur = total_steps * step_sec
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    rng = random.Random(9001)

    bass_roots = [110.0, 110.0, 87.31, 87.31, 130.81, 130.81, 98.00, 98.00]
    arp_offsets = [1.0, 1.1892, 1.4983, 2.0, 1.4983, 1.1892, 2.0, 2.3784]

    for step in range(total_steps):
        bar = step // 16
        step_in_bar = step % 16
        root = bass_roots[bar]
        t0 = int(step * step_sec * SAMPLE_RATE)
        step_n = int(step_sec * SAMPLE_RATE)

        if step_in_bar % 4 == 0:
            kn = min(int(0.14 * SAMPLE_RATE), n - t0)
            kp = 0.0
            for j in range(kn):
                lt = j / SAMPLE_RATE
                kf = 145.0 * math.exp(-lt * 28.0) + 46.0
                kp += 2.0 * math.pi * kf / SAMPLE_RATE
                out[t0 + j] += math.sin(kp) * _env_ad(lt, 0.002, 0.14, 2.0) * 0.42

        if step_in_bar in (4, 12):
            sn = min(int(0.11 * SAMPLE_RATE), n - t0)
            for j in range(sn):
                lt = j / SAMPLE_RATE
                out[t0 + j] += (rng.uniform(-1.0, 1.0) * 0.55 + math.sin(2.0 * math.pi * 210.0 * lt) * 0.45) * _env_ad(lt, 0.001, 0.11, 2.6) * 0.24

        bn = min(step_n, n - t0)
        bf = root * (2.0 if step_in_bar % 2 == 1 else 1.0)
        for j in range(bn):
            lt = j / SAMPLE_RATE
            env = _env_ad(lt, 0.003, step_sec * 0.92, 1.5)
            saw = 2.0 * ((lt * bf) % 1.0) - 1.0
            out[t0 + j] += (0.65 * math.sin(2.0 * math.pi * bf * lt) + 0.35 * saw) * env * 0.22

        af = root * 4.0 * arp_offsets[step_in_bar % len(arp_offsets)]
        an = min(step_n, n - t0)
        for j in range(an):
            lt = j / SAMPLE_RATE
            env = _env_ad(lt, 0.003, step_sec * 0.85, 1.8)
            sq = 1.0 if math.sin(2.0 * math.pi * af * lt) >= 0.0 else -1.0
            out[t0 + j] += sq * env * 0.11

    return [_soft_clip(x, 1.5) * 0.82 for x in out]


def generate_all(project_root: str = ".") -> list[str]:
    sfx_dir = os.path.join(project_root, "assets", "audio", "sfx")
    bgm_dir = os.path.join(project_root, "assets", "audio", "bgm")

    sfx_map = {
        "sfx_hit_normal.wav": _synth_hit_normal,
        "sfx_hit_crit.wav": _synth_hit_crit,
        "sfx_hit_super_crit.wav": _synth_hit_super_crit,
        "sfx_wpn_katana.wav": _synth_wpn_katana,
        "sfx_wpn_sword_wave.wav": _synth_wpn_sword_wave,
        "sfx_wpn_keycap.wav": _synth_wpn_keycap,
        "sfx_wpn_muyu.wav": _synth_wpn_muyu,
        "sfx_wpn_truck.wav": _synth_wpn_truck,
        "sfx_wpn_ding.wav": _synth_wpn_ding,
        "sfx_enemy_kill.wav": _synth_enemy_kill,
        "sfx_player_hurt.wav": _synth_player_hurt,
        "sfx_dash.wav": _synth_dash,
        "sfx_graze.wav": _synth_graze,
        "sfx_xp_pickup.wav": _synth_xp_pickup,
        "sfx_level_up.wav": _synth_level_up,
        "sfx_weapon_evolve.wav": _synth_weapon_evolve,
        "sfx_skill_coffee.wav": _synth_skill_coffee,
        "sfx_skill_mute.wav": _synth_skill_mute,
        "sfx_skill_taunt_pull.wav": _synth_skill_taunt_pull,
        "sfx_skill_love_shield.wav": _synth_skill_love_shield,
        "sfx_skill_time_stop.wav": _synth_skill_time_stop,
        "sfx_skill_escape_smoke.wav": _synth_skill_escape_smoke,
        "sfx_skill_body_split.wav": _synth_skill_body_split,
        "sfx_skill_frost_domain.wav": _synth_skill_frost_domain,
        "sfx_skill_daipai_stomp.wav": _synth_skill_daipai_stomp,
        "sfx_skill_stamp_erase.wav": _synth_skill_stamp_erase,
        "sfx_ult_cutin.wav": _synth_ult_cutin,
        "sfx_ui_click.wav": _synth_ui_click,
    }

    written: list[str] = []
    for filename, fn in sfx_map.items():
        path = os.path.join(sfx_dir, filename)
        _write_wav(path, fn())
        written.append(path)

    bgm_map = {
        "bgm_battle_synth.wav": _synth_bgm_battle_loop,
        "bgm_boss_battle.wav": _synth_bgm_boss_battle_loop,
        "bgm_stage3_rainforest.wav": _synth_bgm_stage3_rainforest_loop,
        "bgm_stage3_new_year.wav": _synth_bgm_stage3_new_year_loop,
    }
    for filename, fn in bgm_map.items():
        bgm_path = os.path.join(bgm_dir, filename)
        _write_wav(bgm_path, fn())
        written.append(bgm_path)
    return written


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if not os.path.exists(os.path.join(root, "project.godot")):
        root = os.getcwd()
    files = generate_all(root)
    print(f"Generated {len(files)} audio files under {os.path.join(root, 'assets', 'audio')}")
