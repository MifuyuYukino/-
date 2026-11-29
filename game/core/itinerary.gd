class_name Itinerary
extends RefCounted
## 她的行程：一天里做了什么、收获了什么。按天存，右栏能看到，也能给宿主。

const DIR := "user://itinerary"

static var _cache := {}
static var _loaded := false


static func _path(day: String) -> String:
	return DIR.path_join(day + ".jsonl")


static func add(who: String, day: String, label: String, category: String, gain: Dictionary, extra := {}) -> void:
	if label.strip_edges().is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var row := {"at": int(SharedFeed.now_ms()), "day": day, "who": who, "label": label,
		"category": category, "gain": gain}
	row.merge(extra, true)
	var file := FileAccess.open(_path(day), FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(_path(day), FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(JSON.stringify(row))
	file.close()
	_loaded = false


static func day(day: String) -> Array:
	if not _loaded:
		_cache.clear()
		_loaded = true
	var rows: Array = _cache.get(day, [])
	if not rows.is_empty():
		return rows
	if not FileAccess.file_exists(_path(day)):
		return []
	var file := FileAccess.open(_path(day), FileAccess.READ)
	if file == null:
		return []
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var row = JSON.parse_string(line)
		if row is Dictionary:
			rows.append(row)
	file.close()
	_cache[day] = rows
	return rows


## 一句总结：今天做了几件事、最常做什么、心情变化
static func summary(day: String) -> String:
	var rows := day(day)
	if rows.is_empty():
		return "今天还没做什么。"
	var counts := {}
	for r in rows:
		var c := str(r.get("category", "日常"))
		counts[c] = int(counts.get(c, 0)) + 1
	var best := ""
	var best_n := 0
	for c in counts:
		if int(counts[c]) > best_n:
			best_n = int(counts[c])
			best = str(c)
	return "今天做了 %d 件事，最多的是「%s」（%d 次）。" % [rows.size(), best, best_n]


static func today() -> String:
	return Time.get_date_string_from_unix_time(int(SharedFeed.now_ms() / 1000.0) + 8 * 3600)
