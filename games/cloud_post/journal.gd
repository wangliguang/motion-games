extends RefCounted
## 单独保存这封信，仅读取已知、有效的字段。不把装扮的选择计入听力。
var path := ""
var checkpoint := "hello"
var done := false
var blue := false
var birthday := true
var music := true
var patterns := false
var chinese := false
var result := ""
var retries := 0
var replays := 0
var runs := 0
var flight_time := 0.0
var flight_height := 540.0
var stars := 0
var direct := 0
var bunnies := 0
var error := OK
const FIELDS := ["done","blue","birthday","music","patterns","chinese","result","checkpoint",
	"retries","replays","runs","flight_time","flight_height","stars","direct","bunnies"]

func restore() -> void:
	if path.is_empty() or not FileAccess.file_exists(path): return
	var cfg := ConfigFile.new()
	error = cfg.load(path)
	if error != OK: return
	for field: String in FIELDS:
		var value: Variant = cfg.get_value("letter",field,get(field))
		if typeof(value) == typeof(get(field)): set(field,value)
	if checkpoint not in ["hello","mail","find","flight","open","pillow","stars","card","night"]:
		checkpoint = "hello"
	if not is_finite(flight_time) or flight_time < 0 or flight_time > 60:
		flight_time = 0
	flight_height = clampf(flight_height,247,814) if is_finite(flight_height) else 540.0
	stars = clampi(stars,0,7)
	direct = clampi(direct,0,stars)
	if result not in ["alone","replay","example","retry"]: result = ""

func save() -> void:
	if path.is_empty(): return
	var cfg := ConfigFile.new()
	for field: String in FIELDS: cfg.set_value("letter",field,get(field))
	error = cfg.save(path + ".new")
	if error == OK:
		error = DirAccess.rename_absolute(path + ".new",path)
