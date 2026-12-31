class_name Updater
extends Node
## Looks for a new release on GitHub, downloads it in the background, and replaces the
## game with it once the game is closed. Does nothing when started from the editor.

signal changed

enum State { IDLE, DOWNLOADING, READY, FAILED }

const MANIFEST := "https://github.com/nerdbeere/deus-ferrum/releases/latest/download/latest.json"
const FOLDER := "user://update"
## The version that was installed last. If it is still not here at the next start, something
## is wrong with this computer, and the player may play without it.
const TRIED := "user://update_tried.txt"
## A download without a new byte for this many seconds has failed.
const PATIENCE := 20.0

## Waits for the game to end, swaps the app and starts it again if wanted.
## Arguments: process, installed app, new app, "restart" or "stay".
const INSTALL_MAC := """
exec > /dev/null 2>&1 < /dev/null
while kill -0 "$1" 2> /dev/null; do sleep 0.2; done
old="$2.previous"
rm -rf "$old"
mv "$2" "$old" || exit 1
if mv "$3" "$2"; then rm -rf "$old"; else rm -rf "$2"; mv "$old" "$2"; fi
if [ "$4" = restart ]; then open -n "$2"; fi
"""

## The same for Windows, where the app is a folder: all files are swapped, or none.
const INSTALL_WINDOWS := """
param([int]$game, [string]$folder, [string]$new, [string]$then, [string]$exe)
Wait-Process -Id $game -ErrorAction SilentlyContinue
$ErrorActionPreference = 'Stop'
$files = Get-ChildItem -LiteralPath $new -File
$moved = @()
try {
	foreach ($file in $files) {
		$target = Join-Path $folder $file.Name
		if (Test-Path -LiteralPath $target) {
			Move-Item -LiteralPath $target -Destination "$target.previous" -Force
			$moved += $target
		}
	}
	foreach ($file in $files) { Copy-Item -LiteralPath $file.FullName -Destination $folder -Force }
	foreach ($target in $moved) { Remove-Item -LiteralPath "$target.previous" -Force }
} catch {
	foreach ($target in $moved) { Move-Item -LiteralPath "$target.previous" -Destination $target -Force }
}
if ($then -eq 'restart') { Start-Process -FilePath (Join-Path $folder $exe) -WorkingDirectory $folder }
"""

var state := State.IDLE
## The version on offer.
var version := ""
## Why it failed, or what the player has to do.
var problem := ""

var _request: HTTPRequest
var _size := 0
var _bytes := 0
var _silence := 0.0
var _was_tried := false
## The unpacked new app: the bundle on macOS, a folder on Windows.
var _new_app := ""


static func current_version() -> String:
	return ProjectSettings.get_setting("application/config/version")


func _ready() -> void:
	var address := MANIFEST
	var installs_at_once := false
	for argument in OS.get_cmdline_user_args():
		# For tests/update_test.py.
		if argument.begins_with("--update-from="):
			address = argument.trim_prefix("--update-from=")
			installs_at_once = true
	if not OS.has_feature("template") or _platform().is_empty():
		return
	await _update(address)
	if installs_at_once:
		install("--update-restart" in OS.get_cmdline_user_args())


## Without a click on the button, the update is installed when the game is closed.
func _exit_tree() -> void:
	if state == State.READY:
		_start_installer(false)


## Matches need the new version, so nobody starts one until it is there.
func blocks_playing() -> bool:
	return state in [State.DOWNLOADING, State.READY] and not _was_tried


func _process(delta: float) -> void:
	if state != State.DOWNLOADING or not _request:
		return
	var bytes := _request.get_downloaded_bytes()
	_silence = _silence + delta if bytes == _bytes else 0.0
	_bytes = bytes
	if _silence > PATIENCE:
		_silence = 0.0
		_request.cancel_request()
		_request.request_completed.emit(HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray())


func progress() -> float:
	return float(_request.get_downloaded_bytes()) / _size if _request and _size > 0 else 0.0


## Close the game and replace it.
func install(restart: bool) -> void:
	if state == State.READY:
		_start_installer(restart)
		state = State.IDLE
	get_tree().quit()


static func _platform() -> String:
	match OS.get_name():
		"macOS":
			return "macos"
		"Windows":
			return "windows"
	return ""


## Is `a` a later version than `b`? Both look like 1.2.3.
static func is_newer(a: String, b: String) -> bool:
	var left := a.split(".")
	var right := b.split(".")
	for i in 3:
		var l := left[i].to_int() if i < left.size() else 0
		var r := right[i].to_int() if i < right.size() else 0
		if l != r:
			return l > r
	return false


func _update(address: String) -> void:
	_remove(FOLDER)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var answer := await _download(address, "")
	# Without a network there is just no update.
	if answer.is_empty():
		return
	var manifest: Variant = JSON.parse_string(answer.get_string_from_utf8())
	if manifest is not Dictionary or not manifest.get("files", {}).has(_platform()):
		return
	version = manifest.version
	if not is_newer(version, current_version()):
		return
	_was_tried = FileAccess.get_file_as_string(TRIED) == version if FileAccess.file_exists(TRIED) else false
	if not _can_replace_app():
		_fail(tr("Version %s is out. Move the game to your Applications folder, then it updates itself.") % version)
		return
	var file: Dictionary = manifest.files[_platform()]
	_size = int(file.size)
	state = State.DOWNLOADING
	changed.emit()
	var path := FOLDER.path_join("new.zip")
	await _download(file.url, path)
	if FileAccess.get_sha256(path) != file.sha256:
		_fail(tr("The download of version %s failed. The next start tries again.") % version)
		return
	# Unpacking takes a moment, so not on the main thread.
	var task := WorkerThreadPool.add_task(_unpack.bind(ProjectSettings.globalize_path(path)))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if _new_app.is_empty():
		_fail(tr("Version %s could not be unpacked.") % version)
		return
	state = State.READY
	changed.emit()


func _fail(reason: String) -> void:
	state = State.FAILED
	problem = reason
	changed.emit()


## Returns the content, or writes it to a file if there is a path.
func _download(address: String, path: String) -> PackedByteArray:
	_request = HTTPRequest.new()
	_request.use_threads = true
	_request.download_file = path
	add_child(_request)
	var content: PackedByteArray
	if _request.request(address) == OK:
		var result: Array = await _request.request_completed
		if result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200:
			content = result[3]
	_request.queue_free()
	_request = null
	return content


## The bundle on macOS, the folder of the program on Windows.
static func _app() -> String:
	var folder := OS.get_executable_path().get_base_dir()
	return folder.get_base_dir().get_base_dir() if OS.get_name() == "macOS" else folder


static func _can_replace_app() -> bool:
	var app := _app()
	# Until it is moved, macOS runs a downloaded app from a read-only copy.
	if "/AppTranslocation/" in app:
		return false
	var probe := (app.get_base_dir() if OS.get_name() == "macOS" else app).path_join(".update-probe")
	var file := FileAccess.open(probe, FileAccess.WRITE)
	if not file:
		return false
	file.close()
	DirAccess.remove_absolute(probe)
	return true


func _unpack(archive: String) -> void:
	var folder := archive.get_base_dir().path_join("new")
	DirAccess.make_dir_recursive_absolute(folder)
	if OS.get_name() == "macOS":
		# Unlike other tools, it keeps the signature.
		if OS.execute("/usr/bin/ditto", ["-x", "-k", archive, folder]) != 0:
			return
		for name in DirAccess.get_directories_at(folder):
			if name.ends_with(".app"):
				_new_app = folder.path_join(name)
	elif OS.execute("tar.exe", ["-xf", archive, "-C", folder]) == 0:
		_new_app = folder


func _start_installer(restart: bool) -> void:
	var then := "restart" if restart else "stay"
	var tried := FileAccess.open(TRIED, FileAccess.WRITE)
	tried.store_string(version)
	tried.close()
	var process := str(OS.get_process_id())
	if OS.get_name() == "macOS":
		OS.create_process("/bin/sh", ["-c", INSTALL_MAC, "install", process, _app(), _new_app, then])
		return
	var script := ProjectSettings.globalize_path(FOLDER.path_join("install.ps1"))
	var file := FileAccess.open(script, FileAccess.WRITE)
	file.store_string(INSTALL_WINDOWS)
	file.close()
	OS.create_process("powershell.exe", [
		"-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", script,
		"-game", process, "-folder", _app(), "-new", _new_app, "-then", then,
		"-exe", OS.get_executable_path().get_file(),
	])


static func _remove(folder: String) -> void:
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		# A link inside of a bundle must not lead anywhere else.
		if not DirAccess.open(folder).is_link(name):
			_remove(folder.path_join(name))
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
