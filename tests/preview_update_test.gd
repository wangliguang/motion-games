extends SceneTree

const Updater = preload("res://hub/preview_update.gd")
var failures := 0
var checks := 0

# 使用真实入口和隔离的 Git 仓库，仅替换 Mac 打开窗口这个动作。
class TestUpdater extends Updater:
	var requests := 0
	var opens := 0
	var accept := false
	var damage := false
	func check_update() -> Dictionary:
		requests += 1
		var update := await super.check_update()
		if damage and not update.is_empty():
			var pack := FileAccess.open(cache.path_join(update.id + ".pck"), FileAccess.WRITE)
			pack.store_string("GDPC-corrupted")
			pack.close()
		return update

	func _open_app() -> bool:
		opens += 1
		return accept

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	var release := args[1]
	var player := "/Library/Caches/cn.wangliguang.motiongames.preview/体感乐园"
	check(Updater.is_preview(folder + player, folder), "识别试玩缓存运行程序")
	check(not Updater.is_preview(folder + "/正式版.app/Contents/MacOS/广仔游戏屋", folder), "不影响正式包")
	check(not Updater.is_preview(folder + player, "/other"), "不影响其他用户")
	var updater := TestUpdater.new()
	updater.cache = folder.path_join("cache")
	updater.bundle = folder.path_join("广仔游戏屋·云端试玩.app")
	root.add_child(updater)
	var running := updater.cache.path_join("running.json")
	var initial: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(running))
	check(initial.id == "a".repeat(40) and initial.pid == OS.get_process_id(), "记录实际运行进程")
	Engine.time_scale = 120.0
	await create_timer(125.0).timeout
	Engine.time_scale = 1.0
	check(updater.requests == 0 and not updater.notice.visible, "空闲超过两分钟不自动检查")
	updater.request_restart()
	updater.request_restart()
	check(updater.busy and updater.notice.visible and updater.requests == 1, "检查期间显示状态且合并重复请求")
	while updater.busy:
		await process_frame
	check(updater._manifest().id == release and updater._manifest().version == "cccccccc", "原入口下载新版")
	check(JSON.parse_string(FileAccess.get_file_as_string(running)).id == initial.id, "下载不冒充启动成功")
	check(updater.opens == 1 and "无法打开" in updater.notice.text, "启动失败保留原进程并提示")
	updater.damage = true
	await updater.request_restart()
	check(updater.opens == 1 and "检查失败" in updater.notice.text, "重启前拒绝被破坏的包")
	updater.damage = false
	check(DirAccess.rename_absolute(folder.path_join("repo"), folder.path_join("offline")) == OK, "模拟仓库离线")
	var app := updater.bundle
	await updater.request_restart()
	check(updater.opens == 1 and not updater.busy, "断网保留当前游戏，可以再次手动检查")
	check(DirAccess.rename_absolute(folder.path_join("offline"), folder.path_join("repo")) == OK, "恢复网络")
	updater.bundle = app
	await updater.request_restart()
	check(updater.opens == 2 and updater.running_id == initial.id, "刚下载的新版尚未运行，重试仍能打开")
	updater.accept = true
	await updater.request_restart()
	check(updater.opens == 3 and updater.busy, "新版本通过校验后请求重启")
	updater.request_restart()
	check(updater.opens == 3 and updater.requests == 5, "等待退出时不重复重启")
	# 模拟启动器重新链接已校验的运行包，再创建新进程中的更新服务。
	var cache := updater.cache
	updater.free()
	var active := cache.path_join("体感乐园.pck")
	check(FileAccess.get_file_as_string(active) == "GDPC-old", "检查更新期间不替换正在运行的包")
	check(DirAccess.copy_absolute(cache.path_join(release + ".pck"), active) == OK, "切换运行包")
	updater = TestUpdater.new()
	updater.cache = cache
	updater.bundle = app
	updater.accept = true
	root.add_child(updater)
	check(updater.running_id == release, "以新进程启动时的清单为准")
	await updater.request_restart()
	check(updater.opens == 0 and not updater.busy and updater.notice.text == "已是最新版", "同版只提示，不退出")
	await updater.request_restart()
	check(updater.requests == 2 and updater.opens == 0, "再次检查同版仍不重启")
	var state := FileAccess.open(updater.cache.path_join("current.json"), FileAccess.WRITE)
	state.store_string('{"id": 7}')
	state.close()
	check(updater._manifest().is_empty(), "拒绝异常清单")
	updater.free()
	print("PREVIEW CHECKS %d FAILED %d" % [checks, failures])
	quit(1 if failures else 0)
