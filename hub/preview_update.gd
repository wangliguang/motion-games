extends Node

# 现有 Mac 入口把正式版运行程序链接到专用缓存目录，再用 exec 启动。
# 只在这个实例里检查。编辑器、正式包、测试和单独导出的游戏都不联网。
const APP_ID := "cn.wangliguang.motiongames.preview"
const PLAYER := "体感乐园"
const INTERVAL := 60.0
const LOCATE := """ObjC.import('AppKit')
ObjC.unwrap($.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier('%s').path)""" % APP_ID

var cache: String
var bundle := ""
var running_id := ""
var can_restart: Callable

static func is_preview(executable: String, home: String) -> bool:
	return home.is_absolute_path() and executable == home.path_join("Library/Caches").path_join(APP_ID).path_join(PLAYER)

static func attach(lobby: Node, ready_to_restart: Callable) -> void:
	if not OS.has_feature("macos") or DisplayServer.get_name() == "headless":
		return
	var executable := OS.get_executable_path()
	if not is_preview(executable, OS.get_environment("HOME")) or OS.get_cmdline_args().has("--quit-after"):
		return
	var updater := new()
	updater.cache = executable.get_base_dir()
	updater.can_restart = ready_to_restart
	lobby.add_child(updater)
	updater.watch()

func _manifest() -> Dictionary:
	var file := FileAccess.open(cache.path_join("current.json"), FileAccess.READ)
	var json := JSON.new()
	if not file or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var state: Dictionary = json.data
	const LENGTHS := {"id": 40, "version": 8, "sha256": 64}
	for key: String in LENGTHS:
		var value: Variant = state.get(key)
		if not value is String or value.begins_with("-") or value.length() != LENGTHS[key] or not value.is_valid_hex_number(false):
			return {}
	return state

func _verified(state: Dictionary, name: String) -> bool:
	var path := cache.path_join(name + ".pck")
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_buffer(4).get_string_from_ascii() == "GDPC" and FileAccess.get_sha256(path) == state.sha256

func watch() -> void:
	var initial := _manifest()
	if initial.is_empty() or not _verified(initial, PLAYER):
		return
	running_id = initial.id
	# current.json 会在下载完成时前进，不能据此判断运行中的版本。
	var record := FileAccess.open(cache.path_join("running.json"), FileAccess.WRITE)
	if record:
		record.store_string(JSON.stringify({"id": running_id, "pid": OS.get_process_id(), "version": initial.version}))
		record.close()
	while true:
		await get_tree().create_timer(INTERVAL).timeout
		if await try_update():
			get_tree().quit()
			return

func try_update() -> bool:
	var update := await check_update()
	if update.is_empty():
		return false
	while not can_restart.call():
		await get_tree().create_timer(1.0).timeout
	# 把文件校验放在空闲时做，避免在对局中读取整个包。
	if not _verified(update, update.id) or not await countdown():
		return false
	return relaunch(update)

# 用子进程的管道异步等待，不阻塞输入、音乐和渲染。退出游戏时不再安排检查或重启。
func _run(program: String, args: PackedStringArray) -> String:
	var job := OS.execute_with_pipe(program, args, false)
	if job.is_empty():
		return ""
	while OS.is_process_running(job.pid):
		await get_tree().create_timer(0.25).timeout
	if OS.get_process_exit_code(job.pid) != 0:
		return ""
	return job.stdio.get_line().strip_edges()

func check_update() -> Dictionary:
	if bundle.is_empty():
		var path := await _run("/usr/bin/osascript", ["-l", "JavaScript", "-e", LOCATE])
		if not path.is_absolute_path() or not path.ends_with(".app"):
			return {}
		bundle = path
	# 启动器 --check 只下载并校验，不切换正在使用的同名 PCK 链接。
	var launch := bundle.path_join("Contents/MacOS/launch")
	if not FileAccess.file_exists(launch) or (await _run(launch, ["--check"])).is_empty():
		bundle = ""
		return {}
	var state := _manifest()
	if state.is_empty() or state.id == running_id:
		return {}
	return state

func countdown() -> bool:
	var title := get_window().title
	for seconds in [3, 2, 1]:
		var notice := "%s · 新版已就绪，%d 秒后重启" % [title, seconds]
		get_window().title = notice
		await get_tree().create_timer(1.0).timeout
		if get_window().title != notice:
			return false
		get_window().title = title
		if not can_restart.call():
			return false
	return true

func relaunch(update: Dictionary) -> bool:
	if not can_restart.call() or update.is_empty() or update != _manifest():
		return false
	if update.id == running_id or not _verified(update, update.id):
		return false
	return _open_app()

func _open_app() -> bool:
	# 先让 Launch Services 接受打开新实例的请求。若打开失败，旧窗口继续运行。
	return OS.execute("/usr/bin/open", ["-n", bundle]) == 0
