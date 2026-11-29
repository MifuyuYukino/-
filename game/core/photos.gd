class_name Photos
extends RefCounted
## 她拍的照 / 宿主发来的照，都存在这里：user://photos/<id>.png + index.jsonl。
## 这样"相册"里的图一定在本地有副本，换机/断线也能看。

const DIR := "user://photos"
const INDEX := "user://photos/index.jsonl"
const MAX_KEEP := 120

static var _items: Array = []
static var _loaded := false


static func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://photos"))


static func load_index() -> void:
	if _loaded:
		return
	_loaded = true
	_items.clear()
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


static func _save_index() -> void:
	_ensure_dir()
	var file := FileAccess.open(INDEX, FileAccess.WRITE)
	if file == null:
		return
	for row in _items:
		file.store_line(JSON.stringify(row))
	file.close()


## 存一张（Image 已在内存里）
static func save(image: Image, who: String, summary: String, source: String) -> Dictionary:
	load_index()
	_ensure_dir()
	if image == null or image.is_empty():
		return {}
	var id := "ph_%d_%d" % [int(SharedFeed.now_ms()), randi() % 1000]
	var file_name := id + ".png"
	image.save_png(ProjectSettings.globalize_path(DIR).path_join(file_name))
	var row := {"id": id, "who": who, "atMs": int(SharedFeed.now_ms()), "summary": summary,
		"source": source, "file": file_name, "by": "game"}
	_items.append(row)
	while _items.size() > MAX_KEEP:
		var old: Dictionary = _items.pop_front()
		var old_path := DIR.path_join(str(old.get("file", "")))
		if FileAccess.file_exists(old_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(old_path))
	_save_index()
	return row


## 宿主发来的 base64（PNG/JPEG 都行，带不带 data: 前缀都认）
static func from_base64(who: String, payload: String, summary: String, source: String) -> Dictionary:
	var text := payload.strip_edges()
	var comma := text.find(",")
	if text.begins_with("data:") and comma > 0:
		text = text.substr(comma + 1)
	var bytes := Marshalls.base64_to_raw(text)
	if bytes.is_empty():
		return {}
	var image := Image.new()
	var err := image.load_png_from_buffer(bytes)
	if err != OK:
		err = image.load_jpg_from_buffer(bytes)
	if err != OK:
		err = image.load_webp_from_buffer(bytes)
	if err != OK:
		return {}
	return save(image, who, summary, source)


static func items(who := "") -> Array:
	load_index()
	if who == "":
		return _items
	return _items.filter(func(r): return str(r.get("who", "")) == who)


static func texture(row: Dictionary) -> Texture2D:
	var path := DIR.path_join(str(row.get("file", "")))
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null:
		return null
	return ImageTexture.create_from_image(image)
