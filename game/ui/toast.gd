class_name Toast
extends PanelContainer
## 一闪而过的提示条：连上/断线这种「刚发生的事」用它，不拦操作、不抢焦点。

const HOLD := 2.4
const FADE := 0.3

var _label: Label


static func pop(root: Node, text: String, accent: Color = Color("8fd6a8")) -> void:
	if root == null or not root.is_inside_tree():
		return
	var layer := root.get_node_or_null("ToastLayer") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "ToastLayer"
		layer.layer = 40
		root.add_child(layer)
	var toast := Toast.new()
	toast._build(text, accent)
	layer.add_child(toast)
	toast._play()


func _build(text: String, accent: Color) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fffaf0")
	style.border_color = accent
	style.set_border_width_all(UiScale.px(3))
	style.set_corner_radius_all(UiScale.px(10))
	style.set_content_margin_all(UiScale.px(14))
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = UiScale.px(6)
	add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiScale.px(10))
	add_child(row)

	var dot := ColorRect.new()
	dot.color = accent
	dot.custom_minimum_size = Vector2(UiScale.px(12), UiScale.px(12))
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)

	_label = Label.new()
	_label.text = text
	_label.add_theme_color_override("font_color", Color("493c30"))
	_label.add_theme_font_size_override("font_size", UiScale.px(19))
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])
	_label.add_theme_font_override("font", font)
	row.add_child(_label)


func _play() -> void:
	modulate.a = 0.0
	await get_tree().process_frame
	var view := get_viewport_rect().size
	position = Vector2(floorf((view.x - size.x) * 0.5), floorf(view.y - size.y - UiScale.px(96)))
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE)
	tween.tween_interval(HOLD)
	tween.tween_property(self, "modulate:a", 0.0, FADE)
	tween.tween_callback(queue_free)
