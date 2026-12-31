"""Makes the sounds of the game: python3 tools/make_sounds.py [name ...]

Sounds that are heard all the time exist in three versions (`gun`, `gun_2`, `gun_3`), so that a
battle does not sound like a machine that repeats itself.

Everything is computed here, so nobody else has rights to it. Needs numpy and ffmpeg. The music
and all voices come from elsewhere, see docs/soundtrack.md.
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "game/audio"
random = np.random.default_rng(7)
# Factor for all pitches; differs between the versions of a sound.
tune = 1.0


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
    f = (end + (start - end) * np.exp(-t * speed)) * tune
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def ring(seconds, modes):
    """Struck metal: (frequency, loudness, half-life) of every way it vibrates."""
    t = time(seconds)
    parts = [a * np.sin(2 * np.pi * f * tune * t + i) * 0.5 ** (t / h) for i, (f, a, h) in enumerate(modes)]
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


def buzz(seconds, start, end, harmonics=12, dark=1.0, wobble=0.0, rate=6.0):
    """A rough tone like a motor or a horn that glides from one pitch to another."""
    t = time(seconds)
    f = (start + (end - start) * t / seconds) * (1 + wobble * np.sin(2 * np.pi * rate * t)) * tune
    phase = 2 * np.pi * np.cumsum(f) / RATE
    return sum(np.sin(phase * k + k * k) / k**dark for k in range(1, harmonics + 1))


def swell(seconds, top, fall):
    """Grows until `top`, stays, and fades within the last `fall` seconds."""
    t = time(seconds)
    return np.clip(t / top, 0, 1) ** 2 * np.clip((seconds - t) / fall, 0, 1)


def whoosh(seconds, low, high, peak=0.5):
    """Something large passes: noise that opens and closes."""
    t = time(seconds) / seconds
    shape = np.where(t < peak, t / peak, (1 - t) / (1 - peak)) ** 2
    dark, bright = band(noise(seconds), low, (low * high) ** 0.5), band(noise(seconds), low, high)
    return (dark * (1 - shape) + bright * shape) * shape


def crackle(seconds, per_second, low, high):
    """Sparks and embers: short clicks at random moments."""
    n = int(seconds * RATE)
    clicks = np.zeros(n)
    at = random.integers(0, n, int(per_second * seconds))
    clicks[at] = random.uniform(0.2, 1, len(at)) * random.choice([-1, 1], len(at))
    grain = noise(0.012) * 0.5 ** (time(0.012) / 0.002)
    return band(np.convolve(clicks, grain)[:n], low, high)


def arc(seconds, pitch=90):
    """Electricity: a hard buzz that tears and jumps."""
    t = time(seconds)
    jumps = np.repeat(random.uniform(0.5, 1.6, int(seconds * 45) + 1), RATE // 45 + 1)[: len(t)]
    saw = 2 * ((np.cumsum(pitch * jumps * tune) / RATE) % 1) - 1
    gate = np.repeat(random.random(int(seconds * 60) + 1) > 0.3, RATE // 60 + 1)[: len(t)]
    return band(drive(saw + noise(seconds) * 0.35, 4) * gate, 500, 9000)


def chain(seconds, count, low=700, high=2600):
    """Heavy links run over an edge."""
    parts = []
    for i in range(count):
        f = random.uniform(low, high)
        link = ring(0.16, [(f, 1, 0.014), (f * 1.62, 0.7, 0.01), (f * 2.41, 0.4, 0.008)])
        parts.append((link, seconds * (i + random.uniform(0, 0.5)) / count, random.uniform(0.4, 1)))
    return mix(*parts)


def scrap(seconds, count, low=180, high=1300, life=0.05):
    """Plates and beams fall onto each other."""
    parts = []
    for _ in range(count):
        f = random.uniform(low, high)
        plate = ring(0.5, [(f, 1, life), (f * 1.47, 0.6, life * 0.8), (f * 2.13, 0.4, life * 0.6), (f * 3.3, 0.2, life * 0.4)])
        parts.append((plate, seconds * random.random() ** 1.4, random.uniform(0.3, 1) * (low / f) ** 0.3))
    return mix(*parts)


def choir(seconds, notes, top=0.3, fall=0.8):
    """Voices far away that sing one vowel: many slightly wrong tones through a mouth."""
    out = 0
    for note in notes:
        for _ in range(4):
            out = out + buzz(seconds, note * random.uniform(0.993, 1.007), note * random.uniform(0.993, 1.007), 16, 0.7, 0.006, random.uniform(4.5, 6))
    mouth = band(out, 300, 800) + 0.7 * band(out, 900, 1300) + 0.25 * band(out, 2300, 2900)
    return mouth / np.abs(mouth).max() * swell(seconds, top, fall)


def thump(seconds, start, end, life, dirt=2.5):
    """The body of a blow, felt more than heard."""
    return drive(sweep(seconds, start, end, 14) * decay(seconds, life), dirt)


def even(signal):
    return signal / np.abs(signal).max()


# ------------------------------------------------------------------------- weapons


def gun():
    """Bots: a nail, driven by a blow of steam."""
    snap = band(noise(0.10), 1400, 9000) * decay(0.10, 0.007, 0.0005)
    bolt = ring(0.16, [(1730, 0.5, 0.010), (2890, 0.35, 0.007), (640, 0.6, 0.014)])
    return room(mix((thump(0.16, 330, 92, 0.020), 0, 1), (even(snap), 0, 0.75), (even(bolt), 0.004, 0.35)), 0.3, 0.10)


def cannon():
    """Tanks: one hard blow, then the breech throws out the case."""
    crack = band(noise(0.4), 300, 6500) * decay(0.4, 0.018, 0.0005)
    breech = scrap(0.03, 3, 380, 1100, 0.035)
    return room(drive(mix((thump(0.9, 210, 38, 0.11, 3), 0, 1), (even(crack), 0, 0.7), (even(breech), 0.30, 0.22)), 1.5), 1.1, 0.20, 3200)


def rocket():
    """The bolt opens, the fire catches, and it is gone."""
    t = time(1.1)
    fire = even(band(noise(1.1), 350, 6500)) * np.minimum(t / 0.05, 1) * 0.5 ** (t / 0.20)
    howl = even(sweep(1.1, 900, 340, 2.5)) * np.minimum(t / 0.08, 1) * 0.5 ** (t / 0.16)
    return room(mix((thump(0.35, 240, 62, 0.05), 0, 0.9), (fire, 0.01, 0.75), (howl, 0.02, 0.10)), 0.8, 0.16)


def salvo():
    """The organ of the artillery: five pipes, one after the other."""
    parts = [(rocket(), at, loud) for at, loud in ((0, 0.8), (0.07, 0.7), (0.15, 0.85), (0.22, 0.7), (0.31, 1.0))]
    ground = even(band(noise(1.8), 28, 170)) * swell(1.8, 0.10, 1.3)
    return room(drive(mix(*parts, (ground, 0, 0.9), (thump(0.9, 120, 32, 0.18), 0, 0.8)), 1.3), 1.4, 0.20, 3000)


def beam():
    """The guns of a Colossus: light with the weight of a hammer."""
    ray = even(band(buzz(0.7, 620, 88, 18, 0.55), 80, 5200)) * decay(0.7, 0.10, 0.003)
    return room(drive(mix((ray, 0, 0.7), (thump(0.8, 170, 33, 0.14, 3), 0, 1), (ring(0.8, [(523, 1, 0.10), (784, 0.5, 0.07), (1318, 0.3, 0.05)]), 0, 0.15)), 1.4), 1.2, 0.22, 3000)


def hit():
    """A nail meets iron."""
    f = random.uniform(1500, 2900)
    return mix((ring(0.14, [(f, 1, 0.012), (f * 1.53, 0.6, 0.009), (f * 0.44, 0.7, 0.012)]), 0, 0.7), (even(band(noise(0.05), 1800, 9000)) * decay(0.05, 0.005), 0, 0.4))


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


def blast():
    """A rocket or a small shell hits: short and hard."""
    crack = band(noise(0.5), 500, 7000) * decay(0.5, 0.022, 0.0005)
    dirt = band(noise(0.7), 200, 2600) * decay(0.7, 0.07, 0.02) * (random.random(int(0.7 * RATE)) > 0.5)
    return room(drive(mix((thump(0.7, 200, 44, 0.10, 3), 0, 1), (even(crack), 0, 0.55), (even(dirt), 0.03, 0.22)), 1.5), 0.9, 0.18, 2800)


def barrage():
    """Five rockets come down, and the earth after them."""
    hits = [(blast(), at, loud) for at, loud in ((0, 1), (0.06, 0.7), (0.11, 0.8), (0.19, 0.6), (0.27, 0.7))]
    rain = band(noise(1.8), 250, 3200) * swell(1.8, 0.35, 1.2) * (random.random(int(1.8 * RATE)) > 0.75)
    return room(drive(mix(*hits, (thump(1.5, 95, 27, 0.30), 0, 1), (even(rain), 0.15, 0.20)), 1.4), 1.8, 0.24, 2000)


def crash_small():
    """A bot falls over its own legs."""
    return room(mix((thump(0.25, 210, 70, 0.035), 0, 0.7), (even(scrap(0.16, 5, 480, 2100, 0.022)), 0, 0.8)), 0.4, 0.14)


def crash():
    """A machine falls apart, and its boiler bursts."""
    burst = even(band(noise(0.8), 60, 1600)) * decay(0.8, 0.09)
    return room(drive(mix((burst, 0, 0.8), (thump(0.8, 150, 36, 0.13), 0, 1), (even(scrap(0.55, 14, 170, 1400, 0.05)), 0.04, 0.6)), 1.3), 1.0, 0.2, 3000)


def giant_fall():
    """A cathedral comes down."""
    groan = even(band(buzz(1.6, 64, 31, 24, 0.5, 0.03, 5), 30, 900)) * swell(1.6, 0.4, 0.5)
    fall_ = [(explosion(1.0), at, loud) for at, loud in ((0.9, 0.9), (1.35, 0.7))]
    return room(drive(mix((groan, 0, 0.7), *fall_, (even(scrap(1.9, 46, 80, 900, 0.10)), 0.7, 0.7), (bell(3.2, 58, 0.9), 0.9, 0.7)), 1.3), 2.6, 0.28, 2400)


def giant_step():
    """The foot of a Colossus. The ground gives way a little."""
    return room(mix((thump(0.7, 88, 28, 0.13, 2), 0, 1), (even(band(noise(0.4), 80, 700)) * decay(0.4, 0.05, 0.01), 0.01, 0.4), (even(chain(0.25, 5, 300, 900)), 0.05, 0.10)), 0.9, 0.2, 1600)


# --------------------------------------------------- the seven commanders: their attacks


def kiln_shot():
    """A forge hammer and a cannon at once."""
    metal = ring(0.5, [(311, 0.7, 0.05), (523, 0.6, 0.07), (841, 0.4, 0.05), (1397, 0.25, 0.03)])
    return room(mix(thump(0.5, 230, 52, 0.09), (metal, 0, 0.45), (band(noise(0.2), 400, 4500) * decay(0.2, 0.02), 0, 0.4)), 0.6, 0.15)


def barrow_shot():
    """A load of scrap, thrown by hand."""
    return room(mix((thump(0.5, 150, 45, 0.08), 0, 0.9), (even(scrap(0.12, 7, 260, 1500, 0.03)), 0, 0.7), (even(whoosh(0.35, 200, 1800, 0.3)), 0, 0.3)), 0.5, 0.15)


def shrike_shot():
    """A wire snaps, a thorn flies."""
    wire = ring(0.3, [(1240, 1, 0.022), (1873, 0.7, 0.016), (3110, 0.45, 0.01)])
    return room(mix((wire, 0, 0.5), (thump(0.25, 340, 90, 0.03), 0, 0.8), (even(whoosh(0.22, 1500, 8000, 0.15)), 0, 0.5)), 0.4, 0.12)


def paragon_shot():
    """A hammer blow in a large hall."""
    return room(mix((bell(0.9, 392, 0.13), 0, 0.5), (thump(0.4, 210, 65, 0.07), 0, 0.9), (band(noise(0.1), 800, 5000) * decay(0.1, 0.012), 0, 0.3)), 0.9, 0.22)


def tempest_shot():
    return room(mix((even(arc(0.2, 140)) * decay(0.2, 0.045), 0, 0.6), (even(sweep(0.25, 1900, 160, 26) * decay(0.25, 0.04)), 0, 0.5), (thump(0.25, 190, 70, 0.035), 0, 0.5)), 0.4, 0.14)


def toll_shot():
    """A gun as wide as a bell."""
    return room(drive(mix(thump(1.0, 145, 34, 0.17, 3), (bell(1.0, 174, 0.14), 0, 0.4), (band(noise(0.6), 80, 1800) * decay(0.6, 0.06), 0, 0.6)), 1.5), 1.2, 0.22, 2400)


def brood_shot():
    return room(mix((even(buzz(0.16, 420, 190, 8)) * decay(0.16, 0.03), 0, 0.5), (ring(0.12, [(2100, 1, 0.012), (3370, 0.5, 0.008)]), 0, 0.35), (thump(0.2, 260, 100, 0.03), 0, 0.7)), 0.35, 0.12)


# -------------------------------------------------- the seven commanders: their attacks hit
# A hit is short and dry, with a hard start and a low body, so that one feels each attack.


def blow(top, floor, seconds):
    """The body of all hits: a fist that lands."""
    return drive(mix((thump(0.4, top, floor, seconds, 2), 0, 1), (band(noise(0.05), 900, 8000) * decay(0.05, 0.005, 0.0003), 0, 0.5)), 1.6)


def kiln_hit():
    """Hot iron meets cold iron, and sparks fly."""
    anvil = ring(0.35, [(466, 0.8, 0.05), (741, 0.6, 0.04), (1190, 0.45, 0.03), (2210, 0.3, 0.018)])
    return room(mix((blow(250, 55, 0.05), 0, 1), (anvil, 0.002, 0.5), (even(crackle(0.3, 260, 1500, 9000)) * decay(0.3, 0.05), 0.01, 0.3)), 0.35, 0.1)


def barrow_hit():
    """A heavy load of scrap lands."""
    return room(mix((blow(170, 42, 0.07), 0, 1), (even(scrap(0.10, 8, 240, 1300, 0.04)), 0, 0.75)), 0.4, 0.12)


def shrike_hit():
    """A blade goes in."""
    edge = ring(0.3, [(2350, 0.7, 0.03), (3520, 0.5, 0.022), (5230, 0.3, 0.012)])
    return room(mix((blow(320, 70, 0.035), 0, 0.95), (edge, 0, 0.45), (even(whoosh(0.12, 6000, 1200, 0.1)), 0, 0.4)), 0.3, 0.1)


def paragon_hit():
    """A hammer strikes a gong."""
    return room(mix((blow(230, 62, 0.05), 0, 1), (bell(0.6, 587, 0.09), 0, 0.5)), 0.6, 0.18)


def tempest_hit():
    """The bolt strikes."""
    return room(mix((blow(280, 66, 0.04), 0, 0.85), (even(arc(0.16, 190)) * decay(0.16, 0.03, 0.0005), 0, 0.75)), 0.35, 0.12)


def toll_hit():
    """A shell as heavy as a bell comes down."""
    roar = band(noise(0.7), 70, 1300) * decay(0.7, 0.09)
    return room(drive(mix((thump(0.9, 130, 30, 0.13, 3), 0, 1), (roar, 0, 0.8), (even(scrap(0.12, 6, 200, 900, 0.05)), 0.03, 0.35)), 1.6), 0.9, 0.2, 2600)


def brood_hit():
    """Three stings, close together."""
    sting = mix((ring(0.09, [(2700, 1, 0.009), (4100, 0.5, 0.006)]), 0, 0.5), (thump(0.12, 300, 95, 0.02), 0, 0.9))
    return room(mix((sting, 0, 1), (sting, 0.035, 0.8), (sting, 0.065, 0.65)), 0.3, 0.1)


# -------------------------------------------------- the seven commanders: their abilities


def kiln_1():
    """Slag Shot: the furnace spits."""
    return room(mix((even(whoosh(0.9, 120, 1700, 0.3)), 0, 0.9), (thump(0.7, 230, 48, 0.14), 0, 1), (even(crackle(0.9, 140, 900, 7000)) * decay(0.9, 0.2), 0.05, 0.35)), 0.8, 0.2)


def kiln_2():
    """Stoke: the bellows breathe in, the fire answers."""
    fire = even(band(noise(1.5), 60, 1100)) * swell(1.5, 0.5, 0.8)
    return room(mix((fire, 0, 0.9), (even(crackle(1.5, 200, 800, 6000)) * swell(1.5, 0.6, 0.7), 0, 0.4), (bell(1.5, 147, 0.4), 0.42, 0.5), (thump(0.6, 110, 42, 0.14), 0.42, 0.8)), 1.2, 0.26)


def kiln_3():
    """Piston Dash: steam, then iron against iron."""
    steam = even(band(noise(0.8), 900, 8000)) * decay(0.8, 0.13, 0.01)
    return room(mix((steam, 0, 0.6), (thump(0.4, 120, 60, 0.08), 0, 0.9), (even(scrap(0.03, 3, 200, 500, 0.08)), 0.2, 0.6), (thump(0.4, 170, 50, 0.07), 0.2, 0.9)), 0.6, 0.17)


def kiln_4():
    """Eruption, the warning: the ground groans, and it gets louder until it bursts."""
    t = time(0.95)
    groan = even(band(buzz(0.95, 34, 82, 20, 0.6), 30, 700)) * (t / 0.95) ** 1.5
    return mix((groan, 0, 1), (even(crackle(0.95, 260, 300, 4000)) * (t / 0.95) ** 2, 0, 0.6), (bell(0.95, 98, 0.4), 0, 0.5))


def barrow_1():
    """Hook: the claw leaves, the chain follows."""
    return room(mix((even(whoosh(0.5, 250, 2600, 0.2)), 0, 0.6), (even(chain(0.75, 17)), 0.03, 0.6), (thump(0.4, 160, 55, 0.07), 0, 0.9)), 0.6, 0.16)


def barrow_2():
    """Devour: iron is chewed."""
    grind = even(band(buzz(1.3, 47, 38, 24, 0.5, 0.05, 11) * (1 + 0.8 * np.sin(2 * np.pi * 7 * time(1.3))), 60, 1400)) * swell(1.3, 0.12, 0.4)
    return room(mix((grind, 0, 0.8), (even(scrap(1.0, 26, 150, 1500, 0.04)), 0, 0.8), (thump(0.5, 120, 40, 0.12), 1.0, 0.9)), 0.8, 0.18)


def barrow_3():
    """Stampede: heavy feet, faster and faster."""
    steps = [(thump(0.3, 130, 42, 0.06), at, 0.75 + 0.25 * i / 7) for i, at in enumerate(np.cumsum([0, 0.24, 0.21, 0.18, 0.15, 0.13, 0.12, 0.11]))]
    return room(mix(*steps, (even(band(buzz(1.4, 52, 96, 20, 0.6), 60, 1100)) * swell(1.4, 0.5, 0.4), 0, 0.5)), 0.8, 0.18)


def barrow_4():
    """Avalanche: the whole load leaves the hopper, and is in the air."""
    return room(mix((even(scrap(0.7, 34, 130, 1200, 0.06)), 0, 0.9), (even(whoosh(1.2, 90, 1200, 0.4)), 0.05, 0.8), (thump(0.7, 110, 32, 0.16), 0, 1)), 1.2, 0.2)


def shrike_1():
    """Lance: drawn, released, gone."""
    t = time(0.2)
    draw = even(buzz(0.2, 240, 620, 10)) * (t / 0.2) ** 2
    return room(mix((draw, 0, 0.3), (thump(0.4, 300, 62, 0.06), 0.18, 1), (ring(0.9, [(932, 1, 0.12), (1398, 0.6, 0.09), (2217, 0.4, 0.05)]), 0.18, 0.4), (even(whoosh(0.6, 900, 9000, 0.12)), 0.18, 0.6)), 1.0, 0.2)


def shrike_2():
    """Call of the Hunt: a cry of iron that no bird makes, and then nobody is there."""
    cry = even(band(buzz(1.0, 520, 830, 9, 0.8, 0.03, 13), 400, 5000)) * swell(1.0, 0.1, 0.6)
    return room(mix((cry, 0, 0.6), (even(whoosh(1.0, 300, 5000, 0.7)), 0.3, 0.5), (bell(1.0, 207, 0.3), 0, 0.35)), 1.8, 0.36)


def shrike_3():
    """Pounce: wings of blades, then the landing."""
    return room(mix((even(whoosh(0.45, 500, 7000, 0.55)), 0, 0.7), (even(chain(0.3, 9, 1800, 4800)), 0.02, 0.3), (thump(0.4, 210, 48, 0.09), 0.36, 1)), 0.6, 0.16)


def shrike_4():
    """Verdict: a bell for one, and a blade that waits."""
    blade = ring(1.6, [(1865, 1, 0.35), (2794, 0.6, 0.25), (4186, 0.3, 0.15)]) * swell(1.6, 0.5, 0.3)
    return room(mix((bell(1.8, 116, 0.7), 0, 1), (blade, 0.1, 0.25), (even(band(buzz(1.4, 58, 55, 14, 0.7), 40, 600)) * swell(1.4, 0.6, 0.4), 0, 0.4)), 2.0, 0.32)


def paragon_1():
    """Decree: a sentence is struck."""
    brass = even(band(buzz(0.7, 196, 196, 14, 0.8), 150, 2600)) * decay(0.7, 0.14, 0.015)
    return room(mix((brass, 0, 0.7), (thump(0.5, 190, 55, 0.09), 0, 0.9), (bell(0.9, 392, 0.2), 0, 0.4), (even(whoosh(0.5, 600, 5000, 0.2)), 0, 0.3)), 1.1, 0.24)


def paragon_2():
    """Shield Wall: a hundred shields hit the ground."""
    shields = [(even(scrap(0.02, 2, 300, 700, 0.09)), at, v) for at, v in ((0, 1), (0.05, 0.7), (0.09, 0.8), (0.13, 0.5), (0.18, 0.4))]
    return room(mix(*shields, (thump(0.6, 140, 42, 0.12), 0, 1.1), (choir(1.6, (147, 220, 294), 0.35, 0.9), 0.05, 0.45)), 1.6, 0.26)


def paragon_3():
    """Advance: a short call, and everybody walks."""
    call = [(even(band(buzz(0.35, f, f, 14, 0.8), 150, 2800)) * swell(0.35, 0.03, 0.2), at, 0.6) for f, at in ((196, 0), (294, 0.2))]
    return room(mix(*call, (thump(0.4, 130, 48, 0.08), 0, 0.8), (thump(0.4, 130, 48, 0.08), 0.2, 0.9), (even(whoosh(0.6, 200, 2200, 0.5)), 0.1, 0.4)), 1.0, 0.24)


def paragon_4():
    """Miracle: voices rise out of the ground, and so do the dead."""
    return room(mix((choir(2.6, (98, 147, 196, 294, 392), 1.3, 1.0), 0, 1), (bell(2.4, 294, 0.8), 1.2, 0.6), (even(crackle(2.4, 90, 500, 5000)) * swell(2.4, 1.0, 0.9), 0, 0.2), (thump(0.8, 90, 36, 0.2), 1.2, 0.7)), 2.4, 0.34)


def tempest_1():
    """Ball Lightning: a hum with teeth."""
    hum = even(band(buzz(0.9, 110, 165, 16, 0.6, 0.04, 23), 90, 3500)) * decay(0.9, 0.3, 0.03)
    return room(mix((hum, 0, 0.6), (even(arc(0.9, 120)) * decay(0.9, 0.22), 0, 0.5), (thump(0.4, 220, 60, 0.07), 0, 0.8)), 0.8, 0.2)


def tempest_2():
    """Static Field: everything around is charged at once."""
    return room(mix((even(arc(0.7, 200)) * decay(0.7, 0.12), 0, 0.7), (even(crackle(1.2, 420, 1500, 9000)) * decay(1.2, 0.25), 0.03, 0.5), (thump(0.6, 160, 44, 0.12), 0, 1), (ring(1.2, [(659, 1, 0.18), (988, 0.6, 0.14)]), 0, 0.2)), 1.0, 0.24)


def tempest_3():
    """Flicker: gone, and there."""
    out = even(sweep(0.16, 300, 2600, -9)) * swell(0.16, 0.12, 0.02)
    return room(mix((out, 0, 0.35), (even(arc(0.25, 260)) * decay(0.25, 0.05), 0.14, 0.7), (thump(0.3, 260, 66, 0.05), 0.14, 1)), 0.6, 0.18)


def tempest_4():
    """Storm: the sky opens."""
    roll = even(band(noise(2.6), 25, 260)) * decay(2.6, 0.55, 0.02) * (0.7 + 0.3 * band(noise(2.6), 1, 7) * 6)
    crack = even(band(noise(0.5), 600, 9000)) * decay(0.5, 0.04)
    return room(drive(mix((crack, 0, 0.8), (even(arc(0.5, 80)) * decay(0.5, 0.1), 0, 0.6), (roll, 0.02, 1.1), (thump(1.2, 120, 28, 0.3), 0.02, 0.9)), 1.6), 2.2, 0.26, 2600)


def toll_1():
    """Knell: a shell with a long way to fall."""
    return room(drive(mix(thump(1.0, 170, 33, 0.18, 3), (bell(1.5, 131, 0.35), 0, 0.6), (even(sweep(0.9, 900, 420, 2) * swell(0.9, 0.2, 0.5)), 0.12, 0.08)), 1.4), 1.6, 0.26, 2600)


def toll_2():
    """Peal: the bell itself."""
    return room(mix((bell(3.0, 82, 0.9), 0, 1), (bell(3.0, 165, 0.6), 0, 0.5), (thump(0.8, 110, 34, 0.18), 0, 0.9)), 2.2, 0.3, 3000)


def toll_3():
    """Siege: the spades go into the ground, and chains pull them tight."""
    return room(mix((even(chain(0.8, 21, 420, 1500)), 0, 0.7), (even(band(buzz(0.8, 48, 92, 20, 0.6), 50, 1000)) * swell(0.8, 0.3, 0.2), 0, 0.6), (thump(0.5, 130, 38, 0.12), 0.72, 1)), 0.7, 0.18)


def toll_4():
    """Last Hour: the clock strikes, and the shells are on their way."""
    strikes = [(bell(1.6, 98, 0.5), i * 0.42, 1 - 0.12 * i) for i in range(3)]
    fall = even(sweep(1.6, 1300, 320, 1.1)) * swell(1.6, 0.8, 0.3)
    return room(mix(*strikes, (fall, 0.4, 0.09), (even(band(noise(1.8), 30, 300)) * swell(1.8, 1.0, 0.6), 0, 0.5)), 2.2, 0.3, 2600)


def brood_1():
    """Swarm: all of them, at once."""
    wings = sum(buzz(0.9, f, f * 1.5, 9, 0.8, 0.03, r) for f, r in ((128, 9), (141, 13), (167, 17), (186, 11)))
    return room(mix((even(band(wings, 150, 4200)) * swell(0.9, 0.12, 0.5), 0, 0.7), (even(whoosh(0.8, 400, 5000, 0.4)), 0, 0.4), (thump(0.3, 200, 70, 0.05), 0, 0.6)), 0.7, 0.18)


def brood_2():
    """Clutch: five moulds open."""
    births = [(mix(thump(0.2, 230, 75, 0.035), (ring(0.2, [(880, 1, 0.03), (1320, 0.6, 0.02)]), 0, 0.4)), i * 0.09, 0.7 + 0.07 * i) for i in range(5)]
    return room(mix(*births, (even(band(noise(0.8), 1500, 8000)) * decay(0.8, 0.16), 0, 0.25)), 0.8, 0.2)


def brood_3():
    """Skitter: many legs, one jump."""
    legs = [(ring(0.06, [(random.uniform(900, 2200), 1, 0.006)]), i * 0.022, random.uniform(0.4, 1)) for i in range(14)]
    return room(mix(*legs, (even(whoosh(0.4, 400, 4500, 0.6)), 0.08, 0.7), (thump(0.3, 180, 58, 0.06), 0.4, 0.9)), 0.5, 0.16)


def brood_4():
    """Hive: something large wakes up and hums."""
    hum = even(band(buzz(2.2, 55, 82, 22, 0.6, 0.02, 7) + buzz(2.2, 83, 123, 14, 0.7, 0.03, 9), 50, 1900)) * swell(2.2, 0.6, 0.8)
    return room(mix((hum, 0, 0.8), (even(scrap(0.4, 9, 200, 900, 0.07)), 0, 0.6), (thump(0.9, 110, 34, 0.2), 0, 1)), 1.4, 0.24)


# --------------------------------------------------------------- what happens to all of them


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


def home():
    """Back at the fountain."""
    return room(mix((choir(1.2, (196, 294), 0.3, 0.7), 0, 0.5), (even(whoosh(0.9, 200, 3000, 0.4)), 0, 0.5), (bell(1.6, 294, 0.5), 0.3, 0.6)), 1.5, 0.3)


def hurt():
    """The own commander takes a heavy hit: felt inside of the armor."""
    return room(mix((thump(0.35, 120, 40, 0.07, 3), 0, 1), (even(scrap(0.05, 4, 170, 520, 0.06)), 0, 0.5)), 0.4, 0.14, 1600)


def heartbeat():
    """The fire is almost out."""
    return mix((thump(0.4, 78, 38, 0.08, 1.5), 0, 1), (thump(0.4, 70, 36, 0.09, 1.5), 0.22, 0.7))


def kill():
    """An enemy commander fell, and it was you."""
    return room(mix((thump(0.7, 150, 38, 0.15), 0, 1), (bell(1.8, 220, 0.5), 0, 0.7), (bell(1.8, 330, 0.45), 0.1, 0.5), (even(scrap(0.3, 8, 250, 1200, 0.05)), 0.03, 0.4)), 1.6, 0.28)


def ally_kill():
    """An enemy commander fell, and it was an ally: the same bells, further away."""
    return room(mix((thump(0.5, 130, 40, 0.12), 0, 0.7), (bell(1.4, 220, 0.4), 0, 0.7), (bell(1.4, 330, 0.35), 0.1, 0.45)), 1.5, 0.45, 2600)


def ally_fall():
    """An ally fell: two bells go down."""
    return room(mix((thump(0.6, 110, 32, 0.16), 0, 0.8), (bell(1.8, 196, 0.45), 0, 0.7), (bell(2.0, 147, 0.5), 0.16, 0.7)), 1.7, 0.42, 2200)


def spree():
    """More than one kill, or a streak: a hammer, then bright bells over a fire."""
    fire = even(whoosh(1.1, 150, 4200, 0.35))
    bells = [(bell(2.4, f, 0.7), 0.09 * i, 0.75) for i, f in enumerate((220, 330, 440, 660))]
    return room(drive(mix((thump(0.9, 170, 34, 0.2, 3), 0, 1.1), (fire, 0.02, 0.4), (even(scrap(0.4, 14, 250, 1500, 0.05)), 0.02, 0.4), *bells), 1.3), 2.0, 0.3)


def doom():
    """The enemy did that: the same hammer, and the bells go down into the dark."""
    bells = [(bell(2.6, f, 0.8), 0.13 * i, 0.8) for i, f in enumerate((196, 156, 131, 98))]
    return room(drive(mix((thump(1.0, 130, 28, 0.24, 3), 0, 1.1), (even(band(noise(1.2), 40, 420)) * swell(1.2, 0.2, 0.8), 0, 0.5), *bells), 1.4), 2.4, 0.34, 2200)


def level_up():
    fire = even(whoosh(1.0, 200, 5000, 0.6))
    return room(mix((fire, 0, 0.3), *[(bell(1.4, f, 0.35), 0.1 * i, 0.6) for i, f in enumerate((294, 440, 587, 880))]), 1.4, 0.3)


def cooled():
    """An ability is ready again."""
    return room(mix((ring(0.3, [(784, 1, 0.04), (1175, 0.5, 0.03)]), 0, 0.5), (thump(0.15, 170, 80, 0.02), 0, 0.4)), 0.4, 0.18)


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


def count():
    """One of the last seconds before a match: a hammer on a hollow shield."""
    return room(mix((thump(0.5, 160, 52, 0.09), 0, 1), (bell(0.8, 196, 0.12), 0, 0.45)), 0.9, 0.25)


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


def fall():
    """A bastion collapses."""
    return room(drive(mix((explosion(1.0), 0, 0.9), (even(scrap(1.6, 40, 90, 900, 0.09)), 0.1, 0.7), (bell(3.0, 65, 0.8), 0.1, 0.6)), 1.4), 2.4, 0.28, 2400)


def victory():
    """The flame is yours."""
    hits = [(thump(1.0, 120, 34, 0.22), at, 1) for at in (0, 0.9)]
    return room(mix(*hits, (choir(4.2, (147, 220, 294, 440), 0.7, 2.0), 0.3, 0.8), *[(bell(3.5, f, 0.9), 0.9 + 0.14 * i, 0.55) for i, f in enumerate((294, 440, 587))]), 3.0, 0.34)


def defeat():
    """The fire goes out."""
    wind = even(band(noise(4.5), 90, 700)) * swell(4.5, 2.0, 2.0)
    return room(mix((bell(4.5, 73, 1.4), 0, 1), (bell(4.5, 78, 1.2), 1.6, 0.8), (choir(4.2, (110, 131, 165), 1.5, 2.0), 0.2, 0.5), (wind, 0, 0.3)), 3.0, 0.34, 2200)


# ------------------------------------------------------------------------------- loops


def loop(signal, seconds):
    """Make the end lead into the start: the rest beyond `seconds` fades out over the start."""
    n = int(seconds * RATE)
    rest = len(signal) - n
    out = signal[:n].copy()
    fade = np.linspace(0, 1, rest)
    out[:rest] = out[:rest] * np.sqrt(fade) + signal[n:] * np.sqrt(1 - fade)
    return out


def ambience():
    """Wind over the crust, and far away the iron still works. 24 seconds."""
    n = 27
    t = time(n)
    gust = 0.6 + 0.25 * np.sin(2 * np.pi * t / 12) + 0.15 * np.sin(2 * np.pi * t / 4.8 + 1)
    wind = even(band(noise(n), 90, 480)) * gust
    deep = even(band(noise(n), 20, 75))
    parts = [(wind, 0, 0.5), (deep, 0, 0.5), (even(crackle(n, 5, 500, 4000)), 0, 0.12)]
    for at in (3.5, 9.8, 15.1, 20.6):
        groan = even(band(buzz(2.6, random.uniform(38, 60), random.uniform(34, 52), 16, 0.7, 0.02, 3), 40, 500)) * swell(2.6, 1.1, 1.2)
        parts += [(groan, at, 0.16), (bell(2.5, random.uniform(90, 140), 0.6), at + 1.4, 0.05)]
    return loop(room(mix(*parts), 1.5, 0.3, 1800)[: n * RATE], 24)


def war():
    """Guns behind the horizon. Louder the more is fought. 16 seconds."""
    n = 19
    parts = [(even(band(noise(n), 25, 160)), 0, 0.35)]
    for _ in range(46):
        size = random.random()
        shot = even(band(noise(1.2), 28, 240 + 260 * (1 - size))) * decay(1.2, 0.1 + 0.2 * size, 0.01)
        parts.append((shot, random.uniform(0, n - 1.3), 0.15 + 0.45 * size * random.random()))
    return loop(room(mix(*parts), 2.0, 0.4, 900)[: n * RATE], 16)


SOUNDS = {
    # name: (function, loudness of the peak)
    "gun": (gun, 0.55), "cannon": (cannon, 0.85), "rocket": (rocket, 0.7), "salvo": (salvo, 0.9),
    "beam": (beam, 0.85), "hit": (hit, 0.35), "blast": (blast, 0.8), "barrage": (barrage, 0.95),
    "crash_small": (crash_small, 0.6), "crash": (crash, 0.8), "giant_fall": (giant_fall, 0.95),
    "giant_step": (giant_step, 0.8), "judgement": (judgement, 0.95), "hunted": (hunted, 0.7),
    "explosion": (lambda: explosion(0.2), 0.8), "explosion_big": (lambda: explosion(1.0), 0.95),
    "kiln_shot": (kiln_shot, 0.8), "barrow_shot": (barrow_shot, 0.8), "shrike_shot": (shrike_shot, 0.7),
    "paragon_shot": (paragon_shot, 0.75), "tempest_shot": (tempest_shot, 0.65), "toll_shot": (toll_shot, 0.9),
    "brood_shot": (brood_shot, 0.6),
    "kiln_hit": (kiln_hit, 0.85), "barrow_hit": (barrow_hit, 0.85), "shrike_hit": (shrike_hit, 0.8),
    "paragon_hit": (paragon_hit, 0.8), "tempest_hit": (tempest_hit, 0.75), "toll_hit": (toll_hit, 0.95),
    "brood_hit": (brood_hit, 0.7), "count": (count, 0.6),
    "kiln_1": (kiln_1, 0.85), "kiln_2": (kiln_2, 0.8), "kiln_3": (kiln_3, 0.85), "kiln_4": (kiln_4, 0.85),
    "barrow_1": (barrow_1, 0.8), "barrow_2": (barrow_2, 0.8), "barrow_3": (barrow_3, 0.85), "barrow_4": (barrow_4, 0.9),
    "shrike_1": (shrike_1, 0.8), "shrike_2": (shrike_2, 0.7), "shrike_3": (shrike_3, 0.8), "shrike_4": (shrike_4, 0.85),
    "paragon_1": (paragon_1, 0.8), "paragon_2": (paragon_2, 0.85), "paragon_3": (paragon_3, 0.8), "paragon_4": (paragon_4, 0.8),
    "tempest_1": (tempest_1, 0.7), "tempest_2": (tempest_2, 0.75), "tempest_3": (tempest_3, 0.75), "tempest_4": (tempest_4, 0.95),
    "toll_1": (toll_1, 0.9), "toll_2": (toll_2, 0.9), "toll_3": (toll_3, 0.85), "toll_4": (toll_4, 0.85),
    "brood_1": (brood_1, 0.7), "brood_2": (brood_2, 0.75), "brood_3": (brood_3, 0.75), "brood_4": (brood_4, 0.8),
    "stoke": (kiln_2, 0.75), "eruption": (eruption, 0.95), "meltdown": (meltdown, 0.8), "reclaim": (reclaim, 0.4),
    "home": (home, 0.7), "hurt": (hurt, 0.75), "heartbeat": (heartbeat, 0.6), "kill": (kill, 0.85),
    "ally_kill": (ally_kill, 0.6), "ally_fall": (ally_fall, 0.65), "spree": (spree, 0.85), "doom": (doom, 0.85),
    "level_up": (level_up, 0.6), "cooled": (cooled, 0.25),
    "hover": (hover, 0.18), "click": (click, 0.45), "order": (order, 0.3), "deny": (deny, 0.4),
    "ready": (ready, 0.45), "place": (place, 0.7),
    "horn": (horn, 0.6), "toll": (toll, 0.8), "triumph": (triumph, 0.7), "alarm": (alarm, 0.65),
    "fall": (fall, 0.9), "victory": (victory, 0.85), "defeat": (defeat, 0.85),
    "ambience": (ambience, 0.7), "war": (war, 0.8),
}
LOOPS = ("ambience", "war")
# Heard all the time, so in several versions.
OFTEN = ("gun", "cannon", "rocket", "salvo", "beam", "hit", "blast", "barrage", "crash_small", "crash",
         "explosion", "explosion_big", "giant_step", "hurt",
         "kiln_shot", "barrow_shot", "shrike_shot", "paragon_shot", "tempest_shot", "toll_shot", "brood_shot",
         "kiln_hit", "barrow_hit", "shrike_hit", "paragon_hit", "tempest_hit", "toll_hit", "brood_hit")


def save(name, signal, peak):
    is_loop = name in LOOPS
    if not is_loop:
        # Cut what nobody hears any more, and end softly.
        loud = np.nonzero(np.abs(signal) > np.abs(signal).max() * 0.002)[0]
        signal = signal[: loud[-1] + 1]
        fade = min(len(signal), int(0.02 * RATE))
        signal[-fade:] *= np.linspace(1, 0, fade)
    signal = signal / np.abs(signal).max() * peak
    data = (signal * 32767).astype("<i2").tobytes()
    path = OUT / f"{name}.{'ogg' if is_loop else 'wav'}"
    codec = ["-c:a", "libvorbis", "-q:a", "3"] if is_loop else []
    command = ["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", *codec, "-bitexact", str(path)]
    subprocess.run(command, input=data, check=True)
    rms = np.sqrt(np.mean(signal**2))
    print(f"{name:15} {len(signal) / RATE:5.1f} s  level {20 * np.log10(rms):6.1f} dB  {path.stat().st_size // 1000} KB")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or SOUNDS:
        function, peak = SOUNDS[name]
        for version in range(1, 4 if name in OFTEN else 2):
            tune = (1.0, 0.94, 1.06)[version - 1]
            save(name if version == 1 else f"{name}_{version}", function(), peak)
