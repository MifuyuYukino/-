class_name LinkPanel
extends AcceptDialog
## 连接设置：手机上没有宿主写 game-link.json 时，靠这里手填地址。
## 宿主在手机上（proot 等）填 127.0.0.1；宿主在电脑上填电脑的局域网 IP。

var _host: LineEdit
var _port: SpinBox
var _token: LineEdit
var _status: Label
var _name_field: LineEdit


func _ready() -> void:
	title = "连接机器人软件"
	var canvas := get_tree().root.get_visible_rect().size
	var box_size := Vector2i(mini(UiScale.px(820), int(canvas.x * 0.9)), mini(UiScale.px(620), int(canvas.y * 0.86)))
	size = box_size
	min_size = Vector2i(mini(UiScale.px(600), box_size.x), mini(UiScale.px(420), box_size.y))

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])
	var theme_of := Theme.new()
	theme_of.default_font = font
	theme_of.default_font_size = UiScale.px(17)
	theme_of.set_color("font_color", "Label", Color("493c30"))
	theme_of.set_color("font_color", "Button", Color("493c30"))
	theme_of.set_color("font_hover_color", "Button", Color("1f2a4d"))
	theme_of.set_color("font_disabled_color", "Button", Color("9c8a72"))
	theme_of.set_color("font_focus_color", "Button", Color("1f2a4d"))
	theme_of.set_stylebox("normal", "Button", _box(Color("fff4dc"), Color("a96f3b")))
	theme_of.set_stylebox("hover", "Button", _box(Color("ffe9c4"), Color("a96f3b")))
	theme_of.set_stylebox("pressed", "Button", _box(Color("f6e6c8"), Color("7a4a26")))
	theme_of.set_stylebox("normal", "LineEdit", _box(Color("fff4dc"), Color("d0b98d")))
	theme_of.set_stylebox("focus", "LineEdit", _box(Color("fffaf0"), Color("426b87")))
	theme_of.set_stylebox("normal", "SpinBox", _box(Color("fff4dc"), Color("d0b98d")))
	theme_of.set_color("font_color", "LineEdit", Color("493c30"))
	theme_of.set_color("font_placeholder_color", "LineEdit", Color("9c8a72"))
	theme = theme_of

	var sheet := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f7efde")
	paper.border_color = Color("a96f3b")
	paper.set_border_width_all(UiScale.px(3))
	paper.set_corner_radius_all(UiScale.px(8))
	paper.set_content_margin_all(UiScale.px(18))
	sheet.add_theme_stylebox_override("panel", paper)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(sheet)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiScale.px(10))
	sheet.add_child(box)

	_paragraph(box, "宿主在手机上（proot 之类）：地址填 127.0.0.1，端口 18791，口令 dshcabin。")
	_paragraph(box, "宿主在电脑上：地址填电脑的局域网 IP（例如 192.168.1.10），端口填宿主监听的端口，口令填宿主给的 token。")

	var host_row := _row(box, "地址")
	_host = LineEdit.new()
	_host.text = VadsLink.manual_host if VadsLink.manual_host != "" else VadsLink.target_host
	_host.placeholder_text = "127.0.0.1"
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_row.add_child(_host)

	var port_row := _row(box, "端口")
	_port = SpinBox.new()
	_port.min_value = 1
	_port.max_value = 65535
	_port.value = VadsLink.manual_port if VadsLink.manual_port > 0 else VadsLink.target_port
	_port.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(_port)

	var name_row := _row(box, "她的名字")
	_name_field = LineEdit.new()
	_name_field.text = VadsLink.fish_name_custom
	_name_field.placeholder_text = "留空 = 用宿主给的名字，再没有就是「肥鱼」"
	_name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 名字这种一改就该生效：失焦/回车立刻应用，不必等「保存并重连」
	_name_field.focus_exited.connect(_apply_name)
	_name_field.text_submitted.connect(func(_t): _apply_name())
	name_row.add_child(_name_field)

	var token_row := _row(box, "口令")
	_token = LineEdit.new()
	_token.text = VadsLink.manual_token if VadsLink.manual_token != "" else "dshcabin"
	_token.placeholder_text = "token"
	_token.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	token_row.add_child(_token)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color("426b87"))
	box.add_child(_status)
	_refresh_status()

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiScale.px(12))
	box.add_child(buttons)
	var save := Button.new()
	save.text = "保存并重连"
	save.pressed.connect(_save)
	buttons.add_child(save)
	var reset := Button.new()
	reset.text = "恢复默认"
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	var test := Button.new()
	test.text = "测试一下"
	test.pressed.connect(func():
		_status.text = "正在测试…"
		var result: Dictionary = await VadsLink.probe()
		_status.text = str(result.get("text", "")))
	buttons.add_child(test)

	var log_title := Label.new()
	log_title.text = "最近发生了什么"
	log_title.add_theme_color_override("font_color", Color("6e5a48"))
	box.add_child(log_title)
	var log_label := Label.new()
	log_label.text = VadsLink.link_log() if VadsLink.link_log() != "" else "（还没有记录）"
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.custom_minimum_size.x = UiScale.px(700)
	log_label.add_theme_color_override("font_color", Color("493c30"))
	log_label.add_theme_font_size_override("font_size", UiScale.px(14))
	box.add_child(log_label)
	var copy_log := Button.new()
	copy_log.text = "复制连接日志"
	copy_log.pressed.connect(func():
		DisplayServer.clipboard_set("【小屋世界连接日志】\n" + VadsLink.link_log())
		_status.text = "日志已复制，可以直接发给开发者。")
	box.add_child(copy_log)
	ok_button_text = "关闭"
	var ok := get_ok_button()
	if ok != null:
		ok.add_theme_color_override("font_color", Color("493c30"))
		ok.add_theme_color_override("font_disabled_color", Color("493c30"))
		ok.add_theme_color_override("font_focus_color", Color("493c30"))
		ok.add_theme_stylebox_override("normal", _box(Color("fff4dc"), Color("a96f3b")))


func _row(parent: Node, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiScale.px(10))
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = UiScale.px(90)
	row.add_child(label)
	return row


func _paragraph(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = UiScale.px(680)
	label.add_theme_color_override("font_color", Color("6e5a48"))
	parent.add_child(label)


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(UiScale.px(2))
	sb.set_corner_radius_all(UiScale.px(4))
	sb.set_content_margin_all(UiScale.px(10))
	return sb


func _refresh_status() -> void:
	if VadsLink.connected:
		_status.text = "已连上：%s（%s）" % [VadsLink.host_name, VadsLink.target_host]
	else:
		var why: String = VadsLink.last_problem
		if why.is_empty():
			_status.text = "未连上，正在试 %s:%d。" % [VadsLink.target_host, VadsLink.target_port]
		else:
			_status.text = "未连上：%s。游戏每 2 秒会再试。" % why


func _apply_name() -> void:
	if _name_field == null:
		return
	if _name_field.text.strip_edges() == VadsLink.fish_name_custom:
		return
	VadsLink.set_fish_name(_name_field.text)
	_status.text = "她的名字已改成「%s」" % VadsLink.fish_name


func _save() -> void:
	var host := _host.text.strip_edges()
	if host.is_empty():
		host = "127.0.0.1"
	VadsLink.set_fish_name(_name_field.text)
	VadsLink.apply_endpoint(host, int(_port.value), _token.text)
	_status.text = "已保存，正在重连 %s:%d …" % [host, int(_port.value)]
	await get_tree().create_timer(1.2).timeout
	_refresh_status()


func _reset() -> void:
	VadsLink.clear_endpoint()
	_host.text = "127.0.0.1"
	_port.value = 18791
	_token.text = "dshcabin"
	_status.text = "已恢复默认（127.0.0.1:18791）。"
