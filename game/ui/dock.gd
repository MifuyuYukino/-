class_name Dock
extends PanelContainer
## The record panel: activity log, items and tools, diary. Everything shown here comes from the host over the link.
##
## INTERFACE: panel messages. Full reference: ../docs/INTERFACES.md section 9.
##   panel.get   game -> host  id (required), panel (required: "usage", "activity", "album", "photo" or "memory"),
##                             who (required for album, photo, memory: "Final01" or "xiaojingyu"), photo (required for photo: the id from album)
##   panel.data  host -> game  id, panel, who, photo, ok, data, error
##   panel.do    game -> host  id (required), action (required: "album.snap", "memory.anchor" or "memory.topics"), who (required),
##                             anchor and approve (memory.anchor), enabled (memory.topics)
##   panel.did   host -> game  id, action, who, ok, data, error
## usage data: products, residents: { Final01, xiaojingyu }, each with usage, foods, bag, life, log, hunger, satiety, likes.
## activity data: residents: { actor: rows of { id, at, action, category, name, detail, status } }, normalized by one host journal.
## album data: photos: rows of { id, atMs, summary, source }, pending: rows of { id, status, progress, summary }, enabled.
## photo data: jpeg, a base64 JPEG.
## memory data: report { events, knowledge, commitments, metrics, anchors }, topics { enabled, scopes }, parts: anchor part id to its name.

const REFRESH_USAGE := 8.0
const REFRESH_ACTIVITY := 15.0
const REFRESH_DETAIL := 8.0
const PHOTO_CACHE := 24
const SCENE_NAMES := {"qianxia-park": "公园", "qianxia-shop": "小卖部", "xiaojingyu-home": "小鲸鱼家", "world-arcade": "电玩城", "world-onsen": "汤屋", "world-restaurant": "餐厅", "qianxia-home": "小屋"}
const PHOTO_SOURCES := {"qq": "QQ里拍给别人的", "console": "从这里拍的"}
const PROP_TABS := [["xjhome", "小鲸鱼的小屋"], ["park", "公园"], ["shop", "小卖部"], ["onsen", "汤屋"], ["arcade", "电玩城"], ["life", "生活"], ["album", "相册"], ["memory", "记忆"]]

## [key, name] of each resident, from residents.json.
var RESIDENTS: Array = Residents.people().map(func(p): return [p["key"], p["name"]])
var tab := "log"
var usage := {}
var activity: Array = []
var _font: SystemFont
var _bold: SystemFont
var _top: HBoxContainer
var _bar: HFlowContainer
var _section: VBoxContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _collection: ContentList
var resident_activity := {}
var _clock := 0.0
var _next_usage := 0.0
var _next_activity := 0.0
var _seq := 0
var _log_who := "xiaojingyu"
var _prop_tab := "home"
const PAGED_PROPS := ["home","xjhome","park","shop","onsen","arcade"]
var _diary_who := "xiaojingyu"
var _diary_day := {}
var _signature := ""
var _next_detail := 0.0
var _details := {}
var _who := "xiaojingyu"
var _note := ""
var _photos := {}
## 正在下载的图片（cache_key -> true），避免重复请求
var _fetching := {}
## 上次点「拍一张」的时间（用来提示"已经发了，等宿主回照片"）
var _snap_at := 0.0
var _photo_slots := {}
var _photo_asked := {}
var _open_first := false
var _bag_signature := ""
var _next_life := 0.0

func refresh() -> void:
	_next_usage=0
	_next_activity=0
	_next_detail=0
	_ask("world")
	_note="正在刷新近况"

func show_object(scene: String,id: String) -> void:
	for row in WorldData.objects:
		if row.id!=id:continue
		tab="props"
		_prop_tab=str(row.get("space","home"))
		_collection.states["props:"+_prop_tab]={"page":0,"search":row.name,"category":""}
		rebuild()
		return


func _ready() -> void:
	_log_who = str(RESIDENTS[0][0])
	_diary_who = _log_who
	_who = _log_who
	if not WorldData.scenes.has(WorldData.scene_of_space(_prop_tab)):
		for pair in PROP_TABS:
			if WorldData.scene_of_space(pair[0]) == Residents.people()[0]["home"]["scene"]:
				_prop_tab = pair[0]
				break
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei","Noto Sans CJK SC","Noto Sans SC","sans-serif"])
	_bold = SystemFont.new()
	_bold.font_names = _font.font_names
	_bold.font_weight = 700
	add_theme_stylebox_override("panel", _box(Hud.PAPER, Hud.WOOD_D, 3, 8))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 4)
	column.add_child(_top)
	_bar = HFlowContainer.new()
	_bar.add_theme_constant_override("h_separation", 4)
	_bar.add_theme_constant_override("v_separation", 4)
	column.add_child(_bar)
	_section = VBoxContainer.new()
	_section.add_theme_constant_override("separation",4)
	column.add_child(_section)
	_scroll = ScrollContainer.new()
	TouchScroll.attach(_scroll)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.custom_minimum_size = Vector2(0, 40)
	column.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	_scroll.add_child(_list)
	_collection = ContentList.new()
	column.add_child(_collection)
	VadsLink.panel_arrived.connect(_on_panel)
	VadsLink.panel_done.connect(_on_done)
	VadsLink.connection_changed.connect(func(_c): _next_usage = 0.0; _next_activity = 0.0; rebuild())
	var args := OS.get_cmdline_user_args()
	var i := args.find("--dock")
	if i >= 0 and i + 1 < args.size():
		tab = args[i + 1]
	i = args.find("--prop-tab")
	if i >= 0 and i + 1 < args.size():
		_prop_tab = args[i + 1]
	_open_first = args.has("--open-first-photo")
	rebuild()


func _process(delta: float) -> void:
	_clock += delta
	if tab=="props" and _prop_tab=="life" and is_visible_in_tree() and _clock>=_next_life:
		_next_life = _clock+REFRESH_USAGE
		rebuild()
	if tab == "bag" and is_visible_in_tree():
		var signature := JSON.stringify(Economy.inventory(_who)) + JSON.stringify(Economy.Social.view(_who))
		if signature != _bag_signature:
			_bag_signature = signature
			rebuild()
	if not VadsLink.connected or not is_visible_in_tree():
		return
	if _clock >= _next_usage:
		_next_usage = _clock + REFRESH_USAGE
		_ask("usage")
	if tab == "log" and _clock >= _next_activity:
		_next_activity = _clock + REFRESH_ACTIVITY
		_ask("activity")
		_ask("world")
	if tab == "props" and _prop_tab in ["album", "memory"] and _clock >= _next_detail:
		_next_detail = _clock + REFRESH_DETAIL
		_ask(_prop_tab, {"who": _who})


func _ask(panel: String, extra := {}) -> void:
	_seq += 1
	VadsLink.send({"type": "panel.get", "id": _seq, "panel": panel}.merged(extra))


func _do(action: String, extra := {}) -> void:
	_seq += 1
	VadsLink.send({"type": "panel.do", "id": _seq, "action": action, "who": _who}.merged(extra))


func _on_done(frame: Dictionary) -> void:
	if str(frame.get("action", "")).begins_with("audio."): return
	var data = frame.get("data")
	if frame.get("ok") != true:
		_note = str(frame.get("error", "没有做成"))
	else:
		_note = str(data.get("message", "")) if data is Dictionary else ""
	_next_detail = 0.0
	rebuild()


func _on_photo(frame: Dictionary) -> void:
	var id := str(frame.get("who", "")) + ":" + str(frame.get("photo", ""))
	_photo_asked.erase(id)
	var slot = _photo_slots.get(id)
	var image := Image.new()
	var data = frame.get("data")
	var made: bool = frame.get("ok") == true and data is Dictionary and image.load_jpg_from_buffer(Marshalls.base64_to_raw(str(data.get("jpeg", "")))) == OK
	if not made:
		if slot is TextureRect and is_instance_valid(slot):
			slot.tooltip_text = "这张读不出来"
		return
	if _photos.size() >= PHOTO_CACHE:
		_photos.clear()
	_photos[id] = ImageTexture.create_from_image(image)
	if slot is TextureRect and is_instance_valid(slot):
		_fill_photo(slot, _photos[id])
		if _open_first:
			_open_first = false
			_open_photo(_photos[id])


func _on_panel(frame: Dictionary) -> void:
	var kind := str(frame.get("panel", ""))
	if kind=="world" and frame.get("data") is Dictionary:
		var meetup=frame.data.get("meetup")
		if meetup is Dictionary:_note="碰面聊天：今天 %s/%s 次%s"%[meetup.get("today",0),meetup.get("maxPerDay",0)," · "+str(meetup.lastError) if meetup.get("lastError") else ""]
		rebuild()
		return
	if kind == "photo":
		_on_photo(frame)
		return
	if kind == "album" or kind == "memory":
		_details[kind + ":" + str(frame.get("who", ""))] = frame["data"] if frame.get("ok") == true and frame.get("data") is Dictionary else {"error": str(frame.get("error", "读不到"))}
	elif frame.get("ok") != true or not frame.get("data") is Dictionary:
		return
	elif kind == "usage":
		usage = frame["data"]
		usage["residents"] = _resident_map(usage.get("residents", {}))
	elif kind == "activity":
		var data: Dictionary = frame["data"]
		resident_activity = _resident_map(data.get("residents", {}))
		var rows: Array = []
		rows.append_array(data.get("activity", []))
		rows.append_array(data.get("pluginActivity", []))
		rows.sort_custom(func(a, b): return float(a.get("at", 0)) > float(b.get("at", 0)))
		activity = rows
	# Don't rebuild (and lose the scroll position) unless something changed.
	var key := tab + _log_who + _prop_tab + _diary_who + str(_diary_day) + str(hash(JSON.stringify(usage))) + str(hash(JSON.stringify(resident_activity))) + str(activity.size()) + _who + _note + str(hash(JSON.stringify(_details)))
	if key != _signature:
		_signature = key
		rebuild()


# ---- Small building blocks -------------------------------------------------------

func _box(bg: Color, border: Color, width := 2, pad := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	return s


func _button(text_of: String, on: bool, action: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text_of
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 13)
	var face := Hud.WOOD if not on else Hud.PAPER_H
	var ink := Hud.CREAM if not on else Hud.INK
	b.add_theme_stylebox_override("normal", _box(face, Hud.WOOD_D, 2, 4))
	b.add_theme_stylebox_override("hover", _box(Hud.WOOD_L if not on else Hud.PAPER_H, Hud.WOOD_D, 2, 4))
	b.add_theme_stylebox_override("pressed", _box(Hud.WOOD_S if not on else Hud.PAPER_D, Hud.WOOD_D, 2, 4))
	b.add_theme_stylebox_override("disabled", _box(Hud.PAPER_D, Hud.WOOD_L, 2, 4))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, ink)
	b.add_theme_color_override("font_disabled_color", Hud.INK2)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _label(text_of: String, size_of := 13, color := Hud.INK, bold := false) -> Label:
	var l := Label.new()
	l.text = text_of
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", _bold if bold else _font)
	l.add_theme_font_size_override("font_size", size_of)
	l.add_theme_color_override("font_color", color)
	return l


func _row(title: String, body := "", meta := "") -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Hud.PAPER_H, Hud.PAPER_D, 2, 5))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	card.add_child(v)
	v.add_child(_label(title, 13, Hud.INK, true))
	if body != "":
		v.add_child(_label(body, 12, Hud.INK2))
	if meta != "":
		v.add_child(_label(meta, 11, Hud.WOOD))
	_list.add_child(card)


func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _when(ms) -> String:
	if ms == null or float(ms) <= 0.0:
		return ""
	var s := Time.get_datetime_string_from_unix_time(int(float(ms) / 1000.0) + 8 * 3600)
	return s.substr(5, 11).replace("T", " ")


## 宿主把 residents 写成数组也认：按 id / actor / who 归成字典
func _resident_map(value) -> Dictionary:
	if value is Dictionary:
		return value
	if value is Array:
		var out := {}
		for row in value:
			if row is Dictionary:
				var id := str(row.get("id", row.get("actor", row.get("who", ""))))
				if not id.is_empty():
					out[id] = row
		return out
	return {}


func _resident(id: String) -> Dictionary:
	var rows = usage.get("residents")
	var row = rows.get(id) if rows is Dictionary else null
	return row if row is Dictionary else {}


func _change(what: Callable) -> void:
	what.call()
	_next_detail = 0.0
	_note = ""
	_scroll.scroll_vertical = 0
	rebuild()


# ---- Drawing the tabs ---------------------------------------------------------------

func rebuild() -> void:
	_clear(_top)
	_clear(_bar)
	_clear(_list)
	_clear(_section)
	_section.visible = tab=="props" and _prop_tab=="album"
	var collection_view := tab in ["log","bag"] or (tab=="props" and (_prop_tab in PAGED_PROPS or _prop_tab=="album"))
	_collection.visible = collection_view
	_scroll.visible = not collection_view
	_list.size_flags_vertical = Control.SIZE_FILL
	for pair in [["log", "记录"], ["props", "道具"], ["bag", "背包"], ["diary", "日记"]]:
		var id: String = pair[0]
		_button(pair[1], tab == id, func(): _change(func(): tab = id; _next_activity = 0.0), _top)
	if tab not in ["bag", "props"] and not VadsLink.connected and usage.is_empty():
		var offline_hint := "机器人软件没有连上（正在试 %s:%d），暂时看不到这些记录。" % [VadsLink.target_host, VadsLink.target_port]
		if collection_view: _collection.present(tab,[],1,"",offline_hint)
		else: _list.add_child(_label(offline_hint, 13, Hud.INK2))
		var why := _label("如果是刚连上就空了：宿主回了 welcome 但没回 panel.data，记录要等它下发。", 12, Hud.INK2)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(why)
		return
	if tab == "log" and VadsLink.connected and usage.is_empty() and resident_activity.is_empty():
		var waiting := _label("已连上「%s」，但这些记录还没下来——宿主需要回 panel.data（usage / activity / world）。" % VadsLink.host_name, 13, Hud.INK2)
		waiting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(waiting)
		return
	match tab:
		"bag":
			_show_bag()
		"log":
			_show_records()
		"props":
			_build_props()
		"diary":
			_build_diary()


func _log_rows() -> Array:
	var out: Array = []
	for event in resident_activity.get(_log_who, []):
		var row: Dictionary = event.duplicate()
		row["name"] = _time_aware(str(event.get("name", event.get("action", ""))))
		out.append(row)
	return out


## 文案跟着时间走：晚上还写「睡午觉」就不对了
func _time_aware(text: String) -> String:
	if text.find("午觉") < 0:
		return text
	var dark := float(Daylight.reading(SharedFeed.now_ms()).get("darkness", 0.0))
	if dark > 0.45:
		return text.replace("钻进被子睡个午觉", "钻进被子睡觉").replace("睡个午觉", "睡觉").replace("睡午觉", "睡觉")
	return text


## Adapters below only supply content. ContentList owns search, filters, sizing and pages.
func _show_records() -> void:
	for person in RESIDENTS:
		var id: String = person[0]
		_button(person[1],_log_who==id,func(): _change(func(): _log_who=id; _next_activity=0),_bar)
	var rows := []
	for event in _log_rows():
		rows.append({"id": str(event.get("id", "")),
			"title": str(event.get("name", event.get("action", "活动"))),
			"detail": str(event.get("detail", event.get("text", ""))),
			"meta": _when(event.get("at")) + " · " + str(event.get("action", "活动")) + " · " + str(event.get("status", "")),
			"category": str(event.get("category", event.get("action", "活动")))})
	var today: Dictionary = _resident(_log_who).get("today", {})
	var summary := "今天 %d 次活动 · 使用 %d 件道具" % [int(today.get("count", 0)), int(today.get("props", 0))]
	_collection.present("log:" + _log_who, rows, 1, summary, "还没有记录。她在游戏里做的事会出现在这里。", true)


func _show_bag() -> void:
	var inv := Economy.inventory(_who)
	var rows := []
	for item in inv.get("items", []):
		rows.append({"id": str(item.get("id", "")),
			"title": str(item.get("name", item.get("id", ""))),
			"detail": str(item.get("taste", item.get("desc", ""))),
			"meta": "×%d" % int(item.get("count", 0)),
			"category": str(item.get("kind", "物品"))})
	var status := "%s的小背包 · %d/%d 件 · 零花钱 %d" % [_who_name(), int(inv.get("used", 0)),
		int(inv.get("capacity", 12)), int(inv.get("coins", 0))]
	_collection.present("bag:" + _who, rows, 2, status, "背包是空的。去小卖部买点，或者让她自己买。", true)


## 道具页：每一栏对应一个场景，列出那里的东西和她用过几次
func _build_props() -> void:
	for pair in PROP_TABS:
		var id: String = pair[0]
		_button(pair[1], _prop_tab == id, func(): _change(func(): _prop_tab = id; _next_detail = 0.0), _bar)
	if _prop_tab == "album":
		_build_album()
		return
	if _prop_tab == "memory":
		_build_memory()
		return
	if _prop_tab == "life":
		_build_life()
		return
	_show_place_props(_prop_tab)


func _build_life() -> void:
	var r: Dictionary = _resident(_who)
	var rows := []
	var foods: Dictionary = r.get("foods", {})
	for id in foods:
		var row: Dictionary = foods[id]
		rows.append({"id": str(id), "title": str(Economy.catalog.get(id, {}).get("name", id)),
			"detail": "吃过 %d 次 · 最近 %s" % [int(row.get("eaten", 0)), _when(int(row.get("lastAt", 0)))],
			"category": "吃过的"})
	var bag: Dictionary = Economy.inventory(_who)
	for item in bag.get("items", []):
		rows.append({"id": str(item.get("id", "")), "title": str(item.get("name", "")),
			"detail": "包里还有 ×%d" % int(item.get("count", 0)), "category": "身上的"})
	var today: Dictionary = r.get("today", {})
	var status := "今天 %d 次活动 · 零花钱 %d" % [int(today.get("count", 0)), int(bag.get("coins", 0))]
	_collection.present("life:" + _who, rows, 1, status, "还没有什么生活记录。", true)


func _show_place_props(scope: String) -> void:
	var rows := []
	var scene_of := {"xjhome": "xiaojingyu-home", "park": "qianxia-park", "shop": "qianxia-shop",
		"onsen": "world-onsen", "arcade": "world-arcade", "home": "qianxia-home"}
	var scene_id := str(scene_of.get(scope, scope))
	for row in WorldData.objects:
		if str(WorldData.scene_of_space(str(row.get("space", "")))) != scene_id:
			continue
		var uses := _use_count(str(row.get("id", "")))
		rows.append({"id": str(row.get("id", "")), "title": str(row.get("name", row.get("id", ""))),
			"detail": "用过 %d 次" % uses, "category": str(row.get("kind", "家具"))})
	if rows.is_empty():
		rows.append({"id": "", "title": "这里还没有可互动的家具", "detail": "", "category": "家具"})
	_collection.present("props:" + scope, rows, 2, "", "这里还没有可互动的家具。", true)


func _use_count(object_id: String) -> int:
	var total := 0
	var residents = usage.get("residents")
	if residents is Dictionary:
		for key in residents:
			var row = residents[key]
			if row is Dictionary:
				total += int((row.get("usage", {}) as Dictionary).get(object_id, {}).get("count", 0))
	return total


## 宿主给的数据一律"宽进"：类型不对就当没给，绝不因为一个字段把客户端弄崩。
func _dict_array(value) -> Array:
	var out: Array = []
	if value is Array:
		for row in value:
			if row is Dictionary:
				out.append(row)
	elif value is Dictionary:
		for key in value.keys():
			if value[key] is Dictionary:
				out.append(value[key])
	return out
func _who_name() -> String:
	for pair in RESIDENTS:
		if str(pair[0]) == _who:
			return str(pair[1])
	return _who


func _who_buttons(parent: Control) -> void:
	for pair in RESIDENTS:
		var id: String = pair[0]
		_button(str(pair[1]), _who == id, func(): _change(func(): _who = id), parent)


func _detail(key: String) -> Dictionary:
	var row = _details.get(key)
	return row if row is Dictionary else {}
func _build_album() -> void:
	_photo_slots.clear()
	_who_buttons(_section)
	var a = _details.get("album:"+_who)
	if not a is Dictionary or a.has("error"):
		var message := "正在读取……" if VadsLink.connected else "机器人尚未连接，连接后可查看相册。"
		if a is Dictionary:
			message = str(a.get("error", message))
		_collection.present("album:"+_who, [], 1, "", message, false)
		return
	var photos: Array = _dict_array(a.get("photos", []))
	var pending: Array = _dict_array(a.get("pending", []))
	# 拍照按钮：永远可点。点下去才判断——断线 / 上一张还没拍完 / 正常发出，都给一句明确的话。
	var busy: bool = not pending.is_empty()
	var snap := _button("📷 让%s现在拍一张" % _who_name(), false, func():
		if busy:
			_note = "上一张还在拍，等她拍完这一张。"
		else:
			_note = "拍好了，也告诉她了"
			_snap_at = _clock
			_snap_now()
			if VadsLink.connected:
				_do("album.snap")
		rebuild(), _section)
	snap.tooltip_text = "点一下，她就在现在的房间拍一张"
	var rows := []
	for p in photos:
		rows.append(p.merged({"title": str(p.get("summary", "")),
			"meta": _when(p.get("atMs")) + " · " + str(PHOTO_SOURCES.get(p.get("source"), "自己拍着玩的"))}))
	# 游戏自己存的照片（她拍的、或宿主用 base64/网址塞进来的）也一起排进去
	for local in Photos.items(_who):
		rows.append(local.merged({"title": str(local.get("summary", "她拍的")),
			"meta": _when(local.get("atMs")) + " · " + str(PHOTO_SOURCES.get(local.get("source"), "她拍的"))}))
	rows.sort_custom(func(x, y): return int(x.get("atMs", 0)) > int(y.get("atMs", 0)))
	var status := "%s的相册 · %d 张" % [_who_name(), rows.size()]
	if _note != "":
		status += "\n" + _note
	elif _snap_at > 0.0 and _clock - _snap_at < 30.0:
		status += "\n已经拍了，也告诉宿主了"
	for job in pending:
		status += "\n正在拍：%s（%d%%）" % [str(job.get("summary", "")), int(job.get("progress", 0))]
	_collection.present("album:"+_who, rows, 1, status, "还没有照片。点上面的按钮，她就会拍一张。", false,
		{"card": _photo_card, "min_height": 250.0, "unit": "张"})
## 点「拍一张」：先从游戏画面里真拍一张存下来（立刻能看到），再告诉宿主
func _snap_now() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	# 只留房间那一块（不要游戏 UI 一起拍进去）
	var frame := Rect2(Vector2.ZERO, get_viewport_rect().size)
	var node: Node = get_parent()
	while node != null and not node.has_method("_show_room"):
		node = node.get_parent()
	if node != null:
		var hud = node.get("_hud")
		if hud != null and (hud as Control).frame_rect.size.x > 16.0:
			frame = (hud as Control).frame_rect
	var ratio := float(image.get_width()) / maxf(1.0, get_viewport_rect().size.x)
	var crop := Rect2i((frame.position * ratio).round(), (frame.size * ratio).round())
	crop = crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if crop.size.x > 16 and crop.size.y > 16:
		image = image.get_region(crop)
	var saved := Photos.save(image, _who, "在%s拍的" % _scene_name(), "self")
	if saved.is_empty():
		return
	_photos.clear()
	_note = "拍好了，已经放进相册"
	rebuild()


func _scene_name() -> String:
	var node: Node = get_parent()
	while node != null and not node.has_method("_show_room"):
		node = node.get_parent()
	if node != null:
		var id := str(node.get("view_scene"))
		return str(SCENE_NAMES.get(id, id))
	return "小屋"



func _photo_card(p: Dictionary) -> Control:
	var id := str(p.get("id", ""))
	var cache_key := _who+":"+id
	var card := PanelContainer.new()
	card.clip_contents = true
	card.add_theme_stylebox_override("panel", _box(Hud.PAPER_H, Hud.PAPER_D, 2, 5))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	card.add_child(v)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_PASS
	pic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pic.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and pic.texture:
			_open_photo(pic.texture))
	v.add_child(pic)
	var caption := _label(str(p.get("title",""))+"\n"+str(p.get("meta","")),11,Hud.WOOD)
	caption.max_lines_visible = 2
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(caption)
	_photo_slots[cache_key] = pic
	if _photos.has(cache_key):
		_fill_photo(pic, _photos[cache_key])
		return card
	# 1) 游戏自己拍的 / 已经存到本地的：直接从 user://photos 读
	if not str(p.get("file", "")).is_empty():
		var local := Photos.texture(p)
		if local != null:
			_photos[cache_key] = local
			_fill_photo(pic, local)
			return card
	# 2) 宿主直接塞图：base64（PNG/JPG/WebP 都行，带 data: 前缀也认）
	var payload := str(p.get("image", p.get("data", "")))
	if payload.length() > 64:
		var saved := Photos.from_base64(_who, payload, str(p.get("summary", "")), str(p.get("source", "")))
		if not saved.is_empty():
			var tex := Photos.texture(saved)
			if tex != null:
				_photos[cache_key] = tex
				_fill_photo(pic, tex)
				return card
	# 3) 宿主给的是 http(s) 图片地址：异步抓下来再显示
	var url := str(p.get("url", ""))
	if url.begins_with("http://") or url.begins_with("https://"):
		_fetch_photo(cache_key, url)
		return card
	# 4) 什么图都没给：至少把摘要显示出来，而不是一张空白
	if not _photo_asked.has(cache_key):
		_photo_asked[cache_key] = true
		_ask("photo", {"who": _who, "photo": id})
	return card


## 抓宿主给的图片地址：下完存进 user://photos，再刷新卡片
func _fetch_photo(cache_key: String, url: String) -> void:
	if _fetching.has(cache_key):
		return
	_fetching[cache_key] = true
	var request := HTTPRequest.new()
	request.timeout = 15.0
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		request.queue_free()
		_fetching.erase(cache_key)
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 or body.is_empty():
			_note = "这张照片下载失败（HTTP %d）" % code
			rebuild()
			return
		var image := Image.new()
		if image.load_png_from_buffer(body) != OK and image.load_jpg_from_buffer(body) != OK and image.load_webp_from_buffer(body) != OK:
			_note = "这张照片的格式认不出来"
			rebuild()
			return
		var saved := Photos.save(image, _who, "", "self")
		if saved.is_empty():
			return
		var tex := Photos.texture(saved)
		if tex != null:
			_photos[cache_key] = tex
			var slot: TextureRect = _photo_slots.get(cache_key, null)
			if slot != null:
				_fill_photo(slot, tex))
	var err := request.request(url)
	if err != OK:
		request.queue_free()
		_fetching.erase(cache_key)
		_note = "照片地址打不开（%d）" % err
		rebuild()
func _fill_photo(slot: TextureRect, texture_of: Texture2D) -> void:
	slot.texture = texture_of


func _open_photo(texture_of: Texture2D) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			layer.queue_free())
	layer.add_child(dim)
	var pic := TextureRect.new()
	pic.texture = texture_of
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(pic)
	add_child(layer)


func _build_memory() -> void:
	var data := _detail("memory")
	if data.is_empty():
		return
	var r: Dictionary = data.get("report", {})
	var k: Dictionary = r.get("knowledge", {})
	var c: Dictionary = r.get("commitments", {})
	var parts: Dictionary = data.get("parts", {})
	var anchors: Dictionary = r.get("anchors", {})
	_list.add_child(_label("锚点决定她们怎么判断事情，只有你确认了才生效。", 12, Hud.INK2))
	_row("🧠 " + _who_name(), "事件 %d · 热 %d · 温 %d · 冷 %d · 待提起 %d · 已取代 %d" % [int(r.get("events", 0)), int(k.get("hot", 0)), int(k.get("warm", 0)), int(k.get("cold", 0)), int(k.get("pending", 0)), int(k.get("superseded", 0))], "承诺：未完成 %d · 完成 %d · 没做到 %d · 查过原始记录 %d 次" % [int(c.get("open", 0)), int(c.get("fulfilled", 0)), int(c.get("broken", 0)), int(r.get("metrics", {}).get("coldQueries", 0))])
	var confirmed := PackedStringArray()
	for p in anchors.get("confirmed", []):
		confirmed.append(str(parts.get(p, p)))
	_row("已确认的锚点", "、".join(confirmed) if not confirmed.is_empty() else "还没有。确认前不影响她们，人设卡照常生效。")
	var proposals: Array = _dict_array(anchors.get("proposals", []))
	if not proposals.is_empty():
		_list.add_child(_label("等你确认", 13, Hud.INK, true))
	for p in proposals:
		var anchor := str(p.get("id", ""))
		_row(str(parts.get(p.get("part"), p.get("part", ""))), str(p.get("text", "")))
		var choice := HBoxContainer.new()
		choice.add_theme_constant_override("separation", 4)
		_list.add_child(choice)
		for pick in [["确认", true], ["不同意", false]]:
			var yes: bool = pick[1]
			_button(pick[0], false, func(): _do("memory.anchor", {"anchor": anchor, "approve": yes}), choice)
	var topics = data.get("topics")
	if not topics is Dictionary:
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	_list.add_child(head)
	head.add_child(_label("话题库（测试）", 13, Hud.INK, true))
	var on: bool = topics.get("enabled") == true
	_button("关闭" if on else "打开", false, func(): _do("memory.topics", {"enabled": not on}), head)
	var scopes: Array = _dict_array(topics.get("scopes", []))
	if scopes.is_empty():
		_list.add_child(_label("现在是空的。", 12, Hud.INK2))
	for s in scopes:
		var lines := PackedStringArray()
		for t in s.get("threads", []):
			var ideas := PackedStringArray()
			for i in t.get("ideas", []):
				ideas.append(("⇄" if i.get("blend") == true else "") + str(i.get("text", "")) + ("（聊过）" if i.get("used") == true else ""))
			lines.append(("▶ " if t.get("current") == true else "　") + str(t.get("topic", "")) + (" → " + "、".join(ideas) if not ideas.is_empty() else ""))
		_row(str(s.get("name", s.get("id", ""))), "\n".join(lines) if not lines.is_empty() else "—")


func _diary_rows(who: String) -> Array:
	# 同一天可以有多条：宿主给的 life.diary 和她在应用里写的都留着，不再一天只留一条
	var by_day := {}
	var order := []
	var life = _resident(who).get("life", {})
	for r in (life.get("diary", []) if life is Dictionary else []):
		var day := str(r.get("day", ""))
		var text := str(r.get("text", "")).strip_edges()
		if day == "" or text == "":
			continue
		if not by_day.has(day):
			by_day[day] = []
			order.append(day)
		by_day[day].append(text)
	for r in Diary.entries(who):
		var day2 := str(r.get("day", ""))
		var text2 := str(r.get("text", "")).strip_edges()
		if day2 == "" or text2 == "":
			continue
		if not by_day.has(day2):
			by_day[day2] = []
			order.append(day2)
		if not by_day[day2].has(text2):
			by_day[day2].append(text2)
	order.sort()
	order.reverse()
	var rows: Array = []
	for d in order:
		rows.append({"day": d, "texts": by_day[d]})
	return rows


## 今天的行程：做了哪些事、什么时间
func _build_itinerary() -> void:
	var day := Itinerary.today()
	var rows := Itinerary.day(day)
	_list.add_child(_label("今天的行程（%d 条）" % rows.size(), 13, Hud.WOOD, true))
	if rows.is_empty():
		_list.add_child(_label("今天还没出门做事。", 13, Hud.INK2))
		return
	_list.add_child(_label(Itinerary.summary(day), 12, Hud.INK2))
	for i in range(maxi(0, rows.size() - 10), rows.size()):
		var r: Dictionary = rows[i]
		var at := int(r.get("at", 0))
		var hhmm := Time.get_time_string_from_unix_time(int(at / 1000.0) + 8 * 3600).substr(0, 5)
		var gain := ""
		var g = r.get("gain")
		if g is Dictionary and not g.is_empty():
			var parts := PackedStringArray()
			for k in g:
				parts.append("%s%+d" % [str(k), int(g[k])])
			gain = "（" + " ".join(parts) + "）"
		_list.add_child(_label("%s  %s%s" % [hhmm, str(r.get("label", "")), gain], 12, Hud.INK))


## 她的画作：日记页底部一格一格的缩略图
func _build_gallery() -> void:
	var art := Paintings.items(_diary_who)
	_list.add_child(_label("她的画作（%d 张）" % art.size(), 13, Hud.WOOD, true))
	if art.is_empty():
		_list.add_child(_label("还没画过。她闲下来有时会在画架前画一张。", 13, Hud.INK2))
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_list.add_child(grid)
	for i in range(maxi(0, art.size() - 6), art.size()):
		var row: Dictionary = art[i]
		var cell := VBoxContainer.new()
		var shot := TextureRect.new()
		shot.custom_minimum_size = Vector2(UiScale.px(150), UiScale.px(104))
		shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		shot.texture = Paintings.texture(row)
		cell.add_child(shot)
		cell.add_child(_label(str(row.get("title", "")), 12, Hud.INK2))
		cell.add_child(_label(str(row.get("day", "")), 11, Hud.INK2))
		grid.add_child(cell)
func _build_diary() -> void:
	for pair in RESIDENTS:
		var id: String = pair[0]
		_button(pair[1], _diary_who == id, func(): _change(func(): _diary_who = id), _bar)
	var rows := _diary_rows(_diary_who)
	if rows.is_empty():
		_list.add_child(_label("她还没有写下日记。这里只展示本人写下的文字。", 13, Hud.INK2))
		return
	var chosen := str(_diary_day.get(_diary_who, rows[0]["day"]))
	var index := 0
	for i in rows.size():
		if rows[i]["day"] == chosen:
			index = i
	var older := _button("前一天", false, func(): _change(func(): _diary_day[_diary_who] = rows[index + 1]["day"]), _bar)
	older.disabled = index >= rows.size() - 1
	var newer := _button("后一天", false, func(): _change(func(): _diary_day[_diary_who] = rows[index - 1]["day"]), _bar)
	newer.disabled = index <= 0
	var row: Dictionary = rows[index]
	var texts: Array = row.get("texts", [])
	_list.add_child(_label("%s · 这一天写了 %d 条 · 共 %d 天" % [str(row["day"]), texts.size(), rows.size()], 13, Hud.WOOD, true))
	for t in texts:
		_list.add_child(_label(str(t), 13, Hud.INK))
	_build_itinerary()
	_build_gallery()
