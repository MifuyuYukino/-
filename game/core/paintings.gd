class_name Paintings
extends RefCounted
## 她画的画：真的生成一张图，存到 user://paintings/，右栏日记页里能看到。

const DIR := "user://paintings"
const INDEX := "user://paintings/index.jsonl"

static var _items: Array = []
static var _loaded := false


static func load_index() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(INDEX):
		return
	var file := FileAccess.open(INDEX, FileAccess.READ)
	if file == null:
		return
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var row = JSON.parse_string(line)
		if row is Dictionary and not str(row.get("id", "")).is_empty():
			_items.append(row)
	file.close()


## 画一张：底色 + 几笔随机的颜色，够"像画"就行
static func create(who: String, title: String) -> Dictionary:
	load_index()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var w := 320
	var h := 220
	var rng := RandomNumberGenerator.new()
	rng.seed = int(SharedFeed.now_ms()) + randi()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# 天空/底色渐变
	var top := Color.from_hsv(rng.randf(), 0.35, 0.95)
	var bottom := Color.from_hsv(fmod(top.h + 0.08, 1.0), 0.45, 0.75)
	for y in h:
		var t := float(y) / float(h - 1)
		var row := top.lerp(bottom, t)
		for x in w:
			img.set_pixel(x, y, row)
	# 几笔"笔触"：椭圆/横条
	for i in rng.randi_range(5, 9):
		var c := Color.from_hsv(rng.randf(), 0.55, rng.randf_range(0.45, 0.95), 0.85)
		var cx := rng.randf_range(0.0, float(w))
		var cy := rng.randf_range(h * 0.35, float(h))
		var rx := rng.randf_range(20.0, 90.0)
		var ry := rng.randf_range(8.0, 30.0)
		for yy in range(maxi(0, int(cy - ry)), mini(h, int(cy + ry))):
			for xx in range(maxi(0, int(cx - rx)), mini(w, int(cx + rx))):
				var dx := (xx - cx) / rx
				var dy := (yy - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					img.set_pixel(xx, yy, img.get_pixel(xx, yy).lerp(c, 0.75))
	# 一条地平线
	var horizon := int(h * rng.randf_range(0.45, 0.65))
	for y in range(horizon, mini(h, horizon + 3)):
		for x in w:
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.35))
	var id := "p_%d" % int(SharedFeed.now_ms())
	var file_name := id + ".png"
	img.save_png(ProjectSettings.globalize_path(DIR).path_join(file_name))
	var row := {"id": id, "who": who, "title": title, "day": Time.get_date_string_from_unix_time(int(SharedFeed.now_ms() / 1000.0) + 8 * 3600), "file": file_name, "w": w, "h": h}
	_items.append(row)
	while _items.size() > 60:
		_items.pop_front()
	_save_index()
	return row


static func items(who := "") -> Array:
	load_index()
	if who == "":
		return _items
	return _items.filter(func(r): return str(r.get("who", "")) == who)


static func texture(row: Dictionary) -> Texture2D:
	var path := DIR.path_join(str(row.get("file", "")))
	if not FileAccess.file_exists(path):
		return null
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))


static func _save_index() -> void:
	var file := FileAccess.open(INDEX, FileAccess.WRITE)
	if file == null:
		return
	for row in _items:
		file.store_line(JSON.stringify(row))
	file.close()
