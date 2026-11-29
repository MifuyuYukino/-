class_name ManualPanel
extends AcceptDialog
## 一份完整的教程：玩法 + 宿主对接 + 常见问题，合成一页。
## 底部「复制全文」给出去的是一份 Markdown，扔给 Claude / DSH 就能直接照着实现协议。

var _font := SystemFont.new()


func _ready() -> void:
	title = "教程 · 对接说明"
	var canvas := get_tree().root.get_visible_rect().size
	var box := Vector2i(mini(UiScale.px(1040), int(canvas.x * 0.94)), mini(UiScale.px(860), int(canvas.y * 0.92)))
	size = box
	min_size = Vector2i(mini(UiScale.px(720), box.x), mini(UiScale.px(520), box.y))

	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])
	var look := Theme.new()
	look.default_font = _font
	look.default_font_size = UiScale.px(16)
	look.set_color("font_color", "Label", Color("493c30"))
	look.set_color("font_color", "Button", Color("493c30"))
	look.set_stylebox("normal", "Button", _box(Color("fff4dc"), Color("a96f3b")))
	look.set_stylebox("hover", "Button", _box(Color("ffe9c4"), Color("a96f3b")))
	theme = look

	var sheet := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f7efde")
	paper.border_color = Color("a96f3b")
	paper.set_border_width_all(UiScale.px(3))
	paper.set_corner_radius_all(UiScale.px(8))
	paper.set_content_margin_all(UiScale.px(16))
	sheet.add_theme_stylebox_override("panel", paper)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(sheet)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiScale.px(8))
	sheet.add_child(column)

	var copy := Button.new()
	copy.text = "复制全文（整份丢给她的 DSH）"
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(_markdown())
		copy.text = "已复制，粘给它就行"
		copy.disabled = true)
	column.add_child(copy)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, mini(UiScale.px(660), box.y - UiScale.px(150)))
	column.add_child(scroll)
	TouchScroll.attach(scroll)
	UiScale.style_scrollbar(scroll)

	var doc := VBoxContainer.new()
	doc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doc.add_theme_constant_override("separation", UiScale.px(6))
	scroll.add_child(doc)

	_h(doc, "怎么玩")
	for section in TutorialPanel.SECTIONS:
		_strong(doc, str(section[0]))
		_body(doc, str(section[1]))
	_h(doc, "怎么让她的 DSH 接进来")
	for block in HostSpecPanel.BLOCKS:
		match str(block[0]):
			"h": _strong(doc, str(block[1]))
			"p": _body(doc, str(block[1]))
			"code": _code(doc, str(block[1]))
	_h(doc, "常见问题")
	for entry in Troubleshoot.ENTRIES:
		_strong(doc, str(entry[0]))
		for pair in entry[1]:
			_body(doc, "%s：%s" % [str(pair[0]), str(pair[1])])

	ok_button_text = "关闭"


func _h(parent: Node, text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiScale.px(14))
	parent.add_child(gap)
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("426b87"))
	label.add_theme_font_size_override("font_size", UiScale.px(23))
	parent.add_child(label)


func _strong(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color("1f2a4d"))
	label.add_theme_font_size_override("font_size", UiScale.px(18))
	parent.add_child(label)


func _body(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color("493c30"))
	parent.add_child(label)


func _code(parent: Node, text: String) -> void:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff4dc")
	style.border_color = Color("d0b98d")
	style.set_border_width_all(UiScale.px(1))
	style.set_corner_radius_all(UiScale.px(4))
	style.set_content_margin_all(UiScale.px(8))
	box.add_theme_stylebox_override("panel", style)
	parent.add_child(box)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_override("font", mono)
	label.add_theme_font_size_override("font_size", UiScale.px(14))
	label.add_theme_color_override("font_color", Color("2b3a64"))
	box.add_child(label)


## 给 DSH 读的那份：纯 Markdown，不夹 UI 文案
func _markdown() -> String:
	var out := PackedStringArray()
	out.append("# 鲸鱼小屋 · 移植版接入说明")
	out.append("")
	out.append("这是玩家手机上的游戏端。你（宿主）需要在本机起一个裸 TCP 服务，游戏会自己连过来。")
	out.append("按下面的顺序读就够了：先看协议，再看数据表，最后看动作和对话。")
	out.append("")
	out.append("## 一、玩法（给玩家看的，可以跳过）")
	for section in TutorialPanel.SECTIONS:
		out.append("### " + str(section[0]))
		out.append(str(section[1]))
		out.append("")
	out.append("## 二、协议与数据（实现用）")
	for block in HostSpecPanel.BLOCKS:
		match str(block[0]):
			"h": out.append("### " + str(block[1]))
			"p": out.append(str(block[1]))
			"code": out.append("```json"); out.append(str(block[1])); out.append("```")
	out.append("")
	out.append("## 三、常见问题")
	for entry in Troubleshoot.ENTRIES:
		out.append("### " + str(entry[0]))
		for pair in entry[1]:
			out.append("- **%s**：%s" % [str(pair[0]), str(pair[1])])
		out.append("")
	return "\n".join(out)


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(UiScale.px(2))
	sb.set_corner_radius_all(UiScale.px(4))
	sb.set_content_margin_all(UiScale.px(8))
	return sb
