class_name UiScale
extends Node
## 手机端 UI 放大：画布仍然是 1920x1080，只把 Control 的字号按系数放大，
## 手绘像素 HUD（hud.gd 的 draw_string）不动，避免把像素画布撑破。
## 桌面上系数是 1.0，等于什么都不做；可用环境变量 CABIN_UI_SCALE 覆盖，方便在电脑上预览手机效果。

const DESKTOP := 1.0
const MOBILE := 1.5

static var _factor := -1.0

static func factor() -> float:
	if _factor < 0.0:
		var k := MOBILE if OS.has_feature("mobile") else DESKTOP
		var env := OS.get_environment("CABIN_UI_SCALE")
		if env.is_valid_float() and float(env) > 0.05:
			k = float(env)
		_factor = k
	return _factor


static func active() -> bool:
	return factor() > DESKTOP + 0.01


static func set_factor(value: float) -> void:
	_factor = clampf(value, 1.0, 2.0)



## 把 ScrollContainer 的滚动条改成细纸色——引擎默认是半透明灰条，压在纸色面板上很脏
static func style_scrollbar(scroll: ScrollContainer, thickness := 9.0) -> void:
	if scroll == null:
		return
	# 引擎默认给 ScrollContainer 铺了一层半透明深灰底，纸色面板上很显眼，直接置空
	scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var bar := scroll.get_v_scroll_bar()
	if bar == null:
		return
	bar.custom_minimum_size.x = UiScale.px(thickness)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("efe2c6")
	track.set_corner_radius_all(UiScale.px(4))
	bar.add_theme_stylebox_override("scroll", track)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("c9a97a")
	grab.set_corner_radius_all(UiScale.px(4))
	bar.add_theme_stylebox_override("grabber", grab)
	var grab_hot := grab.duplicate() as StyleBoxFlat
	grab_hot.bg_color = Color("b08d5f")
	bar.add_theme_stylebox_override("grabber_highlight", grab_hot)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hot)
## 给独立的 VScrollBar（手工放到左边的那种）上纸色
static func style_bar(bar: VScrollBar, thickness := 9.0) -> void:
	if bar == null:
		return
	bar.custom_minimum_size.x = UiScale.px(thickness)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("efe2c6")
	track.set_corner_radius_all(UiScale.px(4))
	bar.add_theme_stylebox_override("scroll", track)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("c9a97a")
	grab.set_corner_radius_all(UiScale.px(4))
	bar.add_theme_stylebox_override("grabber", grab)
	var hot := grab.duplicate() as StyleBoxFlat
	hot.bg_color = Color("b08d5f")
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)

## 手机上点按给一下短震动：这个项目没有任何音频，触屏下没反馈会觉得「没点上」。
static func tap_feedback() -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(25)


static func px(value: float) -> int:
	return maxi(1, int(round(value * factor())))


var _pending: Array = []


func install() -> void:
	if not active():
		return
	get_tree().node_added.connect(_on_added)
	_scan(get_tree().root)


func _on_added(node: Node) -> void:
	if node is Control and not node.has_meta("ui_scaled"):
		_pending.append(node)


func _process(_delta: float) -> void:
	if _pending.is_empty():
		return
	var batch := _pending
	_pending = []
	for node in batch:
		if is_instance_valid(node):
			_scale(node)


func _scan(root: Node) -> void:
	if root is Control:
		_scale(root)
	for child in root.get_children():
		_scan(child)


func _scale(control: Control) -> void:
	if not is_instance_valid(control) or control.has_meta("ui_scaled"):
		return
	control.set_meta("ui_scaled", true)
	var theme := control.theme
	if theme != null and not theme.has_meta("ui_scaled"):
		theme.set_meta("ui_scaled", true)
		if theme.default_font_size > 0:
			theme.default_font_size = px(theme.default_font_size)
	if control.has_theme_font_size_override("font_size"):
		var size := control.get_theme_font_size("font_size")
		if size > 0:
			control.add_theme_font_size_override("font_size", px(size))
	if control is BaseButton or control is LineEdit or control is SpinBox or control is OptionButton:
		var floor_height := 34.0 * factor()
		if control.custom_minimum_size.y > 0.0 and control.custom_minimum_size.y < floor_height:
			control.custom_minimum_size.y = floor_height
	if control is BaseButton and not control.has_meta("ui_haptic"):
		control.set_meta("ui_haptic", true)
		control.pressed.connect(tap_feedback)
