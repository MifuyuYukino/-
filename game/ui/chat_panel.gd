class_name ChatPanel
extends Control
## 在小屋里和肥鱼说话。走游戏同一条 TCP 链路：
##   上行 {"type":"chat","id":N,"text":"..."}
##   下行 {"type":"chat.reply"|"chat.message","text":"...","from":"fish"|"narrator"}
##
## 手机上两件麻烦事：
##   1) 软键盘会盖住下半屏 → 输入框获得焦点时，整个面板贴到上方，只占四成高度
##   2) 引擎 ScrollContainer 自带深灰底、右边一根灰滚动条 → 底清空，滚动条自己画在左边

signal player_spoke(text: String)

const MAX_KEEP := 200
const LOG_PATH := "user://chat.jsonl"
const REPLY_WAIT := 12.0

var _list: VBoxContainer
var _scroll: ScrollContainer
var _bar: VScrollBar
var _title: Label
var _field: LineEdit
var _status: Label
var _seq := 0
var _messages: Array = []
var _waiting_since := -1.0
var _clock := 0.0
var _syncing := false
var _typing := false
var _last := ""
var _typing_row: Label
var _typing_dots := 0
var _hold_until := 0.0
var _typing_tick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_place()

	var look := Theme.new()
	look.default_font_size = UiScale.px(16)
	look.set_color("font_color", "Label", Color("493c30"))
	look.set_color("font_color", "Button", Color("493c30"))
	look.set_color("font_hover_color", "Button", Color("1f2a4d"))
	look.set_color("font_disabled_color", "Button", Color("9c8a72"))
	look.set_color("font_focus_color", "Button", Color("1f2a4d"))
	look.set_stylebox("normal", "Button", _box(Color("fff4dc"), Color("a96f3b")))
	look.set_stylebox("hover", "Button", _box(Color("ffe9c4"), Color("a96f3b")))
	look.set_stylebox("pressed", "Button", _box(Color("f6e6c8"), Color("7a4a26")))
	look.set_stylebox("normal", "LineEdit", _box(Color("fff4dc"), Color("d0b98d")))
	look.set_stylebox("focus", "LineEdit", _box(Color("fffaf0"), Color("426b87")))
	look.set_color("font_color", "LineEdit", Color("493c30"))
	look.set_color("font_placeholder_color", "LineEdit", Color("9c8a72"))
	theme = look

	var style := StyleBoxFlat.new()
	style.bg_color = Color("f7efde")
	style.border_color = Color("a96f3b")
	style.set_border_width_all(UiScale.px(3))
	style.set_corner_radius_all(UiScale.px(8))
	style.set_content_margin_all(UiScale.px(14))

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", style)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiScale.px(8))
	frame.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiScale.px(8))
	column.add_child(head)
	_title = Label.new()
	_title.text = "和%s说话" % VadsLink.fish_name
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_color_override("font_color", Color("1f2a4d"))
	_title.add_theme_font_size_override("font_size", UiScale.px(20))
	head.add_child(_title)
	var close := Button.new()
	close.text = "收起"
	close.pressed.connect(func(): visible = false)
	head.add_child(close)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", UiScale.px(6))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	# 左边一根自己画的滚动条
	_bar = VScrollBar.new()
	_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiScale.style_bar(_bar)
	_bar.value_changed.connect(_on_bar_moved)
	body.add_child(_bar)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0, UiScale.px(240))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 自带竖条在右边、会压在消息卡上：藏掉，只留左边那根
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	body.add_child(_scroll)
	TouchScroll.attach(_scroll)
	UiScale.style_scrollbar(_scroll)
	var inner := _scroll.get_v_scroll_bar()
	inner.changed.connect(_sync_bar)
	inner.value_changed.connect(func(_v): _sync_bar())

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", UiScale.px(6))
	_scroll.add_child(_list)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color("897762"))
	_status.add_theme_font_size_override("font_size", UiScale.px(13))
	column.add_child(_status)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiScale.px(8))
	column.add_child(row)
	_field = LineEdit.new()
	_field.placeholder_text = "说点什么…（回车或点发送）"
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.text_submitted.connect(func(_t): send_current())
	# 软键盘会盖住下半屏：打字时把面板挪到上沿，聊完再落回左下
	_field.focus_entered.connect(func():
		_typing = true
		_place.call_deferred())
	_field.focus_exited.connect(func():
		_typing = false
		_place.call_deferred())
	get_viewport().size_changed.connect(func(): _place.call_deferred())
	row.add_child(_field)
	var send := Button.new()
	send.text = "发送"
	send.custom_minimum_size = Vector2(UiScale.px(72), 0)
	send.pressed.connect(send_current)
	row.add_child(send)

	VadsLink.chat_arrived.connect(_on_chat)
	VadsLink.fish_name_changed.connect(_on_name_changed)
	_load_history()
	_refresh_status()


## 尺寸和位置每次打开都重算：面板启动就创建，那时视口可能还没有尺寸
func _place() -> void:
	var canvas := get_tree().root.get_visible_rect().size
	if canvas.x < 64.0 or canvas.y < 64.0:
		canvas = Vector2(DisplayServer.window_get_size())
	var width := maxf(minf(UiScale.px(560), canvas.x * 0.46), UiScale.px(300))
	var height := maxf(minf(UiScale.px(460), canvas.y * 0.62), UiScale.px(240))
	if _typing:
		# 打字时贴到上沿、只占四成高度，保证输入框落在键盘上方
		height = clampf(canvas.y * 0.42, UiScale.px(200), height)
		custom_minimum_size = Vector2(width, height)
		size = Vector2(width, height)
		position = Vector2(maxf(0.0, UiScale.px(18)), UiScale.px(44))
		_scroll_to_end.call_deferred()
		return
	custom_minimum_size = Vector2(width, height)
	size = Vector2(width, height)
	position = Vector2(maxf(0.0, UiScale.px(18)), maxf(0.0, canvas.y - height - UiScale.px(72)))


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(UiScale.px(2))
	sb.set_corner_radius_all(UiScale.px(4))
	sb.set_content_margin_all(UiScale.px(8))
	return sb


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	# 「正在输入」的省略号动画
	_typing_tick += delta
	if _typing_row != null and is_instance_valid(_typing_row) and _typing_tick > 0.45:
		_typing_tick = 0.0
		_typing_dots = (_typing_dots + 1) % 4
		_typing_row.text = _clean_text(VadsLink.fish_name) + " 正在输入" + ".".repeat(_typing_dots)
	_refresh_status()


func _sync_bar() -> void:
	if _bar == null or _scroll == null:
		return
	var inner := _scroll.get_v_scroll_bar()
	_syncing = true
	_bar.min_value = inner.min_value
	_bar.max_value = inner.max_value
	_bar.page = inner.page
	_bar.value = inner.value
	_syncing = false


func _on_bar_moved(value: float) -> void:
	if _syncing or _scroll == null:
		return
	_scroll.scroll_vertical = int(value)


## 她改名了：标题和已有气泡里的名字都要跟着换
func _on_name_changed(new_name: String) -> void:
	_title.text = "和%s说话" % new_name
	var rows := _messages.duplicate()
	for row in _list.get_children():
		row.queue_free()
	_messages.clear()
	for row in rows:
		_add_message(str(row.get("from", "fish")), str(row.get("text", "")), str(row.get("at", "")))
	_scroll_to_end.call_deferred()


func open() -> void:
	_place()
	visible = true
	_field.grab_focus.call_deferred()
	_scroll_to_end.call_deferred()


func send_current() -> void:
	var text := _field.text.strip_edges()
	if text.is_empty():
		return
	if not VadsLink.connected:
		_say("还没连上机器人软件，这句发不出去。去 设置 → 连接机器人软件。", 8.0)
		return
	_seq += 1
	_last = text
	player_spoke.emit(text)
	VadsLink.send({"type": "chat", "id": _seq, "session": "cabin", "text": text})
	_add_message("me", text)
	_field.text = ""
	_waiting_since = _clock
	_say("已发出，等回话…", REPLY_WAIT + 1.0)
	_show_typing(true)
	# 收起软键盘，面板落回左下，不挡房间
	_field.release_focus()


func _on_chat(frame: Dictionary) -> void:
	var text := str(frame.get("text", "")).strip_edges()
	if text.is_empty():
		return
	_waiting_since = -1.0
	_show_typing(false)
	_add_message(str(frame.get("from", "fish")), text)
	# 桥只回「（宿主收到：刚说的那句）」这种回执时点出来，免得以为她回话了
	if _last != "" and text != _last and text.contains(_last):
		var wrapped := (text.begins_with("（") and text.ends_with("）")) or (text.begins_with("(") and text.ends_with(")"))
		if wrapped:
			_say("注意：这是宿主的回执，不是她的原话（桥还没把话递给她）。", 12.0)


## 显示前的清洗：把控制字符、替换符（乱码）剔掉，过长的截断。
## 之前聊天里出现过「鱼：□□□…」这种，就是脏字符直接进气泡了。
func _clean_text(text: String) -> String:
	var out := ""
	for ch in text:
		var code := ch.unicode_at(0)
		if code == 0xFFFD or code == 127:
			continue
		if code < 32 and code != 10 and code != 9:
			continue
		out += ch
	out = out.strip_edges()
	if out.length() > 2000:
		out = out.substr(0, 2000) + "…"
	return out


func _add_message(from: String, text: String, when := "") -> void:
	text = _clean_text(text)
	var mine := from == "me"
	var box := StyleBoxFlat.new()
	box.bg_color = Color("dce9f5") if mine else Color("fffaf0")
	box.border_color = Color("a9c4d8") if mine else Color("dfd1ba")
	box.set_border_width_all(UiScale.px(1))
	box.set_corner_radius_all(UiScale.px(6))
	box.set_content_margin_all(UiScale.px(8))

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", box)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(frame)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiScale.px(8))
	frame.add_child(row)

	var label := Label.new()
	var who: String = "你" if mine else ("旁白" if from == "narrator" else VadsLink.fish_name)
	label.text = "%s：%s" % [who, text]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color("493c30"))
	label.add_theme_font_size_override("font_size", UiScale.px(16))
	row.add_child(label)

	var stamp_text := when if when != "" else Time.get_datetime_string_from_system().substr(11, 5)
	var stamp := Label.new()
	stamp.text = stamp_text
	stamp.add_theme_color_override("font_color", Color("a2937c"))
	stamp.add_theme_font_size_override("font_size", UiScale.px(12))
	stamp.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(stamp)

	_messages.append({"from": from, "text": text, "at": stamp_text})
	while _messages.size() > MAX_KEEP:
		_messages.pop_front()
	_append_log(from, text)
	_scroll_to_end.call_deferred()


## 等回话时在列表底部挂一行「正在输入…」，收到回复就撤掉
func _show_typing(on: bool) -> void:
	if _typing_row != null and is_instance_valid(_typing_row):
		_typing_row.queue_free()
		_typing_row = null
	if not on:
		return
	_typing_row = Label.new()
	_typing_row.text = VadsLink.fish_name + " 正在输入"
	_typing_row.add_theme_color_override("font_color", Color("9c8a72"))
	_typing_row.add_theme_font_size_override("font_size", UiScale.px(13))
	_list.add_child(_typing_row)
	_typing_dots = 0
	_scroll_to_end.call_deferred()


func _scroll_to_end() -> void:
	if _scroll == null:
		return
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


## 说一句话，并在 hold 秒内不被自动状态覆盖（自动状态每帧都在刷，不这样会被吃掉）
func _say(text: String, hold := 6.0) -> void:
	_status.text = text
	_hold_until = _clock + hold


func _refresh_status() -> void:
	if _clock < _hold_until:
		return
	if VadsLink.connected:
		if _waiting_since >= 0.0 and _clock - _waiting_since > REPLY_WAIT:
			_status.text = "宿主没回话——它可能还没实现 chat 帧（对接说明第七节）。"
		elif _waiting_since < 0.0:
			_status.text = "已连上「%s」。" % VadsLink.host_name
	else:
		_status.text = "未连接（试 %s:%d），发出去的消息到不了她那儿。" % [VadsLink.target_host, VadsLink.target_port]


func _append_log(from: String, text: String) -> void:
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(JSON.stringify({"from": from, "text": text, "at": Time.get_datetime_string_from_system()}))
	file.close()


func _load_history() -> void:
	if not FileAccess.file_exists(LOG_PATH):
		return
	var file := FileAccess.open(LOG_PATH, FileAccess.READ)
	if file == null:
		return
	var lines: Array = []
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if not line.is_empty():
			lines.append(line)
	file.close()
	for line in lines.slice(maxi(0, lines.size() - 60)):
		var data = JSON.parse_string(line)
		if data is Dictionary:
			var when := str(data.get("at", ""))
			if when.length() >= 16:
				when = when.substr(11, 5)
			_add_message(str(data.get("from", "fish")), str(data.get("text", "")), when)
