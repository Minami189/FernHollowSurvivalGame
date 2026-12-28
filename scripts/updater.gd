extends Node

const REPO := "Minami189/FernHollowSurvivalGame"
const RELEASES := "https://github.com/"+REPO+"/releases"
const API := "https://api.github.com/repos/"+REPO+"/releases/latest"
const ZIP := "Fern-Hollow-Windows.zip"
const HELPER := "res://scripts/install_update.ps1"
const EXE := "Fern Hollow.exe"
enum {CLOSED, CHECKING, AVAILABLE, DOWNLOADING, VERIFIED, INSTALLING, DONE}
var state := CLOSED
var background := false
var current: String = ProjectSettings.get_setting("application/config/version","0.0")
var latest := ""
var status := ""
var url := ""
var digest := ""
var bytes := 0
var stage := ""
var request_node: HTTPRequest
var worker := -1
var started := 0

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--check-updater"):
		if not packaged() or FileAccess.get_file_as_string(HELPER).is_empty():
			push_error("Missing Windows update helper or version stamp")
		else:
			print("Windows updater ready ",current)

func packaged() -> bool:
	return OS.get_name()=="Windows" and not OS.has_feature("editor") and OS.get_executable_path().get_file()==EXE and current!="0.0"

func modal() -> bool:
	return state!=CLOSED and not background

func check_release(silent := false) -> void:
	background = silent
	if state in [CHECKING,AVAILABLE]:
		return
	state = CHECKING
	status = "Checking GitHub Releases…"
	latest = ""
	fetch(API)

func fetch(address: String) -> void:
	request_node = HTTPRequest.new()
	add_child(request_node)
	request_node.timeout = 300 if state==DOWNLOADING else 20
	request_node.accept_gzip = false
	request_node.body_size_limit = bytes if state==DOWNLOADING else 1048576
	if state==DOWNLOADING:
		request_node.download_file = stage.path_join("update.zip")
	request_node.request_completed.connect(completed)
	if request_node.request(address,["User-Agent: Fern-Hollow-Updater"])!=OK:
		finish("Unable to connect to GitHub.")

func read_release(data: Variant) -> bool:
	if not data is Dictionary or not data.get("tag_name") is String or not data.get("assets") is Array:
		return false
	var parts: PackedStringArray = data.tag_name.split("-")
	if parts.size()!=3 or parts[0]!="windows" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return false
	if parts[1].to_int()<1 or parts[2].to_int()<1 or data.get("draft",false) or data.get("prerelease",false):
		return false
	for asset in data.assets:
		if not asset is Dictionary or asset.get("name")!=ZIP or not asset.get("digest") is String:
			continue
		var sha: String = asset.digest.trim_prefix("sha256:")
		if not asset.digest.begins_with("sha256:") or sha.length()!=64 or not sha.is_valid_hex_number():
			continue
		url = RELEASES+"/download/"+data.tag_name+"/"+ZIP
		if asset.get("browser_download_url")!=url or typeof(asset.get("size")) not in [TYPE_INT,TYPE_FLOAT]:
			continue
		bytes = int(asset.size)
		if bytes<=0 or bytes>512*1024*1024:
			continue
		latest = parts[1]+"."+parts[2]
		digest = sha.to_lower()
		return true
	return false

func newer() -> bool:
	var a := latest.split(".")
	var b := current.split(".")
	return a[0].to_int()>b[0].to_int() or (a[0].to_int()==b[0].to_int() and a[1].to_int()>b[1].to_int())

func completed(result: int,response: int,_headers: PackedStringArray,body: PackedByteArray) -> void:
	request_node.queue_free()
	request_node = null
	if result!=HTTPRequest.RESULT_SUCCESS or response!=200:
		finish("GitHub limit reached. Try later." if response in [403,429] else "Download failed. Check your connection.")
	elif state==CHECKING:
		if not read_release(JSON.parse_string(body.get_string_from_utf8())):
			finish("No compatible Windows release found.")
		elif not packaged():
			finish("Use the packaged Windows game to install updates.")
		elif not newer():
			finish("You’re up to date.")
		else:
			state = AVAILABLE
			status = "Windows update available  •  %.1f MB"%(bytes/1048576.0)
	elif state==DOWNLOADING:
		var file := stage.path_join("update.zip")
		if FileAccess.get_sha256(file)!=digest:
			finish("Checksum mismatch. Update discarded.")
			return
		state = VERIFIED
		status = "Verified. Installing will close and reopen the game."

func download() -> void:
	if state!=AVAILABLE or not packaged():
		return
	stage = OS.get_executable_path().get_base_dir().path_join(".fern-"+Crypto.new().generate_random_bytes(8).hex_encode())
	if DirAccess.make_dir_absolute(stage)!=OK:
		stage = ""
		finish("Move the game to a writable folder and retry.")
		return
	state = DOWNLOADING
	fetch(url)

func install() -> void:
	if state!=VERIFIED or not packaged():
		return
	var script := FileAccess.get_file_as_string(HELPER)
	if script.is_empty():
		finish("Installer missing. Download from Releases.")
		return
	OS.set_environment("FERN_UPDATE_DIR",stage)
	OS.set_environment("FERN_GAME_PID",str(OS.get_process_id()))
	OS.set_environment("FERN_UPDATE_HASH",digest)
	var shell := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	worker = OS.create_process(shell,["-NoProfile","-NonInteractive","-WindowStyle","Hidden","-Command",script])
	for key in ["FERN_UPDATE_DIR","FERN_GAME_PID","FERN_UPDATE_HASH"]:
		OS.unset_environment(key)
	if worker<=0:
		finish("Could not start the installer.")
		return
	state = INSTALLING
	started = Time.get_ticks_msec()
	status = "Preparing files… Keep the game open."

func _process(_delta: float) -> void:
	if state==DOWNLOADING:
		status = "Downloading  •  %d%%"%int(100.0*request_node.get_downloaded_bytes()/bytes)
	elif state==INSTALLING:
		if not OS.is_process_running(worker):
			finish("Installation failed. Your game files are unchanged.")
		elif FileAccess.file_exists(stage.path_join("ready")):
			stage = ""
			get_tree().quit()
		elif Time.get_ticks_msec()-started>90000:
			OS.kill(worker)
			finish("Installer timed out. Please try again.")

func finish(note := "") -> void:
	if request_node:
		request_node.cancel_request()
		request_node.queue_free()
		request_node = null
	if stage!="":
		for name in ["update.zip","ready","error.txt",EXE,"Fern Hollow.pck","README.txt","NOTICES.txt"]:
			DirAccess.remove_absolute(stage.path_join(name))
		DirAccess.remove_absolute(stage)
		stage = ""
	state = CLOSED if background or note=="" else DONE
	background = false
	status = note
