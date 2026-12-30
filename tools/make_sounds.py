"""Makes all sounds and the music of the game: python3 tools/make_sounds.py [name ...]

Everything is computed here, so nobody else has rights to it. Needs numpy and ffmpeg.
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "game/audio"
random = np.random.default_rng(7)


# ------------------------------------------------------------------ building blocks


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return random.standard_normal(int(seconds * RATE))


def band(signal, low, high):
    """Only the frequencies between `low` and `high`, with soft edges."""
    spectrum = np.fft.rfft(signal)
    f = np.fft.rfftfreq(len(signal), 1 / RATE)
    gain = 1 / (1 + (f / high) ** 6)
    if low > 0:
        gain *= 1 - 1 / (1 + (f / low) ** 6)
    return np.fft.irfft(spectrum * gain, len(signal))


def decay(seconds, half_life, attack=0.002):
    t = time(seconds)
    return np.minimum(t / attack, 1) * 0.5 ** (t / half_life)


def sweep(seconds, start, end, speed=8.0):
    """A sine that glides from one frequency to another."""
    t = time(seconds)
    f = end + (start - end) * np.exp(-t * speed)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def ring(seconds, modes):
    """Struck metal: (frequency, loudness, half-life) of every way it vibrates."""
    t = time(seconds)
    parts = [a * np.sin(2 * np.pi * f * t + i) * 0.5 ** (t / h) for i, (f, a, h) in enumerate(modes)]
    return sum(parts) * np.minimum(t / 0.001, 1)


def bell(seconds, f, life=1.0):
    ratios = [(0.5, 0.5, 1.6), (1, 1, 1), (1.19, 0.7, 0.8), (1.5, 0.45, 0.7), (2, 0.6, 0.6),
              (2.74, 0.3, 0.35), (3.76, 0.2, 0.22), (5.4, 0.12, 0.12)]
    return ring(seconds, [(f * r, a, h * life) for r, a, h in ratios])


def drive(signal, amount):
    return np.tanh(signal * amount) / np.tanh(amount)


def room(signal, seconds, mix, dark=3500):
    """Reverb: an echo made of fading noise."""
    tail = band(noise(seconds) * 0.5 ** (time(seconds) / (seconds * 0.18)), 80, dark)
    tail /= np.sqrt(np.sum(tail**2))
    n = len(signal) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(signal, n) * np.fft.rfft(tail, n), n)
    dry = np.concatenate([signal, np.zeros(len(tail))])
    return dry * (1 - mix) + wet * mix


def mix(*parts):
    """Parts are signals, or (signal, start in seconds, loudness)."""
    parts = [part if isinstance(part, tuple) else (part, 0, 1) for part in parts]
    length = max(int(start * RATE) + len(signal) for signal, start, _ in parts)
    out = np.zeros(length)
    for signal, start, loudness in parts:
        at = int(start * RATE)
        out[at : at + len(signal)] += signal * loudness
    return out


# ------------------------------------------------------------------------- weapons


def gun():
    return mix(band(noise(0.14), 900, 6500) * decay(0.14, 0.012), (sweep(0.12, 420, 120, 40) * decay(0.12, 0.018), 0, 0.8))


def cannon():
    body = sweep(0.5, 190, 48, 18) * decay(0.5, 0.07)
    crack = band(noise(0.5), 200, 3200) * decay(0.5, 0.03)
    return room(drive(mix(body, (crack, 0, 0.5)), 2.2), 0.7, 0.16)


def rocket():
    t = time(0.7)
    hiss = band(noise(0.7), 500, 5200) * np.minimum(t / 0.03, 1) * 0.5 ** (t / 0.13)
    return mix((hiss, 0, 0.5), (sweep(0.25, 260, 90, 14) * decay(0.25, 0.05), 0, 0.7))


def mortar():
    pipe = ring(0.7, [(92, 1, 0.09), (141, 0.5, 0.06), (233, 0.25, 0.04)])
    return room(drive(mix(pipe, (band(noise(0.7), 60, 700) * decay(0.7, 0.06), 0, 0.5)), 1.8), 0.9, 0.2)


def hammer_shot():
    """The commander's attack: a forge hammer and a cannon at once."""
    metal = ring(0.5, [(311, 0.7, 0.05), (523, 0.6, 0.07), (841, 0.4, 0.05), (1397, 0.25, 0.03)])
    boom = drive(sweep(0.5, 230, 52, 16) * decay(0.5, 0.09), 2.5)
    return room(mix(boom, (metal, 0, 0.4), (band(noise(0.2), 400, 4500) * decay(0.2, 0.02), 0, 0.4)), 0.6, 0.15)


def judgement():
    """The shot of a bastion: a furnace door bursts open, with a bell inside."""
    boom = drive(sweep(1.4, 150, 30, 9) * decay(1.4, 0.2), 3)
    strike = ring(1.6, [(87, 1, 0.3), (131, 0.6, 0.22), (207, 0.45, 0.15), (349, 0.3, 0.1), (587, 0.18, 0.05)])
    roar = band(noise(1.2), 90, 1500) * decay(1.2, 0.14, 0.02)
    return room(drive(mix(boom, (strike, 0, 0.7), (roar, 0.01, 1.1)), 1.7), 1.6, 0.26, 2200)


def hunted():
    """A bastion has seen you: iron grinds, and something breathes in."""
    t = time(1.1)
    rise = np.minimum(t / 0.7, 1) ** 2 * np.clip((1.1 - t) / 0.3, 0, 1)
    growl = drive(np.sin(2 * np.pi * (58 * t + 14 * t * t)) + 0.7 * np.sin(2 * np.pi * (61.5 * t + 15 * t * t)), 3)
    grind = band(noise(1.1), 700, 2600) * (0.5 + 0.5 * np.sin(2 * np.pi * 31 * t))
    knell = bell(1.8, 155, 0.5)
    return room(mix((growl * rise, 0, 0.6), (grind * rise, 0, 0.35), (knell, 0, 0.8)), 1.6, 0.3, 2600)


def explosion(size):
    seconds = 0.9 + size * 0.9
    rumble = band(noise(seconds), 25, 900 - 500 * size) * decay(seconds, 0.12 + 0.16 * size)
    boom = sweep(seconds, 130 - 50 * size, 34, 9) * decay(seconds, 0.12 + 0.12 * size)
    debris = band(noise(seconds), 1200, 5000) * decay(seconds, 0.07) * (random.random(int(seconds * RATE)) > 0.6)
    return room(drive(mix((rumble, 0, 2.2), boom, (debris, 0.02, 0.16)), 1.9), 1.0 + size, 0.22, 1800)


def crash():
    """A machine falls apart."""
    parts = [(band(noise(0.5), 100, 1500) * decay(0.5, 0.05), 0, 0.9)]
    for i in range(6):
        f = random.uniform(240, 1500)
        plate = ring(0.4, [(f, 1, 0.035), (f * 1.47, 0.6, 0.03), (f * 2.13, 0.4, 0.02)])
        parts.append((plate, 0.02 + i * random.uniform(0.02, 0.06), random.uniform(0.12, 0.3)))
    return room(mix(*parts), 0.6, 0.18)


# ----------------------------------------------------------------------- abilities


def slag():
    t = time(0.9)
    whoosh = band(noise(0.9), 150, 1500) * np.sin(np.pi * np.minimum(t / 0.6, 1)) ** 2
    return room(mix((whoosh, 0, 1.4), (drive(sweep(0.6, 210, 55, 7) * decay(0.6, 0.16), 2), 0, 0.8)), 0.7, 0.2)


def stoke():
    t = time(1.4)
    breath = band(noise(1.4), 90, 900) * np.sin(np.pi * np.minimum(t / 1.1, 1))
    return room(mix((breath, 0, 1.3), (bell(1.4, 220, 0.35), 0.05, 0.35), (bell(1.4, 330, 0.3), 0.12, 0.2)), 1.2, 0.3)


def dash():
    steam = band(noise(0.8), 700, 6000) * decay(0.8, 0.12, 0.02)
    return room(mix((steam, 0, 0.55), (drive(sweep(0.4, 95, 210, 9) * decay(0.4, 0.1), 2), 0, 0.7)), 0.5, 0.15)


def eruption():
    t = time(2.6)
    roar = band(noise(2.6), 30, 420) * np.minimum(t / 0.05, 1) * 0.5 ** (t / 0.55)
    fire = band(noise(2.6), 400, 3000) * 0.5 ** (t / 0.4) * (0.6 + 0.4 * band(noise(2.6), 3, 14) * 3)
    return room(drive(mix((roar, 0, 3), (sweep(2.6, 95, 27, 3) * decay(2.6, 0.5), 0, 1.2), (fire, 0, 0.35)), 2), 2.2, 0.25, 1500)


def meltdown():
    t = time(1.8)
    rise = drive(np.sin(2 * np.pi * np.cumsum(70 + 160 * (t / 1.8) ** 2) / RATE), 3) * np.minimum(t / 1.3, 1) ** 2
    return room(mix((rise, 0, 0.5), (band(noise(1.8), 300, 2600) * (t / 1.8) ** 2, 0, 0.4), (explosion(0.4), 1.5, 0.9)), 1.2, 0.25)


def reclaim():
    f = 1180
    return room(mix((ring(0.25, [(f, 1, 0.03), (f * 1.51, 0.6, 0.025), (f * 2.4, 0.4, 0.015)]), 0, 0.6), (ring(0.2, [(f * 1.33, 1, 0.025), (f * 2.02, 0.5, 0.02)]), 0.06, 0.4)), 0.4, 0.2)


# ----------------------------------------------------------------------- interface


def hover():
    return ring(0.09, [(1450, 1, 0.008), (2310, 0.4, 0.006)])


def click():
    return mix(ring(0.16, [(620, 1, 0.016), (987, 0.6, 0.014), (1760, 0.35, 0.01)]), (band(noise(0.05), 1200, 6000) * decay(0.05, 0.006), 0, 0.4))


def order():
    return ring(0.12, [(392, 1, 0.02), (588, 0.5, 0.016)])


def deny():
    return drive(mix((sweep(0.1, 150, 130) * decay(0.1, 0.05), 0, 1), (sweep(0.16, 120, 104) * decay(0.16, 0.06), 0.11, 1)), 2)


def ready():
    return room(mix((bell(0.7, 660, 0.16), 0, 0.7), (bell(0.7, 990, 0.14), 0.09, 0.5)), 0.6, 0.22)


def place():
    return room(mix(drive(sweep(0.35, 160, 60, 20) * decay(0.35, 0.06), 2), (ring(0.4, [(410, 1, 0.05), (677, 0.6, 0.04), (1093, 0.3, 0.03)]), 0.05, 0.45)), 0.6, 0.2)


# ------------------------------------------------------------------- announcements


def horn():
    """War horn: the next wave sets out."""
    t = time(2.4)
    f = 73.4 * (1 + 0.012 * np.minimum(t / 0.3, 1))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    tone = sum(np.sin(phase * k + k) / k**0.9 for k in range(1, 14))
    tone = band(tone, 50, 900) * np.minimum(t / 0.25, 1) * np.minimum((2.4 - t) / 0.7, 1)
    return room(tone, 2.4, 0.35, 1600)


def toll():
    """A low bell: something was lost."""
    return room(mix((bell(4.5, 98, 1.3), 0, 1), (bell(4.5, 98, 1.3), 1.1, 0.7)), 2.6, 0.35, 2200)


def triumph():
    """A bright bell: something was won."""
    return room(mix((bell(3, 294, 0.8), 0, 0.9), (bell(3, 440, 0.8), 0.16, 0.7), (bell(3, 587, 0.7), 0.32, 0.6)), 2.4, 0.33)


def alarm():
    return room(mix(*[(bell(0.9, 370, 0.22), i * 0.24, 0.9 - 0.15 * i) for i in range(3)]), 1.2, 0.28)


# --------------------------------------------------------------------------- music


def organ(f, seconds, brightness):
    """A pipe organ in a large, ruined hall."""
    t = time(seconds)
    out = np.zeros(len(t))
    for detune in (-0.0016, 0.0013):
        for k, loudness in [(0.5, 0.55), (1, 1), (2, 0.55), (3, 0.28), (4, 0.22), (6, 0.1), (8, 0.06)]:
            if f * k < 5000:
                out += loudness * brightness ** max(k - 1, 0) * np.sin(2 * np.pi * f * k * (1 + detune) * t + k * 1.7)
    return out


def choir(f, seconds):
    """Many voices on a dark vowel."""
    t = time(seconds)
    out = np.zeros(len(t))
    for voice in range(5):
        wobble = 1 + 0.004 * np.sin(2 * np.pi * (4.6 + voice * 0.23) * t + voice * 2) + random.uniform(-0.004, 0.004)
        phase = 2 * np.pi * np.cumsum(f * wobble) / RATE
        for k in range(1, 16):
            h = f * k
            formant = np.exp(-(((h - 430) / 160) ** 2)) + 0.5 * np.exp(-(((h - 780) / 180) ** 2)) + 0.12 * np.exp(-(((h - 2500) / 400) ** 2))
            out += (formant + 0.02) * np.sin(phase * k + voice * k)
    return out


def swell(signal, attack, release):
    t = time(len(signal) / RATE)
    end = len(signal) / RATE
    return signal * np.sin(np.pi / 2 * np.minimum(t / attack, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((end - t) / release, 0, 1)) ** 2


NOTE = {name: 440 * 2 ** ((i - 9) / 12) for i, name in enumerate("C Db D Eb E F Gb G Ab A Bb B".split())}


def pitch(name):
    return NOTE[name[:-1]] * 2.0 ** (int(name[-1]) - 4)


def loop(signal, seconds):
    """Lay the tail over the beginning, so that it can repeat without a seam."""
    n = int(seconds * RATE)
    out = signal[:n].copy()
    rest = signal[n : 2 * n]
    out[: len(rest)] += rest
    return out


# Chords of 6 seconds: bass, organ, choir.
HYMN = [
    ("D2", "D3 A3 F4", "D4 A4"),
    ("D2", "D3 A3 E4", "E4 A4"),
    ("Bb1", "D3 Bb3 F4", "D4 F4"),
    ("G1", "D3 G3 Bb3", "D4 G4"),
    ("D2", "D3 A3 F4", "F4 A4"),
    ("F2", "C3 A3 F4", "F4 C5"),
    ("G1", "D3 Bb3 G4", "D4 Bb4"),
    ("A1", "E3 A3 Db4", "E4 A4"),
]


def hymn():
    """The menu: organ, choir and a distant hammer."""
    beat = 6.0
    parts = []
    for i, (bass, chord, voices) in enumerate(HYMN):
        at = i * beat
        parts.append((swell(organ(pitch(bass), beat + 1.5, 0.5), 0.8, 1.4), at, 0.5))
        for name in chord.split():
            parts.append((swell(organ(pitch(name), beat + 1.2, 0.35), 1.0, 1.4), at, 0.16))
        if i >= 2:
            for name in voices.split():
                parts.append((swell(choir(pitch(name), beat + 1.6), 1.8, 1.8), at, 0.07))
        anvil = ring(1.6, [(233, 0.6, 0.12), (587, 1, 0.2), (932, 0.6, 0.15), (1489, 0.3, 0.08)])
        parts.append((anvil, at + 3.0, 0.09))
        if i % 4 == 0:
            parts.append((bell(5, 73.4, 1.4), at, 0.5))
    return stereo_loop(room(mix(*parts), 4.0, 0.42, 2600), beat * len(HYMN))


def battle():
    """In a match: low, restless, and out of the way."""
    beat = 6.0
    parts = []
    for i, bass in enumerate(["D2", "D2", "Eb2", "D2", "D2", "C2", "Bb1", "A1"]):
        at = i * beat
        parts.append((swell(organ(pitch(bass), beat + 1.5, 0.25), 1.5, 1.8), at, 0.5))
        if i % 2 == 1:
            parts.append((swell(choir(pitch(bass) * 2, beat + 1.5), 2.2, 2.2), at, 0.05))
        for k, loudness in [(0, 1), (0.75, 0.45), (3, 0.8), (4.5, 0.4)]:
            drum = drive(sweep(0.9, 95, 38, 12) * decay(0.9, 0.12), 1.6)
            parts.append((drum, at + k, 0.55 * loudness))
        if i % 4 == 2:
            parts.append((ring(1.6, [(233, 0.7, 0.14), (587, 1, 0.18), (932, 0.5, 0.12)]), at + 1.5, 0.05))
    wind = band(noise(beat * 8), 120, 500) * (1 + 0.5 * np.sin(2 * np.pi * time(beat * 8) / 24))
    parts.append((wind, 0, 0.12))
    return stereo_loop(room(mix(*parts), 3.5, 0.4, 1800), beat * 8)


def stereo_loop(signal, seconds):
    """Different rooms for both ears make it wide."""
    left = room(signal, 1.2, 0.3, 2500)
    right = room(signal, 1.2, 0.3, 2500)
    return np.stack([loop(left, seconds), loop(right, seconds)], axis=1)


SOUNDS = {
    # name: (function, loudness of the peak)
    "gun": (gun, 0.5), "cannon": (cannon, 0.8), "rocket": (rocket, 0.6), "mortar": (mortar, 0.75),
    "hammer_shot": (hammer_shot, 0.8), "crash": (crash, 0.7),
    "judgement": (judgement, 0.95), "hunted": (hunted, 0.7),
    "explosion": (lambda: explosion(0.2), 0.8), "explosion_big": (lambda: explosion(1.0), 0.95),
    "slag": (slag, 0.85), "stoke": (stoke, 0.75), "dash": (dash, 0.8), "eruption": (eruption, 0.95),
    "meltdown": (meltdown, 0.8), "reclaim": (reclaim, 0.4),
    "hover": (hover, 0.18), "click": (click, 0.45), "order": (order, 0.3), "deny": (deny, 0.4),
    "ready": (ready, 0.45), "place": (place, 0.7),
    "horn": (horn, 0.6), "toll": (toll, 0.8), "triumph": (triumph, 0.7), "alarm": (alarm, 0.65),
    "hymn": (hymn, 0.7), "battle": (battle, 0.6),
}


def save(name, signal, peak):
    is_music = signal.ndim == 2
    if not is_music:
        # Cut what nobody hears any more, and end softly.
        loud = np.nonzero(np.abs(signal) > np.abs(signal).max() * 0.002)[0]
        signal = signal[: loud[-1] + 1]
        fade = min(len(signal), int(0.02 * RATE))
        signal[-fade:] *= np.linspace(1, 0, fade)
    signal = signal / np.abs(signal).max() * peak
    data = (signal * 32767).astype("<i2").tobytes()
    command = ["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2" if is_music else "1", "-i", "-"]
    command += ["-c:a", "libvorbis", "-q:a", "4", "-bitexact"] if is_music else ["-bitexact"]
    path = OUT / f"{name}.{'ogg' if is_music else 'wav'}"
    subprocess.run([*command, str(path)], input=data, check=True)
    rms = np.sqrt(np.mean(signal**2))
    print(f"{name:14} {len(signal) / RATE:5.1f} s  level {20 * np.log10(rms):6.1f} dB  {path.stat().st_size // 1000} KB")


OUT.mkdir(parents=True, exist_ok=True)
for name in sys.argv[1:] or SOUNDS:
    function, peak = SOUNDS[name]
    save(name, function(), peak)
