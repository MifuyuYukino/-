class_name TouchScroll
extends Node
## 手机上没有滚轮，Godot 4 的 ScrollContainer 也不处理 InputEventScreenDrag（实测拖了不动），
## 所以这里手工接管：手指在某个 ScrollContainer 里拖动就滚它，带一点惯性。
## 用法：TouchScroll.attach(scroll) —— 挂一个子节点，事件走它所在的那棵窗口树（对话框也能收到）。

const DEADZONE := 12.0
const FLING_MIN := 260.0
const FLING_FRICTION := 2400.0

var _scroll: ScrollContainer
var _tracking := false
var _moved := false
var _touch_y := 0.0
var _leftover := 0.0
var _velocity := 0.0
var _last_usec := 0
var _fling := 0.0


static func attach(scroll: ScrollContainer) -> TouchScroll:
	for child in scroll.get_children():
		if child is TouchScroll:
			return child
	var node := TouchScroll.new()
	node.name = "TouchScroll"
	node._scroll = scroll
	scroll.add_child(node)
	return node


func _ready() -> void:
	if _scroll == null:
		_scroll = get_parent() as ScrollContainer
	set_process(true)


func _process(delta: float) -> void:
	if absf(_fling) < 1.0:
		_fling = 0.0
		return
	var bar := _scroll.get_v_scroll_bar()
	var step := _fling * delta
	var before := _scroll.scroll_vertical
	_scroll.scroll_vertical += int(round(step))
	_leftover += step - round(step)
	if absf(_leftover) >= 1.0:
		_scroll.scroll_vertical += int(_leftover)
		_leftover -= int(_leftover)
	if _scroll.scroll_vertical == before or _scroll.scroll_vertical <= 0 or _scroll.scroll_vertical >= int(bar.max_value - bar.page):
		_fling = 0.0
	_leftover = fmod(_leftover, 1.0)
	_fling = move_toward(_fling, 0.0, FLING_FRICTION * delta)


func _input(event: InputEvent) -> void:
	if _scroll == null or not is_instance_valid(_scroll) or not _scroll.is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _can_scroll() and _scroll.get_global_rect().has_point(event.position):
				_tracking = true
				_moved = false
				_fling = 0.0
				_touch_y = event.position.y
				_leftover = 0.0
				_velocity = 0.0
				_last_usec = Time.get_ticks_usec()
		else:
			if _tracking and _moved and absf(_velocity) > FLING_MIN:
				_fling = -_velocity
			_tracking = false
			_moved = false
	elif event is InputEventScreenDrag and _tracking:
		if not _moved:
			if absf(event.position.y - _touch_y) < DEADZONE:
				return
			_moved = true
		var now := Time.get_ticks_usec()
		var span := maxf(1.0, float(now - _last_usec) / 1000000.0)
		_velocity = -event.relative.y / span
		_last_usec = now
		_apply_scroll(-event.relative.y)
		get_viewport().set_input_as_handled()


func _apply_scroll(distance: float) -> void:
	_leftover += distance
	var step := int(_leftover)
	if step == 0:
		return
	_leftover -= step
	var bar := _scroll.get_v_scroll_bar()
	var limit := int(bar.max_value - bar.page)
	_scroll.scroll_vertical = clampi(_scroll.scroll_vertical + step, 0, maxi(0, limit))


func _can_scroll() -> bool:
	var bar := _scroll.get_v_scroll_bar()
	return bar != null and bar.max_value - bar.page > 1.0
