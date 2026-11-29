class_name FeedbackPanel
extends AcceptDialog
## 给开发者留言。没有服务器，所以走三条路：存一份到 user://feedback/、复制到剪贴板（贴到微信/QQ 就能发）、
## 如果此刻正连着机器人软件（VadsLink），再顺手发一条 feedback 帧过去，宿主想收就能收。

const GROUP := "1132074689"
const GROUP_URL := "mqqapi://card/show_pslcard?src_type=internal&version=1&uin=1132074689&card_type=group&source=qrcode"

var _text: TextEdit
var _contact: LineEdit
var _status: Label


func _ready() -> void:
	title = "给开发者留言"
	var canvas := get_tree().root.get_visible_rect().size
	var box_size := Vector2i(
		mini(UiScale.px(900), int(canvas.x * 0.9)),
		mini(UiScale.px(760), int(canvas.y * 0.86)))
	size = box_size
	min_size = Vector2i(mini(UiScale.px(640), box_size.x), mini(UiScale.px(480), box_size.y))

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])
	var theme_of := Theme.new()
	theme_of.default_font = font
	theme_of.default_font_size = UiScale.px(17)
	# 这扇窗是引擎默认的深色主题，不覆盖颜色的话纸色底上会看不见字
	theme_of.set_color("font_color", "Label", Color("493c30"))
	theme_of.set_color("font_color", "Button", Color("493c30"))
	theme_of.set_color("font_hover_color", "Button", Color("1f2a4d"))
	theme_of.set_color("font_pressed_color", "Button", Color("1f2a4d"))
	theme_of.set_color("font_disabled_color", "Button", Color("9c8a72"))
	theme_of.set_color("font_focus_color", "Button", Color("1f2a4d"))
	theme_of.set_stylebox("normal", "Button", _box(Color("fff4dc"), Color("a96f3b")))
	theme_of.set_stylebox("hover", "Button", _box(Color("ffe9c4"), Color("a96f3b")))
	theme_of.set_stylebox("pressed", "Button", _box(Color("f6e6c8"), Color("7a4a26")))
	theme_of.set_stylebox("normal", "TextEdit", _box(Color("fff4dc"), Color("d0b98d")))
	theme_of.set_stylebox("focus", "TextEdit", _box(Color("fffaf0"), Color("426b87")))
	theme_of.set_stylebox("normal", "LineEdit", _box(Color("fff4dc"), Color("d0b98d")))
	theme_of.set_stylebox("focus", "LineEdit", _box(Color("fffaf0"), Color("426b87")))
	theme_of.set_color("font_color", "TextEdit", Color("493c30"))
	theme_of.set_color("font_placeholder_color", "TextEdit", Color("9c8a72"))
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

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(scroll)
	TouchScroll.attach(scroll)
	UiScale.style_scrollbar(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiScale.px(10))
	scroll.add_child(box)

	_paragraph(box, "想改什么、哪里别扭、遇到什么问题，写下来；点下面的按钮会复制到剪贴板，粘到 QQ 里发出去就行。")

	# QQ 群：可以直接进群说，发截图、催进度、看别人提过什么
	var group_box := PanelContainer.new()
	var group_style := StyleBoxFlat.new()
	group_style.bg_color = Color("fff4dc")
	group_style.border_color = Color("426b87")
	group_style.set_border_width_all(UiScale.px(2))
	group_style.set_corner_radius_all(UiScale.px(6))
	group_style.set_content_margin_all(UiScale.px(12))
	group_box.add_theme_stylebox_override("panel", group_style)
	box.add_child(group_box)

	var group_column := VBoxContainer.new()
	group_column.add_theme_constant_override("separation", UiScale.px(8))
	group_box.add_child(group_column)

	var group_title := Label.new()
	group_title.text = "也可以直接进 QQ 群说：%s" % GROUP
	group_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	group_title.add_theme_color_override("font_color", Color("1f2a4d"))
	group_column.add_child(group_title)

	var group_hint := Label.new()
	group_hint.text = "群里能发截图、能催进度，也能看到别人提过什么。手机没装 QQ 的话，复制群号去 QQ 里搜。"
	group_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	group_hint.custom_minimum_size.x = UiScale.px(680)
	group_hint.add_theme_color_override("font_color", Color("6e5a48"))
	group_column.add_child(group_hint)

	var group_row := HBoxContainer.new()
	group_row.add_theme_constant_override("separation", UiScale.px(12))
	group_column.add_child(group_row)
	var copy_group := Button.new()
	copy_group.text = "复制群号"
	copy_group.pressed.connect(_copy_group)
	group_row.add_child(copy_group)
	var open_group := Button.new()
	open_group.text = "打开 QQ 加群"
	open_group.pressed.connect(_open_group)
	group_row.add_child(open_group)

	_text = TextEdit.new()
	_text.placeholder_text = "例如：小屋里的挂钟点不动 / 家具工坊第二步滑不动 / 字号能不能再大一点"
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.custom_minimum_size = Vector2(box_size.x - UiScale.px(120), UiScale.px(150))
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_text)

	var contact_row := HBoxContainer.new()
	contact_row.add_theme_constant_override("separation", UiScale.px(10))
	box.add_child(contact_row)
	var contact_label := Label.new()
	contact_label.text = "怎么联系你（可留空）"
	contact_row.add_child(contact_label)
	_contact = LineEdit.new()
	_contact.placeholder_text = "QQ / 微信 / 随便什么"
	_contact.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contact_row.add_child(_contact)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color("426b87"))
	box.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiScale.px(12))
	box.add_child(buttons)
	var send := Button.new()
	send.text = "复制并保存"
	send.pressed.connect(_submit)
	buttons.add_child(send)

	ok_button_text = "算了"
	var ok := get_ok_button()
	if ok != null:
		ok.add_theme_color_override("font_color", Color("493c30"))
		ok.add_theme_color_override("font_hover_color", Color("1f2a4d"))
		ok.add_theme_stylebox_override("normal", _box(Color("fff4dc"), Color("a96f3b")))
		ok.add_theme_stylebox_override("hover", _box(Color("ffe9c4"), Color("a96f3b")))
		ok.add_theme_color_override("font_disabled_color", Color("493c30"))
		ok.add_theme_color_override("font_focus_color", Color("493c30"))
		ok.disabled = false


func _copy_group() -> void:
	DisplayServer.clipboard_set(GROUP)
	_status.text = "群号 %s 已复制，去 QQ 里搜索就能加。" % GROUP


func _open_group() -> void:
	OS.shell_open(GROUP_URL)
	_status.text = "如果没跳转，就用「复制群号」去 QQ 里搜 %s。" % GROUP


func _paragraph(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = UiScale.px(700)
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


func _submit() -> void:
	var body := _text.text.strip_edges()
	if body.is_empty():
		_status.text = "先写两句再点。"
		return
	var meta := _machine_line()
	var contact := _contact.text.strip_edges()
	var payload := "【小屋世界 建议】(QQ 群 %s)\n%s\n\n——\n%s" % [GROUP, body, meta]
	if contact != "":
		payload += "\n联系方式：" + contact

	DirAccess.make_dir_recursive_absolute("user://feedback")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://feedback/feedback-%s.txt" % stamp
	var file := FileAccess.open(path, FileAccess.WRITE)
	var saved := file != null
	if saved:
		file.store_string(payload)
		file.close()

	DisplayServer.clipboard_set(payload)
	if VadsLink.connected:
		VadsLink.send({"type": "feedback", "text": body, "meta": meta})

	_status.text = "已复制到剪贴板。粘到微信或 QQ 里发出去就行。" + ("" if saved else "（本机那份没存上，但不影响复制）")
	_text.text = ""


func _machine_line() -> String:
	var parts := PackedStringArray()
	parts.append("版本 " + str(ProjectSettings.get_setting("application/config/version", "1.7")))
	parts.append(OS.get_name())
	var model := OS.get_model_name()
	if model != "" and model != "GenericDevice":
		parts.append(model)
	parts.append(OS.get_version())
	var view := get_tree().root.get_visible_rect().size
	parts.append("%d×%d" % [int(view.x), int(view.y)])
	parts.append("界面缩放 %d%%" % int(round(UiScale.factor() * 100.0)))
	return " · ".join(parts)
