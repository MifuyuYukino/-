class_name Diary
extends RefCounted
## 她在小屋里写的日记。宿主可以随时写一条进来（{"type":"diary",...}），
## 游戏自己记在 user://diary.jsonl，右栏「日记」页会把它和宿主给的 life.diary 合并显示。

const PATH := "user://diary.jsonl"
const MAX_KEEP := 400

static var _rows: Array = []
static var _loaded := false


static func load_rows() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var row = JSON.parse_string(line)
		if row is Dictionary and str(row.get("text", "")).strip_edges() != "":
			_rows.append(row)
	file.close()


## 写一条日记。day 留空就用今天（按宿主时钟）。
static func add(actor: String, text: String, day := "") -> Dictionary:
	load_rows()
	var body := text.strip_edges().left(1200)
	if body.is_empty():
		return {}
	var when := day.strip_edges()
	if when.is_empty():
		when = Time.get_date_string_from_unix_time(int(SharedFeed.now_ms() / 1000.0) + 8 * 3600)
	var row := {"actor": actor, "day": when, "text": body, "at": int(SharedFeed.now_ms())}
	_rows.append(row)
	while _rows.size() > MAX_KEEP:
		_rows.pop_front()
	_save()
	return row


static func entries(actor: String) -> Array:
	load_rows()
	return _rows.filter(func(r): return str(r.get("actor", "")) == actor)


static func _save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return
	for row in _rows:
		file.store_line(JSON.stringify(row))
	file.close()
