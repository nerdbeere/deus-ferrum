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
FPS = 30
# What is seen in the films. Numbers of the simulation change all the time, but hardly look
# different, and every film stays in the history of the website for good.
SEEN = [
    "game/effect_meshes.gd", "game/low_poly.gd", "game/world_view.gd", "game/match.tscn",
    "rust/godot/src/patterns.rs", "rust/godot/src/scenery.rs", "rust/godot/src/terrain.rs", "rust/sim/src/maps.rs",
    "game/shaders", "game/units", "game/world", "game/hud/skill_button.gd", "tools/film.gd",
]
# Seconds of the trailer for each commander, from its ultimate.
MOMENT = 2.4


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
    command = [str(word) for word in [GODOT, *options, "--script", "tools/film.gd", "--", *words]]
    subprocess.run(command, cwd=str(ROOT), capture_output=True, timeout=300)


def film(*words):
    """Film something. Returns the movie and its good parts, in seconds."""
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
            return movie, [(take["name"], take["first"] / FPS, take["last"] / FPS) for take in takes]
    sys.exit(f"The film of {name} did not work out.")


def small(rate):
    """For the web: plays everywhere and starts before it is loaded."""
    return ["-c:v", "libx264", "-preset", "veryslow", "-crf", "27", "-maxrate", rate, "-bufsize", "4M",
            "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart"]


SHARP = ["-c:v", "libx264", "-preset", "fast", "-crf", "14", "-pix_fmt", "yuv420p", "-r", str(FPS),
         "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2"]


def cut_commander(name, movie, takes):
    """All abilities one after the other, and a note when each of them starts."""
    parts, starts, at = [], {}, 0.0
    for i, (slot, first, last) in enumerate(takes):
        length = last - first
        parts.append(
            f"[0:v]trim={first}:{last},setpts=PTS-STARTPTS,scale=960:540:flags=lanczos[v{i}];"
            f"[0:a]atrim={first}:{last},asetpts=PTS-STARTPTS,afade=in:d=0.1,afade=out:st={length - 0.2}:d=0.2[a{i}];"
        )
        starts[slot] = round(at, 2)
        at += length
    streams = "".join(f"[v{i}][a{i}]" for i in range(len(takes)))
    graph = "".join(parts) + f"{streams}concat=n={len(takes)}:v=1:a=1[v][a]"
    target = OUT / f"films/{name.lower()}.mp4"
    ffmpeg("-i", movie, "-filter_complex", graph, "-map", "[v]", "-map", "[a]", *small("1700k"), target)
    # The ultimate just after it was used makes the best picture.
    ffmpeg("-ss", starts["3"] + 2.0, "-i", target, "-frames:v", "1", RAW / "poster.png")
    run("cwebp", "-quiet", "-q", "72", RAW / "poster.png", "-o", OUT / f"films/{name.lower()}.webp")
    return {"starts": starts, "length": round(at, 2)}


def scene(name, length, source, card=None, volume=0.55, start=0.0):
    """One part of the trailer. `source` is the input, `card` a title that fades in."""
    inputs = [*source, *(["-loop", "1", "-t", length, "-i", RAW / f"{card}.png"] if card else [])]
    fades = f"fade=in:d=0.15,fade=out:st={length - 0.15}:d=0.15"
    graph = f"[0:v]scale=1280:720:flags=lanczos,setsar=1,fps={FPS},{fades}[v0];"
    if card:
        graph += (f"[1:v]scale=1280:720,format=rgba,fade=in:st={start}:d=0.4:alpha=1,"
                  f"fade=out:st={length - 0.4}:d=0.35:alpha=1[c];[v0][c]overlay=shortest=1[v];")
    else:
        graph += "[v0]null[v];"
    graph += f"[0:a]volume={volume},afade=in:d=0.15,afade=out:st={length - 0.2}:d=0.2[a]"
    target = RAW / f"scene_{name}.mp4"
    ffmpeg(*inputs, "-filter_complex", graph, "-map", "[v]", "-map", "[a]", "-t", length, *SHARP, target)
    return target


def dark(length):
    return ["-f", "lavfi", "-t", length, "-i", f"color=0x0b0a0c:s=1280x720:r={FPS}"]


def silent_card(name, length, card):
    """On black; the sound only has to be there for the cut."""
    target = RAW / f"scene_{name}.mp4"
    graph = (f"[2:v]scale=1280:720,format=rgba,fade=in:st=0.2:d=0.6:alpha=1,"
             f"fade=out:st={length - 0.6}:d=0.5:alpha=1[c];[0:v][c]overlay=shortest=1[v]")
    ffmpeg(*dark(length), "-f", "lavfi", "-t", length, "-i", "anullsrc=r=48000:cl=stereo",
           "-loop", "1", "-t", length, "-i", RAW / f"{card}.png",
           "-filter_complex", graph, "-map", "[v]", "-map", "1:a", "-t", length, *SHARP, target)
    return target


def cut_trailer(scenes):
    """Join all scenes and lay the music of the game under them."""
    (RAW / "scenes.txt").write_text("".join(f"file '{scene}'\n" for scene in scenes))
    joined = RAW / "joined.mp4"
    ffmpeg("-f", "concat", "-safe", "0", "-i", RAW / "scenes.txt", "-c", "copy", joined)
    length = float(subprocess.check_output(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(joined)]))
    graph = (f"[1:a]volume=0.9,afade=in:d=0.8,afade=out:st={length - 2.5}:d=2.5[m];"
             "[0:a][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.9[a]")
    ffmpeg("-i", joined, "-stream_loop", "-1", "-i", ROOT / "game/audio/battle.ogg", "-filter_complex", graph,
           "-map", "0:v", "-map", "[a]", *small("3000k"), OUT / "films/trailer.mp4")


def commanders():
    """Their names, and in which order the game lists them."""
    text = (ROOT / "game/units/commanders.gd").read_text()
    return re.findall(r'^\t\t"name": "(\w+)",', text, flags=re.M)


def film_commander(name):
    movie, takes = film("commander", name)
    notes = cut_commander(name, movie, takes)
    ultimate = next(first for slot, first, _ in takes if slot == "3")
    source = ["-ss", ultimate + 0.6, "-t", MOMENT, "-i", movie]
    moment = scene(name, MOMENT, source, f"name_{name}", start=0.0)
    movie.unlink()
    return notes, moment


def film_everything():
    shutil.rmtree(str(OUT), ignore_errors=True)
    shutil.rmtree(str(RAW), ignore_errors=True)
    for folder in [RAW, OUT / "units", OUT / "films", OUT / "icons"]:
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

    print("Scenes ...")
    movie, [(_, first, _)] = film("march")
    march = scene("march", 5.0, ["-ss", first + 0.5, "-t", 5.0, "-i", movie], "card_2", start=0.8)
    movie.unlink()
    movie, [(_, first, _)] = film("battle")
    wide = scene("wide", 5.5, ["-ss", first, "-t", 5.5, "-i", movie], "card_3", start=0.6)
    close = scene("close", 4.5, ["-ss", first + 7.0, "-t", 4.5, "-i", movie], "card_4", start=0.5)
    movie.unlink()

    print("Commanders ...")
    names = commanders()
    with ThreadPoolExecutor(3) as pool:
        results = list(pool.map(film_commander, names))
    films = {name: notes for name, (notes, _) in zip(names, results)}
    moments = [moment for _, moment in results]

    print("Trailer ...")
    first = silent_card("first", 3.0, "card_1")
    last = silent_card("last", 5.0, "card_end")
    cut_trailer([first, march, wide, close, *moments, last])
    ffmpeg("-ss", 10.5, "-i", OUT / "films/trailer.mp4", "-frames:v", "1", RAW / "poster.png")
    run("cwebp", "-quiet", "-q", "80", RAW / "poster.png", "-o", OUT / "films/trailer.webp")
    (OUT / "films.json").write_text(json.dumps(films, indent=1))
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


main()
