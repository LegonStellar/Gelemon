"""Generates Gelemon's sound effects and music as 16-bit mono WAV files (pure Python, no
dependencies). Everything is synthesised from scratch (sfxr style), so the files are ours and
released as CC0. Run: python tools/make_audio.py   Output: assets/third_party/generated/"""
import math, os, random, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "third_party", "generated")


def write(name, samples, peak=0.8):
    m = max(1e-9, max(abs(s) for s in samples))
    data = b"".join(struct.pack("<h", int(max(-1, min(1, s / m * peak)) * 32767)) for s in samples)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(data)


def wave_fn(kind, ph):
    p = ph % 1.0
    if kind == "sine": return math.sin(2 * math.pi * p)
    if kind == "square": return 1.0 if p < 0.5 else -1.0
    if kind == "tri": return 4 * abs(p - 0.5) - 1
    return 0.0


def tone(dur, f0, f1=None, kind="sine", attack=0.005, decay=None, vol=1.0):
    f1 = f0 if f1 is None else f1
    n = int(dur * RATE); out = []; ph = 0.0
    for i in range(n):
        t = i / n
        ph += (f0 + (f1 - f0) * t) / RATE
        env = min(1.0, i / max(1, attack * RATE)) * (1 - t) ** (decay if decay else 1.5)
        out.append(wave_fn(kind, ph) * env * vol)
    return out


def noise(dur, vol=1.0, lp=0.3):
    rnd = random.Random(7); n = int(dur * RATE); y = 0.0; out = []
    for i in range(n):
        y += (rnd.uniform(-1, 1) - y) * lp
        out.append(y * (1 - i / n) ** 2 * vol)
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    return [sum(p[i] for p in parts if i < len(p)) for i in range(n)]


def seq(notes, kind="tri", step=0.08, decay=1.5):
    out = []
    for i, f in enumerate(notes):
        t = tone(step * 1.6, f, kind=kind, decay=decay)
        out += [0.0] * (int(i * step * RATE) + len(t) - len(out)) if False else []
        start = int(i * step * RATE)
        out += [0.0] * max(0, start + len(t) - len(out))
        for j, s in enumerate(t): out[start + j] += s
    return out


def music():
    # 8 bars of 4 beats at 90 bpm (about 21 s), calm pentatonic, seamless loop.
    beat = 60 / 90; bars = 8; total = int(bars * 4 * beat * RATE)
    buf = [0.0] * total
    def add(start, samples, vol):
        s0 = int(start * RATE)
        for j, s in enumerate(samples):
            buf[(s0 + j) % total] += s * vol
    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    chords = [(48, 55, 64), (45, 52, 60), (41, 48, 57), (43, 50, 59)] * 2   # C Am F G
    penta = [60, 62, 64, 67, 69, 72, 74, 76]
    rnd = random.Random(11)
    for b in range(bars):
        root, fifth, third = chords[b]
        for k in (root, fifth, third):   # soft pad, one chord per bar
            add(b * 4 * beat, tone(4 * beat, hz(k), kind="sine", attack=0.4, decay=0.4), 0.22)
        for q in range(4):               # bass on each beat
            add((b * 4 + q) * beat, tone(beat * 0.9, hz(root - 12), kind="tri", decay=1.2), 0.3)
        idx = rnd.randrange(len(penta))
        for e in range(8):               # gentle plucked melody on eighths, some rests
            if rnd.random() < 0.35: continue
            idx = max(0, min(len(penta) - 1, idx + rnd.choice([-2, -1, 0, 1, 2])))
            add((b * 8 + e) * beat / 2, tone(beat * 0.8, hz(penta[idx]), kind="tri", decay=2.5), 0.28)
    return buf


def main():
    os.makedirs(OUT, exist_ok=True)
    write("enemy_defeated.wav", mix(tone(0.14, 520, 180, "square", decay=2, vol=0.5), noise(0.08, 0.4)))
    write("material_collected.wav", mix(tone(0.07, 880, 880, "sine"), seq([880, 1320], "sine", 0.05)))
    write("creature_unlocked.wav", seq([523, 659, 784, 1047], "tri", 0.1, 1.0))
    write("creature_rainbow.wav", seq([523, 659, 784, 1047, 1319, 1568, 2093], "sine", 0.07, 1.0))
    write("creature_leveled.wav", seq([440, 554, 659], "square", 0.07, 2.0), 0.5)
    write("skill_bought.wav", seq([392, 523, 784], "tri", 0.06, 1.5))
    write("team_changed.wav", tone(0.08, 600, 400, "tri", decay=2))
    write("area_unlocked.wav", seq([392, 494, 587, 784, 988], "tri", 0.09, 1.0))
    write("game_completed.wav", seq([523, 659, 784, 1047, 784, 1047, 1319, 1568], "tri", 0.13, 0.8))
    write("hit.wav", mix(tone(0.05, 300, 150, "square", decay=2, vol=0.3), noise(0.04, 0.5)), 0.5)
    write("music_loop.wav", music(), 0.6)


main()
