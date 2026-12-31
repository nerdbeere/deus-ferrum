"""Pictures and films for the website: python3 tools/media.py [--film]

Leaves them in `build/media`. They are taken again only when something changed that is seen
in them, or with `--film`; otherwise those that are already published stay. So do they if
filming fails, because old films are no reason to hold back a release. This needs
Godot (or its path in GODOT), ffmpeg, cwebp and about 2 GB of free space. Small windows
show up for some minutes.
"""

import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DONE = ROOT / "build/media"
# Becomes the one above once everything worked out.
OUT = ROOT / "build/media-new"
RAW = ROOT / "build/raw"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
FPS = 60
# What is seen in the films. Numbers of the simulation change all the time, but hardly look
# different, and every film stays in the history of the website for good.
SEEN = [
    "game/effect_meshes.gd", "game/low_poly.gd", "game/world_view.gd", "game/match.tscn",
    "rust/godot/src/patterns.rs", "rust/godot/src/scenery.rs", "rust/godot/src/terrain.rs", "rust/sim/src/maps.rs",
    "game/shaders", "game/units", "game/world", "game/hud/skill_button.gd", "tools/film.gd", "tools/cinema.gd", "tools/make_intro_pictures.gd",
]
# Parts of the trailer in which the narrator speaks.
STORY = 5


def stamp():
    total = hashlib.sha256()
    for place in SEEN:
        path = ROOT / place
        files = sorted(path.rglob("*")) if path.is_dir() else [path]
        for file in files:
            if file.is_file() and file.suffix not in (".uid", ".import"):
                total.update(file.relative_to(ROOT).as_posix().encode() + b"\0" + file.read_bytes())
    return total.hexdigest()


def current():
    file = DONE / "stamp"
    return file.read_text() if file.exists() else ""


def fetch_published():
    """Take over what the website already has. Returns whether it has anything."""
    archive = subprocess.run(["git", "archive", "origin/gh-pages", "media"], cwd=str(ROOT), capture_output=True)
    if archive.returncode != 0:
        return False
    shutil.rmtree(str(DONE), ignore_errors=True)
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as tar:
        tar.extractall(str(ROOT / "build"))
    return True


def run(*words, **more):
    subprocess.run([str(word) for word in words], cwd=str(ROOT), check=True, **more)


def ffmpeg(*words):
    run("ffmpeg", "-v", "error", "-y", *words)


def godot(*words, movie=None):
    """Godot reports leaks at the end, so only a missing result counts as a failure."""
    options = ["--path", ".", "--windowed", "--resolution", "640x360"]
    options += ["--fixed-fps", FPS, "--write-movie", movie] if movie else ["--audio-driver", "Dummy"]
    command = [str(word) for word in [GODOT, *options, "--script", "tools/film.gd", "tools/cinema.gd", "tools/make_intro_pictures.gd", "--", *words]]
    subprocess.run(command, cwd=str(ROOT), capture_output=True, timeout=300)


def film(*words):
    """Film something. Returns the movie and its good parts: where each starts and after how long
    it may start again, in seconds."""
    name = words[-1]
    print(f"  {name}")
    movie, notes = RAW / f"{name}.avi", RAW / f"{name}.json"
    for _ in range(3):
        try:
            godot(*words, notes, movie=movie)
        except subprocess.TimeoutExpired:
            pass
        if notes.exists():
            takes = json.loads(notes.read_text())
            return movie, {take["name"]: (take["first"] / FPS, take.get("round")) for take in takes}
    sys.exit(f"The film of {name} did not work out.")


def start_of(filmed, take="all"):
    return filmed[1][take][0]


def loop(name, source, size, rate, length, fade=1.0):
    """A film without sound that starts again without a cut: its end fades into its start.
    `source` has to be longer than `length` by `fade` seconds, and what moves in it has to be back
    where it was after `length`. Otherwise everything is there twice for a moment."""
    target = OUT / f"films/{name}.mp4"
    graph = (f"[0:v]fps={FPS},scale={size}:flags=lanczos,setsar=1,split[a][b];"
             f"[a]trim={fade}:{length + fade},setpts=PTS-STARTPTS[main];"
             f"[b]trim=0:{fade},setpts=PTS-STARTPTS[start];"
             f"[main][start]xfade=duration={fade}:offset={length - fade}[v]")
    ffmpeg(*source, "-filter_complex", graph, "-map", "[v]", "-an", "-t", length, "-c:v", "libx264",
           "-preset", "veryslow", "-crf", "24", "-maxrate", rate, "-bufsize", "6M", "-pix_fmt", "yuv420p",
           "-movflags", "+faststart", target)
    poster(name)


def poster(name, at=0.0):
    ffmpeg("-ss", at, "-i", OUT / f"films/{name}.mp4", "-frames:v", "1", RAW / f"poster_{name}.png")
    run("cwebp", "-quiet", "-q", "78", RAW / f"poster_{name}.png", "-o", OUT / f"films/{name}.webp")


def still(name, movie, at, size):
    """A picture from a film, for places where nothing moves."""
    ffmpeg("-ss", at, "-i", movie, "-frames:v", "1", "-vf", f"scale={size}:flags=lanczos", RAW / f"still_{name}.png")
    run("cwebp", "-quiet", "-q", "82", RAW / f"still_{name}.png", "-o", OUT / f"stills/{name}.webp")


def godot_scenes():
    """The staged scenes, picture by picture."""
    command = [GODOT, "--path", ".", "--windowed", "--resolution", "640x360", "--audio-driver", "Dummy", "--fixed-fps", FPS,
               "--script", "tools/cinema.gd", "--", RAW / "cinema"]
    subprocess.run([str(word) for word in command], cwd=str(ROOT), capture_output=True, timeout=600)
    if len(list((RAW / "cinema").glob("*/0100.jpg"))) < 13:
        sys.exit("Not all staged scenes worked out.")


def staged(name):
    """Pictures of `tools/cinema.gd`, as an input."""
    return ["-framerate", FPS, "-i", RAW / f"cinema/{name}/%04d.jpg"]


def names_of_saints():
    """In the order of the game."""
    text = (ROOT / "game/units/commanders.gd").read_text()
    return re.findall(r'^\t\t"name": "(\w+)",', text, flags=re.M)


def cut_trailer(parts):
    """`parts` are inputs with a start, a length and a card, or `None`. The narrator and the
    first music are those of the opening of the game, so the first five parts keep its times."""
    scenes = []
    for i, (source, start, length, card) in enumerate(parts):
        inputs = ["-ss", start, *source] + (["-loop", "1", "-t", length, "-i", RAW / f"{card}.png"] if card else [])
        # Dark for a moment between the lines of the story; hard cuts in the war.
        fade = 0.4 if i < STORY else 0.08
        graph = f"[0:v]fps={FPS},scale=1920:1080:flags=lanczos,setsar=1,trim=0:{length},setpts=PTS-STARTPTS,fade=in:d={fade},fade=out:st={length - fade}:d={fade}[v0];"
        graph += (f"[1:v]scale=1920:1080,format=rgba,fade=in:st=0.15:d=0.3:alpha=1,fade=out:st={length - 0.4}:d=0.35:alpha=1[c];"
                  "[v0][c]overlay=shortest=1[v]") if card else "[v0]null[v]"
        target = RAW / f"scene_{i:02}.mp4"
        ffmpeg(*inputs, "-filter_complex", graph, "-map", "[v]", "-t", length, "-r", FPS,
               "-c:v", "libx264", "-preset", "fast", "-crf", "14", "-pix_fmt", "yuv420p", target)
        scenes.append(target)
    (RAW / "scenes.txt").write_text("".join(f"file '{scene}'\n" for scene in scenes))
    length = sum(part[2] for part in parts)
    war = sum(part[2] for part in parts[:STORY])
    audio = ROOT / "game/audio"
    graph = (f"[1:a]volume=1.0,adelay=0:all=1[voice];"
             f"[2:a]atrim=0:{war + 1.5},afade=out:st={war}:d=1.5,volume=0.8[calm];"
             f"[3:a]atrim=0:{length - war},afade=in:d=0.3,afade=out:st={length - war - 3}:d=3,adelay={int(war * 1000)}:all=1,volume=0.9[war];"
             "[voice][calm][war]amix=inputs=3:duration=longest:normalize=0,alimiter=limit=0.9[a]")
    ffmpeg("-f", "concat", "-safe", "0", "-i", RAW / "scenes.txt", "-i", audio / "intro.ogg", "-i", audio / "overture.ogg",
           "-stream_loop", "-1", "-i", audio / "battle.ogg", "-filter_complex", graph, "-map", "0:v", "-map", "[a]", "-t", length,
           "-c:v", "libx264", "-preset", "veryslow", "-crf", "27", "-maxrate", "3000k", "-bufsize", "6M", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "128k", "-ar", "48000", "-movflags", "+faststart", OUT / "films/trailer.mp4")


def film_everything():
    shutil.rmtree(str(OUT), ignore_errors=True)
    shutil.rmtree(str(RAW), ignore_errors=True)
    for folder in [RAW, OUT / "units", OUT / "films", OUT / "icons", OUT / "stills"]:
        folder.mkdir(parents=True)
    # Godot would import all this otherwise.
    (ROOT / "build/.gdignore").touch()
    run("cargo", "build", "--quiet", "--locked", "--manifest-path", "rust/Cargo.toml", "-p", "hb-godot")
    run(GODOT, "--headless", "--path", ".", "--import", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    print("Pictures of all units ...")
    godot("pictures", RAW)
    pictures = sorted(RAW.glob("*.png"))
    if not pictures:
        sys.exit("Godot took no pictures.")
    for picture in pictures:
        run("cwebp", "-quiet", "-q", "84", "-alpha_q", "90", picture, "-o", OUT / f"units/{picture.stem}.webp")
    godot("cards", RAW)
    for icon in RAW.glob("icon_*.png"):
        run("cwebp", "-quiet", "-q", "88", icon, "-o", OUT / f"icons/{icon.stem[5:]}.webp")

    print("Staged scenes ...")
    godot_scenes()
    print("Places in the game ...")
    with ThreadPoolExecutor(3) as pool:
        battle, core, sleeper, base, bastion = pool.map(film, ["battle", "core", "sleeper", "base", "bastion"])

    print("Loops ...")
    names = names_of_saints()
    with ThreadPoolExecutor(4) as pool:
        jobs = [pool.submit(loop, name.lower(), staged(name.lower()), "1280:720", "2600k", 6.4) for name in names]
        jobs.append(pool.submit(loop, "loop_march", staged("host"), "1920:1080", "4600k", 7.9))
        jobs.append(pool.submit(loop, "loop_battle", ["-ss", battle[1]["slide"][0], "-i", battle[0]], "1920:1080", "4500k", battle[1]["slide"][1]))
        for name, (movie, takes) in [("core", core), ("sleeper", sleeper), ("bastion", bastion)]:
            start, length = takes["all"]
            jobs.append(pool.submit(loop, f"loop_{name}", ["-ss", start, "-i", movie], "1280:720", "2600k", length))
        for job in jobs:
            job.result()

    print("Stills ...")
    still("battle", battle[0], start_of(battle, "dive") + 9.5, "1600:900")
    still("works", base[0], start_of(base) + 5.0, "1110:624")
    still("tower", bastion[0], start_of(bastion) + 3.0, "1110:624")
    still("sleeper", sleeper[0], start_of(sleeper) + 5.0, "1110:624")

    print("Trailer ...")
    parts = [(staged(name), 0, length, card) for name, length, card in
             [("god", 4.25, "card_1"), ("dead", 4.05, "card_2"), ("ember", 4.0, "card_3"), ("march", 3.95, "card_4"), ("rise", 4.05, "card_5")]]
    parts.append((["-i", battle[0]], start_of(battle, "dive"), 5.0, None))
    parts.append((["-i", battle[0]], start_of(battle, "dive") + 8.0, 3.6, None))
    parts.append((["-i", core[0]], start_of(core) + 1.0, 2.6, None))
    parts += [(staged(name.lower()), 1.9, 2.0, f"name_{name}") for name in names]
    parts.append((["-i", sleeper[0]], start_of(sleeper) + 1.0, 2.6, None))
    parts.append((staged("host"), 1.0, 3.6, None))
    parts.append((["-f", "lavfi", "-t", 5.0, "-i", f"color=0x0b0a0c:s=1920x1080:r={FPS}"], 0, 5.0, "card_end"))
    cut_trailer(parts)
    # Without text on it.
    ffmpeg("-i", RAW / "cinema/rise/0080.jpg", "-vf", "scale=1920:-1", RAW / "poster.png")
    run("cwebp", "-quiet", "-q", "80", RAW / "poster.png", "-o", OUT / "films/trailer.webp")
    (OUT / "films.json").write_text(json.dumps({name: {} for name in names}, indent=1))
    (OUT / "stamp").write_text(stamp())
    shutil.rmtree(str(DONE), ignore_errors=True)
    OUT.rename(DONE)
    shutil.rmtree(str(RAW))


def main():
    wanted = stamp()
    is_forced = "--film" in sys.argv
    if not is_forced and current() == wanted:
        return
    has_old = fetch_published() or bool(current())
    if not is_forced and current() == wanted:
        return
    try:
        missing = [tool for tool in [GODOT, "ffmpeg", "cwebp", "cargo"] if not shutil.which(str(tool))]
        if missing:
            sys.exit(f"Films need {', '.join(missing)}.")
        film_everything()
    except (SystemExit, subprocess.SubprocessError) as problem:
        if is_forced or not has_old:
            raise
        print(f"{problem} The website keeps its old films.")


if __name__ == "__main__":
    main()
