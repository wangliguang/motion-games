extends CanvasLayer

# 现有 Mac 入口把正式版运行程序链接到专用缓存目录，再用 exec 启动。
# 只在这个实例里检查。编辑器、正式包、测试和单独导出的游戏都不联网。
const APP_ID := "cn.wangliguang.motiongames.preview"
const PLAYER := "体感乐园"
const LOCATE := """ObjC.import('AppKit')
ObjC.unwrap($.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier('%s').path)""" % APP_ID

var cache: String
var bundle := ""
var running_id := ""
var busy := false
var notice := Label.new()
var hide_notice := Timer.new()

static func is_preview(executable: String, home: String) -> bool:
	return home.is_absolute_path() and executable == home.path_join("Library/Caches").path_join(APP_ID).path_join(PLAYER)

static func attach(lobby: Node, restart_requested: Signal) -> void:
	if not OS.has_feature("macos") or DisplayServer.get_name() == "headless":
		return
	var executable := OS.get_executable_path()
	if not is_preview(executable, OS.get_environment("HOME")) or OS.get_cmdline_args().has("--quit-after"):
		return
	var updater := new()
	updater.cache = executable.get_base_dir()
	lobby.add_child(updater)
	restart_requested.connect(updater.request_restart)

func _ready() -> void:
	layer = 99
	notice.hide()
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.add_theme_font_size_override("font_size", 22)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0c3152")
	style.set_corner_radius_all(16)
	style.set_content_margin_all(14)
	notice.add_theme_stylebox_override("normal", style)
	add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.offset_top = 18
	notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hide_notice.one_shot = true
	hide_notice.timeout.connect(notice.hide)
	add_child(hide_notice)
	_record_running_version()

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

func _record_running_version() -> void:
	var initial := _manifest()
	if initial.is_empty() or not _verified(initial, PLAYER):
		return
	# --check 会写入下载清单。只在启动时从与当前运行包相符的清单记录版本。
	running_id = initial.id
	var record := FileAccess.open(cache.path_join("running.json"), FileAccess.WRITE)
	if record:
		record.store_string(JSON.stringify({"id": initial.id, "pid": OS.get_process_id(), "version": initial.version}))
		record.close()

func request_restart() -> void:
	if busy:
		return
	busy = true
	hide_notice.stop()
	notice.text = "正在检查更新…"
	notice.show()
	var update := await check_update()
	if update.is_empty() or update != _manifest() or not _verified(update, update.id):
		notice.text = "更新检查失败，已保留当前游戏。请稍后重试"
	elif update.id == running_id or (running_id.is_empty() and _verified(update, PLAYER)):
		notice.text = "已是最新版"
	elif _open_app():
		return
	else:
		notice.text = "无法打开试玩应用，已保留当前游戏"
	busy = false
	hide_notice.start(4.0)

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
	return _manifest()

func _open_app() -> bool:
	# 新实例的打开请求被接受后，再正常退出当前游戏。
	if OS.execute("/usr/bin/open", ["-n", bundle]) != 0:
		return false
	get_tree().quit()
	return true
