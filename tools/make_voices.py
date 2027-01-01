"""Makes the voices of the saints: python3 tools/make_voices.py [kiln | kiln_fall | kiln_fall_1 ...]

Reads the lines from game/audio/saint_voice.gd, and those of the campaign (ford, night_core ...)
from game/campaign/campaign.gd. ElevenLabs speaks them, and the effects below
turn each speaker into a different machine. Needs numpy, ffmpeg with rubberband, and the key in
ELEVENLABS_API_KEY. The clean recordings stay in build/voices: a line costs money only if its
text or its speaker is new. Names on the command line limit what is made.
"""

import hashlib
import json
import os
import re
import subprocess
import sys
import time as clock
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

import numpy as np

import make_sounds as sounds
from make_sounds import RATE, band, bell, drive, mix, noise, ring, room, time
from po import ROOT

MODEL = "eleven_v4"
CLEAN = ROOT / "build/voices"
OUT = ROOT / "game/audio/voices"
CAMPAIGN = ROOT / "game/campaign/voice"
# Loudness in LUFS, like the music of a match. Its slider starts much higher.
LEVEL = -18.5
# How a moment is spoken, whoever speaks. A saint adds its own manner.
MOODS = {
    "chosen": "", "begin": "", "kill": "", "rise": "",
    "ultimate": "[shouting]", "fall": "[dying]", "win": "[triumphant]", "lose": "[broken]",
    "story": "",
}


# ------------------------------------------------------------------ building blocks


def shift(signal, semitones, tempo=1.0):
    """Another pitch, and with it another size of the body that speaks."""
    effect = f"rubberband=pitch={2 ** (semitones / 12)}:tempo={tempo}"
    return ffmpeg(["-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-af", effect], signal)


def ffmpeg(arguments, signal=None):
    command = ["ffmpeg", "-loglevel", "error", *arguments, "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-"]
    data = None if signal is None else signal.astype("<f4").tobytes()
    return np.frombuffer(subprocess.run(command, input=data, stdout=subprocess.PIPE, check=True).stdout, "<f4").astype(float)


def even(signal):
    """With the same loudness for every effect that follows."""
    loud = np.abs(signal) > np.abs(signal).max() * 0.05
    return signal / np.sqrt(np.mean(signal[loud] ** 2)) * 0.2


def loudness(signal):
    """As the ear hears it, in LUFS."""
    command = ["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-af", "ebur128", "-f", "null", "-"]
    report = subprocess.run(command, input=signal.astype("<f4").tobytes(), stderr=subprocess.PIPE, check=True).stderr.decode()
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", report)[-1])


def envelope(signal, seconds=0.02):
    n = int(seconds * RATE)
    return np.sqrt(np.maximum(np.convolve(signal**2, np.ones(n) / n, "same"), 0))


def pipe(signal, milliseconds, feedback):
    """Speaks through a pipe of metal: an echo so short that it becomes a tone."""
    n = int(milliseconds * RATE / 1000)
    out = np.concatenate([signal, np.zeros(n * 12)])
    for at in range(n, len(out), n):
        part = out[at : at + n]
        part += feedback * out[at - n : at - n + len(part)]
    return out


def tremble(signal, frequency, depth):
    """Fast enough, this is the ring modulator of old robots."""
    return signal * (1 - depth + depth * np.sin(2 * np.pi * frequency * time_of(signal)))


def time_of(signal):
    return np.arange(len(signal)) / RATE


def saw(length, frequency):
    return 2 * ((np.arange(length) * frequency / RATE) % 1) - 1


def vocode(signal, carrier, width=5):
    """The carrier speaks: at each moment it gets the tone color of the voice."""
    size, hop = 1024, 256
    window = np.hanning(size + 1)[:-1]
    count = (len(signal) - size) // hop + 1
    at = np.arange(count)[:, None] * hop + np.arange(size)
    voice = np.abs(np.fft.rfft(signal[at] * window))
    tone = np.fft.rfft(carrier[at] * window)

    def smooth(values):
        total = np.cumsum(np.pad(values, ((0, 0), (width + 1, width)), mode="edge"), axis=1)
        return (total[:, 2 * width + 1 :] - total[:, : -2 * width - 1]) / (2 * width + 1)

    frames = np.fft.irfft(tone / (smooth(np.abs(tone)) + 1e-3) * smooth(voice)) * window
    out = np.zeros(len(signal))
    for i in range(count):
        out[i * hop : i * hop + size] += frames[i]
    return out / 1.5


def coarse(signal, hold):
    """Few samples per second, as from a broken loudspeaker."""
    return np.repeat(signal[::hold], hold)[: len(signal)]


# -------------------------------------------------------------------- the machines


def kiln(voice):
    """A blast furnace: deep, overdriven, with fire that roars behind every word."""
    deep = even(shift(voice, -4))
    body = pipe(tremble(deep, 46, 0.35), 5.4, 0.55)
    loud = envelope(deep, 0.06)
    fire = band(noise(len(deep) / RATE + 1), 70, 1100)[: len(deep)] * loud
    sub = band(shift(voice, -14), 0, 260)
    return room(drive(mix((body, 0, 1), (even(sub), 0, 0.6), (fire, 0, 0.7)), 3.2), 0.7, 0.14, 2600)


def shrike(voice):
    """A blade: thin and cold, half whisper, half steel that rings."""
    cold = band(even(shift(voice, -1)), 190, 9000)
    whisper = even(vocode(cold, noise(len(cold) / RATE + 1)[: len(cold)]))
    steel = pipe(tremble(cold, 172, 0.55), 1.45, 0.72)
    return room(mix((cold, 0, 0.45), (even(steel), 0, 0.75), (band(whisper, 900, 11000), 0, 0.7)), 0.5, 0.14, 7000)


def paragon(voice):
    """An organ with a mouth: the voice becomes a chord of D minor in a cathedral."""
    calm = even(shift(voice, -2))
    chord = sum(saw(len(calm), f * d) for f in (73.4, 110, 146.8, 174.6, 220) for d in (0.997, 1.003))
    breath = band(noise(len(calm) / RATE + 1)[: len(calm)], 3500, 12000)
    organ = even(vocode(calm, chord + breath * 1.6))
    return room(mix((calm, 0, 0.8), (organ, 0, 0.8)), 2.0, 0.17, 4200)


def barrow(voice):
    """A hopper full of dead machines: very deep and hollow, and its load rattles."""
    huge = even(shift(voice, -6, 0.94))
    hollow = pipe(tremble(huge, 23, 0.3), 9.5, 0.42)
    broken = band(coarse(huge, 9), 0, 5200)
    loud = envelope(huge, 0.05)
    scrap = np.zeros(len(huge) + RATE)
    for at in range(0, len(huge), int(0.09 * RATE)):
        at = min(at + sounds.random.integers(0, 3000), len(huge) - 1)
        f = sounds.random.uniform(500, 1900)
        plate = ring(0.2, [(f, 1, 0.025), (f * 1.47, 0.7, 0.02), (f * 2.13, 0.4, 0.012)])
        scrap[at : at + len(plate)] += plate * loud[at] * sounds.random.uniform(0.1, 0.55)
    return room(mix((even(hollow), 0, 0.85), (broken, 0, 0.6), (scrap, 0, 0.8)), 0.9, 0.12, 3200)


def tempest(voice):
    """A storm on a wire: the pitch jumps, sparks fly, and the line breaks for moments."""
    quick = even(shift(voice, 2, 1.06))
    # A new frequency about 14 times per second.
    step = RATE // 14
    jumps = np.repeat(sounds.random.choice([58, 87, 131, 196, 311], len(quick) // step + 1), step)[: len(quick)]
    electric = quick * np.sin(2 * np.pi * np.cumsum(jumps) / RATE)
    loud = envelope(quick, 0.03)
    dense = band(noise(len(quick) / RATE + 1)[: len(quick)], 1800, 12000)
    sparks = dense * loud * (sounds.random.random(len(quick) // 180 + 1) > 0.72).repeat(180)[: len(quick)]
    gate = np.where(sounds.random.random(len(quick) // 900 + 1) > 0.93, 0.15, 1.0).repeat(900)[: len(quick)]
    gate = np.convolve(gate, np.ones(90) / 90, "same")
    return room(drive(mix((quick, 0, 0.9), (electric, 0, 0.8), (sparks, 0, 0.6)), 1.6)[: len(quick)] * gate, 0.5, 0.12, 8000)


def toll(voice):
    """A bell that speaks: always the same low note, and every word rings on in bronze."""
    slow = even(shift(voice, -3, 1.22))
    note = sum(saw(len(slow), 98 * r) * a for r, a in ((0.5, 1), (1, 1), (1.19, 0.5), (1.5, 0.4), (2.74, 0.25)))
    breath = band(noise(len(slow) / RATE + 1)[: len(slow)], 3500, 11000)
    bronze = even(vocode(slow, note + breath))
    tail = bell(1.3, 196, 0.35)
    n = len(slow) + len(tail)
    ringing = even(np.fft.irfft(np.fft.rfft(slow, n) * np.fft.rfft(tail, n), n))
    return room(mix((slow, 0, 0.6), (bronze, 0, 0.8), (ringing, 0, 0.32)), 1.1, 0.14, 3000)


def brood(voice):
    """A mother and her swarm: small voices repeat every word a moment later, with wings."""
    mother = even(shift(voice, -2))
    parts = [(pipe(mother, 3.1, 0.35), 0, 0.9)]
    for semitones, delay, wings, loudness in ((5, 0.021, 34, 0.34), (10, 0.038, 47, 0.3), (15, 0.055, 61, 0.24)):
        parts.append((tremble(even(shift(voice, semitones)), wings, 0.6), delay, loudness))
    hum = sum(saw(len(mother), f) for f in (147, 151.5, 219)) * envelope(mother, 0.12)
    return room(mix(*parts, (band(hum, 200, 2600), 0, 0.22)), 0.7, 0.15, 5000)


def child(voice, semitones, size):
    """A small engine: a bright voice in a chest of thin sheet metal."""
    small = even(shift(voice, semitones, 1.02))
    tin = pipe(tremble(small, 64, 0.22), size, 0.38)
    return room(mix((small, 0, 0.75), (even(tin), 0, 0.5)), 0.4, 0.1, 6500)


def oda(voice):
    return child(voice, 4, 1.1)


def bram(voice):
    return child(voice, 0, 3.4)


def ilse(voice):
    return child(voice, 3, 1.8)


def narrator(voice):
    """No machine: the narrator stands outside the world."""
    return even(voice)


SAINTS = {
    # name: (voice at ElevenLabs, manner, machine)
    "kiln": ("pNInz6obpgDQGcFmaJgB", "[commanding] [deep voice]", kiln),
    "shrike": ("pFZP5JQG7iQjIQuC4Bku", "[cold] [quietly]", shrike),
    "paragon": ("onwK4e9ZLuTAKqWW03F9", "[courteous] [calm]", paragon),
    "barrow": ("wAGzRVkxKEs8La0lmdrE", "[gentle] [slow]", barrow),
    "tempest": ("FGY2WhTYpPnrIDTdsKH5", "[frantic] [fast]", tempest),
    "toll": ("DCOSBwCoQcrLth8OVv5v", "[solemn] [slow]", toll),
    "brood": ("w2CTE3MYza6FgBnETYNT", "[motherly] [fierce]", brood),
    # The children of the campaign.
    "oda": ("cgSgspJ2msm6clMCkdW9", "[excited] [young]", oda),
    "bram": ("TX3LPaxmHKxFdv7VOQHJ", "[serious] [young]", bram),
    "ilse": ("EXAVITQu4vr4xnSDxMaL", "[worried] [young]", ilse),
    # The same as in the opening.
    "narrator": ("3YzGaTGef0x5PLEK9yGq", "[deep voice] [commanding]", narrator),
}


# ----------------------------------------------------------------------- recordings


def lines():
    """Name of the recording, the saint, the moment and the text of every line."""
    source = (ROOT / "game/audio/saint_voice.gd").read_text(encoding="utf-8")
    source = re.search(r"^const LINES := \{\n(.*?)^\}", source, flags=re.M | re.S)[1]
    for constant, part in re.findall(r"^\tGameSim\.(\w+): \{\n(.*?)^\t\}", source, flags=re.M | re.S):
        for moment, texts in re.findall(r'"(\w+)": (\[.*\]),', part):
            for number, text in enumerate(json.loads(texts), 1):
                yield f"{constant.lower()}_{moment}_{number}", constant.lower(), moment, text
    source = (ROOT / "game/campaign/campaign.gd").read_text(encoding="utf-8")
    shared = re.findall(r'"(\w+)"', re.search(r"^const SHARED: .*? = \[\n(.*?)^\]", source, flags=re.M | re.S)[1])
    source = re.search(r"^const LINES := \{\n(.*?)^\}", source, flags=re.M | re.S)[1]
    for name, speaker, text in re.findall(r'^\t"(\w+)": \["(\w+)", "(.*)"\],', source, flags=re.M):
        yield name, speaker, "story", text
        for other in ("oda", "bram", "ilse"):
            if name in shared and other != speaker:
                yield f"{name}_{other}", other, "story", text


def spoken(saint, moment, text):
    """The text with directions for the speaker."""
    if saint == "tempest":
        text = text.replace(", ", "— ")
    return " ".join(f"{SAINTS[saint][1]} {MOODS[moment]} {text}".split())


def record(saint, moment, text):
    """The clean voice, from the disk if it is there."""
    voice = SAINTS[saint][0]
    body = {"text": spoken(saint, moment, text), "model_id": MODEL, "seed": 7, "voice_settings": {"stability": 0.5}}
    path = CLEAN / f"{hashlib.sha256(json.dumps([voice, body]).encode()).hexdigest()[:16]}.mp3"
    if not path.exists():
        request = urllib.request.Request(
            f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_192",
            json.dumps(body).encode(),
            {"xi-api-key": os.environ["ELEVENLABS_API_KEY"], "content-type": "application/json"},
        )
        while True:
            try:
                data = urllib.request.urlopen(request, timeout=120).read()
                break
            except urllib.error.HTTPError as error:
                # Too many at once.
                if error.code != 429:
                    raise SystemExit(f"{text}: {error} {error.read().decode()}")
                clock.sleep(2)
        path.write_bytes(data)
    return path


def make(name, saint, moment, path):
    # The same noise in every run.
    sounds.random = np.random.default_rng(7)
    voice = ffmpeg(["-i", str(path)])
    heard = np.nonzero(np.abs(voice) > np.abs(voice).max() * 0.02)[0]
    voice = voice[max(heard[0] - 800, 0) : heard[-1] + 4000]
    voice = np.pad(voice, (0, max(0, 4096 - len(voice))))
    signal = SAINTS[saint][2](voice)

    end = np.nonzero(np.abs(signal) > np.abs(signal).max() * 0.006)[0][-1] + 1
    signal = signal[:end]
    fade = min(end, int(0.08 * RATE))
    signal[-fade:] *= np.linspace(1, 0, fade)
    signal *= 10 ** ((LEVEL - loudness(signal)) / 20)
    # Rounds off the few peaks that would be too loud.
    signal = np.where(np.abs(signal) > 0.6, np.sign(signal) * (0.6 + 0.35 * np.tanh((np.abs(signal) - 0.6) / 0.35)), signal)
    target = (CAMPAIGN if moment == "story" else OUT) / f"{name}.ogg"
    command = ["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
               "-c:a", "libvorbis", "-q:a", "3", "-bitexact", str(target)]
    subprocess.run(command, input=signal.astype("<f4").tobytes(), check=True)
    print(f"{name:20} {len(signal) / RATE:4.1f} s  {target.stat().st_size // 1000} KB")


if __name__ == "__main__":
    wanted = sys.argv[1:]
    todo = [line for line in lines() if not wanted or any(line[0] == name or line[0].startswith(name + "_") for name in wanted)]
    if not todo:
        sys.exit("No line has this name.")
    CLEAN.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    CAMPAIGN.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(4) as pool:
        clean = list(pool.map(lambda line: record(*line[1:]), todo))
    for (name, saint, moment, _), path in zip(todo, clean):
        make(name, saint, moment, path)
