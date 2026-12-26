extends SceneTree

const Updater = preload("res://hub/preview_update.gd")
var failures := 0
var checks := 0
var idle := true

# Mac 打开应用这一步由替身记录，下载校验、启动器、时序和进程管道使用真实实现。
class TestUpdater extends Updater:
	var opens := 0
	var accept := false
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
	check(not Updater.is_preview(folder + "/正式版.app/Contents/MacOS/体感乐园", folder), "不影响正式包")
	check(not Updater.is_preview(folder + player, "/other"), "不影响其他用户")
	var updater := TestUpdater.new()
	updater.cache = folder.path_join("cache")
	updater.bundle = folder.path_join("体感乐园·云端试玩.app")
	updater.can_restart = func() -> bool: return idle
	root.add_child(updater)
	updater.watch()
	var running := updater.cache.path_join("running.json")
	check(updater.running_id == "a".repeat(40), "读取已启动的版本")
	check(JSON.parse_string(FileAccess.get_file_as_string(running)).pid == OS.get_process_id(), "记录实际运行进程")
	var update := await updater.check_update()
	check(update.get("id") == release and update.get("version") == "cccccccc", "原入口下载新版")
	check(JSON.parse_string(FileAccess.get_file_as_string(running)).id == updater.running_id, "下载不冒充启动成功")
	var title := root.title
	create_timer(0.25).timeout.connect(func() -> void: idle = false)
	check(not await updater.countdown() and root.title == title, "倒计时中开局会取消重启")
	check(not updater.relaunch(update) and updater.opens == 0, "对局中不重启")
	idle = true
	check(not updater.relaunch(update) and updater.opens == 1, "打开新窗口失败时保留当前进程")
	idle = false
	updater.accept = true
	create_timer(1.25).timeout.connect(func() -> void:
		check(updater.opens == 1 and root.title == title, "等待对局结束，不提前倒计时")
		idle = true)
	check(await updater.try_update() and updater.opens == 2 and root.title == title, "完整检查在回到首页后打开一次新版")
	updater.running_id = release
	check((await updater.check_update()).is_empty() and not updater.relaunch(update), "同版不重复重启")
	updater.running_id = "a".repeat(40)
	var pack := FileAccess.open(updater.cache.path_join(release + ".pck"), FileAccess.WRITE)
	pack.store_string("GDPC-corrupted")
	pack.close()
	check(not updater.relaunch(update) and updater.opens == 2, "运行前复核被破坏的包")
	check(DirAccess.rename_absolute(folder.path_join("repo"), folder.path_join("offline")) == OK, "模拟仓库离线")
	check((await updater.check_update()).is_empty(), "离线时不切换")
	var state := FileAccess.open(updater.cache.path_join("current.json"), FileAccess.WRITE)
	state.store_string('{"id": 7}')
	state.close()
	check(updater._manifest().is_empty() and not updater.relaunch(update), "异常清单不能重启")
	updater.free()
	print("PREVIEW CHECKS %d FAILED %d" % [checks, failures])
	quit(1 if failures else 0)
