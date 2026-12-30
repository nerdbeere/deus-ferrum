"""Installs a build, offers it an update from this computer, and checks that it replaces itself.

python3 tools/update_test.py <deus-ferrum-macos.zip or deus-ferrum-windows.zip> [--restart]
"""

import functools
import http.server
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

archive = Path(sys.argv[1]).resolve()
restart = "--restart" in sys.argv
is_mac = "macos" in archive.name
work = Path(tempfile.mkdtemp())


def run(*command):
    subprocess.run([str(part) for part in command], check=True)


def unpack(source, target):
    target.mkdir(parents=True)
    if is_mac:
        run("/usr/bin/ditto", "-x", "-k", source, target)
        return next(target.glob("*.app"))
    run("tar.exe", "-xf", source, "-C", target)
    return target


def program(app):
    if is_mac:
        return next((app / "Contents/MacOS").iterdir())
    return next(path for path in app.glob("*.exe") if "console" not in path.name)


def marker(app):
    return app / "Contents/Resources/updated.txt" if is_mac else app / "updated.txt"


# The update is the same game, plus a file that shows that it is the new one.
served = work / "served"
served.mkdir()
new = unpack(archive, work / "new")
marker(new).write_text("new")
target = served / archive.name
if is_mac:
    run("codesign", "--force", "--deep", "--sign", "-", new)
    run("/usr/bin/ditto", "-c", "-k", "--keepParent", new, target)
else:
    run("tar.exe", "-a", "-cf", target, "-C", new, ".")

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=served)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
address = f"http://127.0.0.1:{server.server_port}"
run(sys.executable, Path(__file__).with_name("manifest.py"), "99.0.0", served, address)

# A space in the path, as many people have.
app = unpack(archive, work / "My Games")
command = [program(app), "--headless", "--", f"--update-from={address}/latest.json"]
if restart:
    command.append("--update-restart")
log = work / "game.log"
with log.open("w") as output:
    # Not through a pipe: the installer that the game starts would keep it open.
    parts = [str(part) for part in command]
    subprocess.run(parts, timeout=120, stdout=output, stderr=subprocess.STDOUT)
print(log.read_text(errors="replace")[-3000:])

start = time.time()
while not marker(app).exists():
    if time.time() - start > 60:
        sys.exit("The game did not replace itself.")
    time.sleep(0.2)
time.sleep(2)
leftovers = [path.name for path in [*app.parent.iterdir(), *app.iterdir()] if "previous" in path.name]
if leftovers:
    sys.exit(f"Left behind: {leftovers}")
if is_mac:
    run("codesign", "--verify", "--deep", "--strict", app)
if restart:
    name = program(app).name
    if is_mac:
        found = subprocess.run(["pgrep", "-f", str(program(app))], capture_output=True).returncode == 0
        subprocess.run(["pkill", "-f", str(program(app))])
    else:
        tasks = subprocess.run(["tasklist", "/FI", f"IMAGENAME eq {name}"], capture_output=True, text=True)
        found = name[:20] in tasks.stdout
        subprocess.run(["taskkill", "/F", "/IM", name], capture_output=True)
    if not found:
        sys.exit("The new version did not start.")
else:
    # The version that is installed now has to work.
    run(program(app), "--headless", "--quit-after", "30")
print("The update works.")
