extends Control
## Builds the game: background, rooms, residents and interface. Everything else lives in its own entity.
## Test mode (no clicks needed): -- --seconds N --trace file --shot file --scene id --data folder

const NAVY := Color("1f2a4d")
const NAVY_L := Color("232f55")
const WAVE := Color("2b3a64")

var rooms := {}
var characters: Array[Character] = []
var follow := 0
var view_scene := "qianxia-home"

var _hud: Hud
var _settings: Control ## WorldSettings, or the 1.0 panel when the settings-ui module is off (core/features.gd)
var _display: FixedWindow
var _landscape: Landscape
var _petals: CPUParticles2D
var _view: Control
var _dock: Dock
var _arcade: ArcadePanel
var _arcade_show := false
var observing := false
## 鍙充晶鏍忔敹璧凤紙椤舵爮銆屾敹璧蜂晶鏍忋€嶅垏锛夛紝鏀惰捣鍚庢埧闂村崰婊℃暣瀹?
var dock_collapsed := false
## 椤舵爮鏀舵垚涓€鏋氥€岃彍鍗曘€?
var nav_collapsed := false
## 涓婃鎵€鍦ㄧ殑鎴块棿锛屼笅娆℃墦寮€鍥炲埌杩欓噷
var saved_scene := ""
## 宸茬粡鐪嬭繃鏇存柊鍏憡鐨勭増鏈彿
var seen_version := ""
## 鐣岄潰鏄惁鏃犺鐜鍏夛紙澶滈噷鐣岄潰淇濇寔鏄庝寒锛?
var hud_lit := true
## HUD 鏀惧湪鐙珛鐨?CanvasLayer 閲岋細鎴块棿鐨勫厜鐓?澶╂皵灞傛槸鎴块棿鐢诲竷鍐呯殑 backbuffer锛岀湅涓嶈杩欏眰锛岀晫闈篃灏变笉浼氳鏌撹壊锛屼篃涓嶄細鍙嶈繃鏉ユ妸灞嬪瓙寮勯粦
var _hud_layer: CanvasLayer
## 瀵硅瘽闈㈡澘鐨勫浘灞傦細蹇呴』鍦?HUD 涔嬩笂锛屽惁鍒?HUD 鐨勬寜閽細鍘嬪湪瀵硅瘽妗嗕笂锛岀偣鍑讳篃浼氳 HUD 鎶㈣蛋
var _ui_layer: CanvasLayer
## 鍙虫爮鍥惧眰锛氬繀椤诲帇鍦?HUD 涔嬩笂锛屽惁鍒欑偣鍑讳細琚?HUD 鍚冩帀
var _dock_layer: CanvasLayer
## 家具编辑器的图层（在 HUD/右栏之上）
var _editor_layer: CanvasLayer
## 灞忓箷甯镐寒锛氱帺鐨勬椂鍊欎笉鑷姩鐔勫睆锛堢唲灞忎細璁╃郴缁熸妸杩涚▼鎸傝捣锛岃繛鎺ュ氨鏂簡锛?
var keep_screen_on := false
## 濂硅嚜宸辩収椤捐嚜宸辩殑妫€鏌ラ棿闅旓紙楗夸簡/娓翠簡浼氫粠鍖呴噷鎵惧悆鐨勶紱鍖呴噷娌℃湁灏辫鍦ㄥ績涓婏級
var _care_timer := 20.0
## 姝ｅ湪鏇胯皝鍘讳拱涓滆タ锛坅ctor -> 鍟嗗搧 id锛?
var _buy_pending := {}
## 已经通知过她"你饿了/渴了"的时间（actor -> ms），等她决定
var _need_pending := {}
## 姣忎釜浣忔埛闂蹭簡澶氫箙锛堢锛夛細闂插お涔呭氨鑷繁鎵剧偣浜嬪仛
var _idle_timers := {}
## 鍋氬畬浜嬫儏涔嬪悗瑕佷富鍔ㄨ鐨勯偅鍙ワ紙鍒扮偣鍐嶇敱濂?寮€鍙?锛?
var _pending_say := {}
## 玩家最后一次说话 / 她最后一次留言的时间
var _last_player_at := 0.0
## 宸茬粡闂ス"瑕佷笉瑕佽鐐逛粈涔?鐨勮姹傦細id -> {at, fallback, actor}
var _asked_her := {}
var _last_note_at := 0.0
var _last_activity_label := ""
var _note_timer := 30.0
## 杩炴帴鐘舵€佸彉鍖栨椂寮规彁绀虹敤
var _chat: Control
var _link_was := false
var _link_drop_toast_armed := false
var _stage: Node2D
var _room_camera:Node
var _restaurant:Node
var _home_editor:Control
var _home_editor_notice:AcceptDialog
var _map_editor:Control ## separate map editor, opened from Settings (see ui/map_editor.gd)
var _map_notice:AcceptDialog

var _test_seconds := -1.0
var _trace_file: FileAccess
var _shot := ""
var _test_scene := ""
var _test_poke := ""
var _test_pick := -1
var _test_clock := 0.0
var _next_log := 0.0


func _ready() -> void:
	if "--home-editor" in OS.get_cmdline_user_args():
		get_tree().call_deferred("change_scene_to_file", "res://ui/home_editor.tscn")
		return
	if "--map-cli" in OS.get_cmdline_user_args(): ## AI / script map commands, no window needed (core/map_commands.gd, docs/MAP-AI-COMMANDS.md)
		get_tree().quit(load("res://core/map_commands.gd").cli(OS.get_cmdline_user_args()))
		return
	if "--map-editor" in OS.get_cmdline_user_args(): ## standalone map editor (also used by tests)
		get_tree().call_deferred("change_scene_to_file", "res://ui/map_editor.tscn")
		return
	load("res://core/resident_registry.gd").restore()
	var ui_scale := UiScale.new()
	ui_scale.name = "UiScale"
	add_child(ui_scale)
	ui_scale.install()
	WorldData.resident_registered.connect(_resident_registered)
	WorldData.resident_removed.connect(_resident_removed)
	WorldData.resident_named.connect(func(_key):_hud.queue_redraw();_layout())
	_display = FixedWindow.new()
	add_child(_display)
	get_window().title = "小屋世界"
	if not WorldData.scenes.has(view_scene): view_scene = str(Residents.people()[0]["start"][0])
	_load_ui_state()
	_read_arguments()
	if saved_scene != "" and WorldData.scenes.has(saved_scene):
		view_scene=saved_scene
	if _test_scene!="" and WorldData.scenes.has(_test_scene):
		view_scene=_test_scene;follow=-1
	_build_background()
	_landscape = Landscape.new()
	add_child(_landscape)
	_build_petals()
	# HUD 鏀捐繘鐙珛 CanvasLayer锛氭埧闂寸殑鍏夌収/澶╂皵鏄埧闂寸敾甯冨唴鐨?backbuffer 鍙犲姞锛?
	# 鐪嬩笉瑙佽繖涓浘灞傦紝鐣岄潰涓嶄細琚煋鑹诧紝涔熶笉浼氬洜涓烘姮楂樺眰绾ф妸灞嬪瓙寮勯粦銆?
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "HudLayer"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	# 瀵硅瘽闈㈡澘鍗曠嫭涓€灞傦細HUD 鍦?10锛屽畠蹇呴』鍦?HUD 涔嬩笂锛?
	# 鍚﹀垯椤舵爮鎸夐挳浼氬帇鍦ㄥ璇濇涓婏紝鐐瑰嚮涔熶細琚?HUD 鎶㈣蛋锛堣〃鐜颁负鐐瑰摢閮借"娌℃湁鍙互鐐逛笢瑗?锛?
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UiLayer"
	_ui_layer.layer = 15
	add_child(_ui_layer)

	# 鍙虫爮涔熻鍦?HUD 涔嬩笂锛欻UD 閾烘弧鍏ㄥ睆涓?MOUSE_FILTER_STOP锛?
	# 涓嶇劧鍙充晶鐨勭偣鍑诲叏琚畠鍚冩帀锛岀偣鏍囩/鍗＄墖閮芥病鍙嶅簲銆?
	_dock_layer = CanvasLayer.new()
	_dock_layer.name = "DockLayer"
	_dock_layer.layer = 12
	add_child(_dock_layer)
	_editor_layer = CanvasLayer.new()
	_editor_layer.name = "EditorLayer"
	# 家具编辑器要盖在自己的顶栏/侧栏之上，不然它的标题和工具条会被游戏 HUD 压住
	_editor_layer.layer = 30
	add_child(_editor_layer)

	_hud = Hud.new()
	_hud.dock_collapsed = dock_collapsed
	_hud.nav_collapsed = nav_collapsed
	_hud_layer.add_child(_hud)
	_hud.scene_picked.connect(_on_scene_picked)
	_hud.dock_toggle.connect(_on_dock_toggle)
	_hud.nav_toggle.connect(_on_nav_toggle)
	_hud.character_picked.connect(_on_character_picked)
	_hud.follow_picked.connect(_on_follow_picked)
	_hud.room_clicked.connect(_on_room_clicked)
	VadsLink.connection_changed.connect(_on_link_changed)
	_hud.chat_picked.connect(_toggle_chat)
	_view = Control.new()
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_stage = Node2D.new()
	_view.add_child(_stage)
	_room_camera=load("res://entities/room_camera.gd").new()
	add_child(_room_camera)
	_room_camera.setup(self)
	_dock = Dock.new()
	if _dock_layer != null:
		_dock_layer.add_child(_dock)
	else:
		add_child(_dock)
	_arcade = ArcadePanel.new()
	add_child(_arcade)
	for id in WorldData.available_order():
		var room := Room.new()
		room.setup(id)
		_stage.add_child(room)
		rooms[id] = room
	for person in Residents.people():
		_make_character(person["key"], person["name"], person["art"])
	for c in characters:
		c.wake()
	for resident in characters:
		resident.neighbours = characters
	_hud.characters = characters
	if WorldData.scenes.has("world-restaurant"):
		_restaurant=load("res://entities/restaurant_service.gd").new()
		add_child(_restaurant);_restaurant.setup(self)
	_settings = WorldSettings.new() if Features.on("settings-ui") else load("res://ui/classic/settings_panel_1_0.gd").new()
	_settings.display = _display
	var settings_layer:=CanvasLayer.new();settings_layer.name="SettingsLayer";settings_layer.layer=20;add_child(settings_layer)
	settings_layer.add_child(_settings)
	_hud.settings_picked.connect(_settings.open)
	_settings.furniture_requested.connect(_open_home_editor)
	if _settings.has_signal("chat_requested"): _settings.connect("chat_requested", _toggle_chat)
	if _settings.has_signal("hud_light_changed"): _settings.connect("hud_light_changed", _on_hud_light)
	if _settings.has_signal("keep_screen_changed"): _settings.connect("keep_screen_changed", _on_keep_screen)
	if "hud_lit" in _settings: _settings.hud_lit = hud_lit
	if _settings.has_signal("map_requested"):_settings.connect("map_requested",_open_map_editor)
	_settings.refresh_requested.connect(func():SharedFeed.poll();_dock.refresh())
	_settings.observe_requested.connect(func():observing=not observing;_layout())
	SharedFeed.presence_changed.connect(_on_presence)
	Actions.phase_started.connect(_on_action_phase)
	Actions.action_ended.connect(_on_action_ended)
	VadsLink.walk_ordered.connect(_on_walk_ordered)
	VadsLink.places_requested.connect(func(frame): _send_places(str(frame.get("actor", ""))))
	VadsLink.sit_ordered.connect(_on_sit_ordered)
	VadsLink.connection_changed.connect(func(on: bool):
		if on:
			for c in characters:
				c.report_position())
	SharedFeed.poll()
	resized.connect(_layout)
	_show_room(view_scene)
	_layout()
	_warm_room_art.call_deferred()
	_prepare_chat()
	_maybe_show_notes.call_deferred()
	if "--open-layout" in OS.get_cmdline_user_args():
		follow=-1;_show_room(HomeGrid.requested_scene());_open_home_editor()


func _open_home_editor() -> void:
	if is_instance_valid(_home_editor):
		_home_editor.request_exit()
		return
	if view_scene not in ["xiaojingyu-home","world-arcade","world-restaurant","qianxia-park","qianxia-shop"] and not HomeGrid.definitions.has(view_scene):
		_home_editor_message("请先切换到公园、小卖部、小鲸鱼家、电玩城或餐厅，再按 F6 布置家具。")
		return
	_settings.close()
	HomeGrid.choose(view_scene);HomeGrid.load_saved()
	_home_editor=load("res://ui/home_editor.tscn").instantiate()
	_home_editor.embedded=true
	_home_editor.saved_layout.connect(_apply_home_layout)
	_home_editor.exit_requested.connect(_close_home_editor)
	_view.hide()
	if _hud != null:
		_hud.visible = false
	if _dock != null:
		_dock.visible = false
	if _editor_layer != null:
		_editor_layer.add_child(_home_editor)
	else:
		add_child(_home_editor)

## Map editor: independent of the furniture editor. Finds the roomkit folder from --roomkit, or next to the project / executable.
func _roomkit_dir() -> String:
	var args:=OS.get_cmdline_user_args();var i:=args.find("--roomkit")
	if i>=0 and i+1<args.size():return args[i+1]
	for base in [ProjectSettings.globalize_path("res://").path_join("../roomkit"),OS.get_executable_path().get_base_dir().path_join("roomkit"),OS.get_executable_path().get_base_dir().get_base_dir().path_join("roomkit"),OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir().path_join("roomkit")]:
		if DirAccess.dir_exists_absolute(str(base).path_join("rooms")):return str(base).simplify_path()
	return ""

func _open_map_editor() -> void:
	if is_instance_valid(_map_editor):
		_map_editor.request_exit()
		return
	## The new map editor (phase 3, docs/MAP-EDITOR-DESIGN.md) needs no roomkit folder: it saves maps in its own folder.
	_settings.close()
	_map_editor=load("res://ui/map_editor.tscn").instantiate()
	_map_editor.embedded=true;_map_editor.scene_hint=view_scene
	_map_editor.exit_requested.connect(_close_map_editor)
	_view.hide()
	add_child(_map_editor)

func _close_map_editor() -> void:
	if not is_instance_valid(_map_editor):return
	_map_editor.hide();_map_editor.set_process_input(false);_map_editor.queue_free()
	_map_editor=null
	_view.show()
	_layout()

func _close_home_editor() -> void:
	if not is_instance_valid(_home_editor):return
	_home_editor.hide();_home_editor.set_process_input(false);_home_editor.queue_free()
	_home_editor=null
	_view.show()
	if _hud != null:
		_hud.visible = true
	_layout()
func _apply_home_layout(value:Dictionary) -> void:
	var id:String=value.scene
	if id=="world-restaurant" and _restaurant!=null:
		for actor in _restaurant.jobs.keys():_restaurant.cancel(actor,"餐厅布置已更新，请重新安排；已拿到的菜留在背包")
	var previous:Dictionary=WorldData.scenes[id]
	HomeGrid.apply(value)
	var old:Room=rooms[id]
	var replacement:=Room.new();replacement.setup(id);_stage.add_child(replacement)
	rooms[id]=replacement
	for c in characters:
		c._home=Residents.person(c.key).get("home",{})
		c._pieces=Residents.person(c.key).get("pieces",{})
		if c.scene_id==id:
			c.reparent(replacement,false)
			c.rebase_layout(previous)
	old.free()
	if view_scene==id:replacement.build();replacement.visible=true
	_layout()

func _home_editor_message(text:String) -> void:
	if not is_instance_valid(_home_editor_notice):
		_home_editor_notice=AcceptDialog.new();_home_editor_notice.title="甯冪疆瀹跺叿";add_child(_home_editor_notice)
	_home_editor_notice.dialog_text=text;_home_editor_notice.popup_centered()

func _unhandled_key_input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F6:
		if not WorldData.scenes.has("xiaojingyu-home"):return
		_open_home_editor();get_viewport().set_input_as_handled()

func _read_arguments() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1):
		match args[i]:
			"--seconds":
				_test_seconds = float(args[i + 1])
			"--trace":
				_trace_file = FileAccess.open(args[i + 1], FileAccess.WRITE)
			"--shot":
				_shot = args[i + 1]
			"--scene":
				_test_scene = args[i + 1]
			"--now":
				RoomLight.test_now = float(args[i + 1])
			"--weather":
				SharedFeed.weather = JSON.parse_string(args[i + 1])
			"--light-table":
				_write_light_table(args[i + 1])
			"--poke":
				_test_poke = args[i + 1]
			"--pick":
				_test_pick = int(args[i + 1])
			"--dock-collapsed":
				dock_collapsed = true
			"--nav-collapsed":
				nav_collapsed = true


## Test support: the daylight reading at every time listed in a file, to compare with VADS.
func _write_light_table(file: String) -> void:
	var times = JSON.parse_string(FileAccess.get_file_as_string(file))
	var rows: Array = []
	for t in times:
		rows.append(Daylight.reading(float(t)))
	var f := FileAccess.open(file + ".out", FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "", false, true))
	f.close()


func _build_background() -> void:
	var image := Image.create(32, 16, false, Image.FORMAT_RGB8)
	image.fill(NAVY)
	for r in range(-2, 6):
		var cy := r * 4.0 + 2.0
		var off := 8.0 if (r & 1) != 0 else 0.0
		var cx := off - 16.0
		while cx <= 32.0:
			for y in range(-8, 16):
				for x in range(-8, 24):
					var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
					if d > 8.0 or y + 0.5 > cy:
						continue
					var ring := int(d) % 3
					var c := WAVE if ring == 2 else (NAVY_L if ring == 1 else NAVY)
					var px := posmod(x, 16) * 2
					var py := posmod(y, 8) * 2
					image.fill_rect(Rect2i(px, py, 2, 2), c)
			cx += 16.0
	var back := TextureRect.new()
	back.texture = ImageTexture.create_from_image(image)
	back.stretch_mode = TextureRect.STRETCH_TILE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)


func _build_petals() -> void:
	var p := CPUParticles2D.new()
	p.amount = 40
	p.lifetime = 26.0
	p.preprocess = 26.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.35, 1.0)
	p.spread = 12.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 40.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.0
	p.color = Hud.PINK
	p.position = Vector2.ZERO
	add_child(p)
	_petals = p


func _resident_registered(key:String)->void:
	var person:=Residents.person(key)
	var id:String=person.home.scene
	if rooms.has(id):
		rooms[id].queue_free()
	var room:=Room.new();room.setup(id);_stage.add_child(room);rooms[id]=room
	if not characters.any(func(c):return c.key==key):
		var c:=_make_character(key,person.name,person.art)
		c.wake()
	else:
		for c in characters:
			if c.key==key:c._home=person.home
	for c in characters:c.neighbours=characters
	_hud.characters=characters;_hud.queue_redraw()
	if view_scene==id:_show_room(id)
	_layout()

func _resident_removed(key:String,scene:String)->void:
	if is_instance_valid(_home_editor):_close_home_editor()
	follow=-1
	if view_scene==scene:_show_room("qianxia-park")
	for c in characters.duplicate():
		if c.key==key:characters.erase(c);c.queue_free()
	for c in characters:c.neighbours=characters
	if rooms.has(scene):rooms[scene].queue_free();rooms.erase(scene)
	_hud.characters=characters;_hud.queue_redraw();_layout()

func _make_character(key: String, display_name: String, art: String) -> Character:
	var c := Character.new()
	c.setup(key, display_name, art)
	c.room_changed.connect(_on_room_changed)
	characters.append(c)
	rooms[view_scene].add_child(c) # moves to her real room as soon as she is placed
	return c


func _on_presence(presence: Dictionary) -> void:
	for c in characters:
		if presence.has(c.key):
			c.apply_presence(presence[c.key])


func _on_action_phase(actor: String, phase: String, text: String, pose: int) -> void:
	for c in characters:
		if c.key == actor:
			c.set_action(phase, text, pose)
	_hud.queue_redraw()


## 瀹夸富璁╁ス鍧愬埌鏌愪欢瀹跺叿涓婏紙body.do part:<妯″潡 id>锛?
## 濂逛細鐓ч【鑷繁锛氶ケ鑵?姘村垎浣庝簬闃堝€兼椂锛屽厛浠庡寘閲屾壘鍚冨枬锛涙病鏈夊氨鎶婂康澶磋鍑烘潵锛?
## 骞跺憡璇夊涓伙紙瀹夸富鍙互鎹璁╁ス璧板幓灏忓崠閮ㄤ拱锛夈€備互鍓嶈繖涓€姝ュ畬鍏ㄤ緷璧栧涓讳富鍔ㄦ帹锛?
## 瀹夸富娌″疄鐜般€岄渶姹傘€嶉偅鏉￠摼璺椂锛屽ス灏卞儚涓嶇煡閬撹嚜宸遍タ浜嗕竴鏍枫€?
## 濂瑰共瀹屼竴浠朵簨鍚庡埆灏卞湴鏉电潃锛氶棽澶熶箙灏辫嚜宸卞湪褰撳墠鍦烘櫙閲屾崲涓湴鏂瑰緟鐫€锛?
## 澶滈噷銆佸湪澶栭潰銆佸張娌″埆鐨勪簨 鈫?鍥炲銆備互鍓嶈繖娈垫椂闂村畬鍏ㄩ潬瀹夸富缁欐寚浠わ紝瀹夸富涓嶇灏变竴鐩寸珯鐫€銆?
## 闂蹭笅鏉ユ椂鑳藉共鐨勬椿锛歾one / 鍔ㄤ綔 / 鏁堟灉 / 澶氫箙 / 璇存硶
const ACTIVITIES := {
	"xiaojingyu-home": [
		{"zone": "xj_notes", "action": "read", "kind": "sit", "seconds": 90.0, "label": "在书桌前看了一会儿书", "category": "日常", "gain": {"calm": 6, "joy": 3, "energy": -3}},
		{"zone": "xj_draw", "action": "draw", "kind": "sit", "seconds": 120.0, "label": "在画架前画了会儿画", "category": "画画", "gain": {"joy": 8, "calm": 2, "energy": -4}, "paint": true},
		{"zone": "xj_desk", "action": "working", "kind": "sit", "seconds": 90.0, "label": "坐在电脑前忙了一阵", "category": "日常", "gain": {"joy": 4, "energy": -5}},
		{"zone": "xj_sofa", "action": "", "kind": "sit", "seconds": 80.0, "label": "窝在沙发上歇了一会儿", "category": "休息", "gain": {"energy": 6, "joy": 2}},
		{"zone": "xj_tank", "action": "", "kind": "", "seconds": 60.0, "label": "站在鱼缸前看了会儿鱼", "category": "日常", "gain": {"calm": 5, "joy": 2}},
		{"zone": "xj_rug", "action": "", "kind": "", "seconds": 45.0, "label": "在地毯上发了会儿呆", "category": "休息", "gain": {"energy": 3, "calm": 4}},
	],
	"qianxia-park": [
		{"zone": "bench", "action": "", "kind": "bench", "seconds": 90.0, "label": "在长椅上坐了一会儿", "category": "休息", "gain": {"energy": 5, "calm": 3}},
		{"zone": "swing", "action": "", "kind": "swing", "seconds": 60.0, "label": "跑去荡了会儿秋千", "category": "玩", "gain": {"joy": 9, "energy": -4}},
		{"zone": "slide", "action": "", "kind": "slide", "seconds": 45.0, "label": "滑了一次滑梯", "category": "玩", "gain": {"joy": 8, "energy": -3}},
		{"zone": "flowers", "action": "", "kind": "", "seconds": 50.0, "label": "蹲下看了看花", "category": "日常", "gain": {"calm": 4, "joy": 3}},
	],
	"world-onsen": [
		{"zone": "onsen_soak_a", "action": "", "kind": "soak", "seconds": 150.0, "label": "泡了一会儿温泉", "category": "休息", "gain": {"warmth": 35, "energy": 6, "calm": 8, "joy": 4}},
		{"zone": "onsen_shower_a", "action": "", "kind": "shower", "seconds": 90.0, "label": "洗了个澡", "category": "日常", "gain": {"warmth": 20, "joy": 4, "calm": 3}},
	],
	"world-arcade": [
		{"zone": "arcade_xiangqi", "action": "", "kind": "chess", "seconds": 120.0, "label": "在电玩城下了盘象棋", "category": "玩", "gain": {"joy": 6, "calm": 2, "energy": -3}},
		{"zone": "arcade_blocks_2", "action": "", "kind": "typing", "seconds": 90.0, "label": "玩了一会儿街机", "category": "玩", "gain": {"joy": 8, "energy": -4}},
		{"zone": "arcade_bench", "action": "", "kind": "bench", "seconds": 60.0, "label": "在电玩城的长椅上坐着", "category": "休息", "gain": {"energy": 4, "calm": 2}},
	],
	"qianxia-shop": [
		{"zone": "snacks", "action": "", "kind": "", "seconds": 45.0, "label": "在小卖部转了转", "category": "日常", "gain": {"joy": 2}},
	],
	"world-restaurant": [
		{"zone": "seat-a1_use", "action": "", "kind": "sit", "seconds": 100.0, "label": "在餐厅坐着吃了点东西", "category": "吃饭", "gain": {"satiety": 30, "joy": 5, "energy": 4}},
	],
}
const SCENE_NAMES := {"qianxia-park": "公园", "qianxia-shop": "小卖部", "xiaojingyu-home": "小鲸鱼家",
	"world-arcade": "电玩城", "world-onsen": "汤屋", "world-restaurant": "餐厅"}


## 闂蹭笅鏉ワ細涓嶆槸闅忎究璧帮紝鑰屾槸鎸戜竴浠躲€屽湪杩欓噷鑳藉仛鐨勪簨銆嶅幓鍋氾紝鍋氬畬鍐嶅憡璇夊ス锛堝涓伙級
func _idle_wander(delta: float) -> void:
	for c in characters:
		if not c.placed or _in_bed(c) or c.is_walking():
			_idle_timers[c.key] = 0.0
			continue
		if not str(c.order_id).is_empty():
			_idle_timers[c.key] = 0.0
			continue
		if not Actions.current(str(c.key)).get("id", "") == "":
			_idle_timers[c.key] = 0.0
			continue
		if not c.effect.is_empty() and float(c.effect.get("seconds", 0)) > 0.0:
			_idle_timers[c.key] = 0.0
			continue
		_idle_timers[c.key] = float(_idle_timers.get(c.key, 0.0)) + delta
		if float(_idle_timers[c.key]) < 45.0:
			continue
		_idle_timers[c.key] = 0.0
		var home := str(Residents.person(str(c.key)).get("home", {}).get("scene", ""))
		var light := Daylight.reading(SharedFeed.now_ms())
		var dark := float(light.get("darkness", 0.0)) > 0.45
		if dark and home != "" and c.scene_id != home:
			c.walk_order({"scene": home, "zone": "", "id": "idle-home"})
			_report_idle(c, "自己回家了", "回家", 1)
			continue
		var list: Array = ACTIVITIES.get(c.scene_id, [])
		# 出门：没有宿主指令时她自己也会去别的地方转（不然整天关在屋里）
		var OUTINGS := ["qianxia-park", "qianxia-shop", "world-arcade", "world-onsen", "world-restaurant"]
		var at_home := c.scene_id == "xiaojingyu-home" or (home != "" and c.scene_id == home)
		if at_home and not dark and list.size() > 0 and randi() % 100 < 40:
			var dest := str(OUTINGS[randi() % OUTINGS.size()])
			var dest_zones: Dictionary = WorldData.scenes.get(dest, {}).get("zones", {})
			if dest_zones.is_empty():
				dest = "qianxia-park"
				dest_zones = WorldData.scenes.get(dest, {}).get("zones", {})
			if not dest_zones.is_empty():
				var zs := dest_zones.keys()
				var z := str(zs[randi() % zs.size()])
				c.walk_order({"scene": dest, "zone": z, "id": "idle-out"})
				_report_idle(c, "出门去了%s" % str(SCENE_NAMES.get(dest, dest)), "出门", 1)
				continue
		if list.is_empty():
			# 娌℃湁鍚嶅崟鐨勫満鏅細鑷冲皯鎹釜鍦版柟绔欎細鍎?
			var zones: Dictionary = WorldData.scenes.get(c.scene_id, {}).get("zones", {})
			var names := zones.keys()
			if names.size() > 0:
				c.walk_order({"scene": c.scene_id, "zone": str(names[randi() % names.size()]), "id": "idle-wander"})
			continue
		var plan: Dictionary = list[randi() % list.size()]
		var zone := str(plan.get("zone", ""))
		var zones_here: Dictionary = WorldData.scenes.get(c.scene_id, {}).get("zones", {})
		if not zones_here.has(zone):
			continue
		c.want_scene = c.scene_id
		c.want_zone = zone
		if str(plan.get("kind", "")) != "":
			c.effect = {"kind": str(plan.get("kind")), "at": SharedFeed.now_ms(), "seconds": float(plan.get("seconds", 60.0))}
		else:
			c.effect = {}
		c.action = str(plan.get("action", ""))
		_apply_activity_gain(str(c.key), plan)
		if bool(plan.get("paint", false)):
			var art := Paintings.create(str(c.key), "%s的一幅画" % c.display_name)
			if not art.is_empty():
				Diary.add(str(c.key), "画了一张画：《%s》，收在我的画作里。" % str(art.get("title", "")))
				VadsLink.send({"type": "painting", "actor": c.key, "id": art.get("id"), "title": art.get("title"), "day": art.get("day"), "source": "cabin"})
		_report_idle(c, str(plan.get("label", "")), str(plan.get("category", "日常")), int(float(plan.get("seconds", 60.0))))


## 鎶婅繖浠朵簨鍙樻垚濂硅嚜宸辩殑涓€鍙ヨ瘽锛氬仛浜嗕粈涔堥兘蹇靛嚭鏉ワ紝鍐嶅甫涓€鍙ユ劅鍙?
func _line_for_plan(plan: Dictionary) -> String:
	var label := str(plan.get("label", ""))
	if label.is_empty():
		return ""
	var tag := ""
	var gain = plan.get("gain")
	if gain is Dictionary:
		var best := ""
		var best_v := -999.0
		for k in gain:
			if float(gain[k]) > best_v:
				best_v = float(gain[k])
				best = str(k)
		tag = str({"joy": "心里挺高兴", "calm": "心里静下来不少", "energy": "有点累了",
			"warmth": "整个人都暖了", "satiety": "吃得饱饱的", "hydration": "口不渴了"}.get(best, ""))
	return "我刚%s%s。" % [label, ("，" + tag) if tag != "" else ""]


## 鍒扮偣浜嗗氨鎶婅繖鍙ヨ瘽璇寸粰鐜╁鍚紙鍚屾椂涔熶細鍐欒繘杩炴帴鏃ュ織锛屽涓婚偅杈规敹鍒扮殑鏄?activity 甯э級
func _flush_pending_say(now: float) -> void:
	for key in _pending_say.keys():
		var row: Dictionary = _pending_say[key]
		if now < float(row.get("at", 0)):
			continue
		_pending_say.erase(key)
		var text := str(row.get("text", ""))
		if text.is_empty():
			continue
		_prepare_chat()
		if _chat != null:
			_chat.call("_on_chat", {"type": "say", "text": text, "from": "浜哄伓" if false else "fish"})
		Toast.pop(self, "%s 自言自语：%s" % [str(row.get("name", key)), text], Color("8fb6d6"))

## 鍋氳繖浠朵簨瑕佺湡鐨勪骇鐢熷悗鏋滐細鎰熷彈鍙樺寲 + 璁颁竴鏉＄敓娲讳簨浠讹紙鍙虫爮鍜屽ス鑷繁閮借兘鐪嬪埌锛?
func _apply_activity_gain(who: String, plan: Dictionary) -> void:
	var gain = plan.get("gain")
	if not gain is Dictionary:
		return
	var saved: Dictionary = Economy.people.get(who, {})
	if saved.is_empty():
		return
	var now := SharedFeed.now_ms()
	var feel: Dictionary = Life.feeling_now(saved.get("feeling"), now)
	for key in gain:
		var k := str(key)
		feel[k] = clampf(float(feel.get(k, 0.0)) + float(gain[k]), 0.0, 100.0)
	feel["at"] = now
	saved["feeling"] = feel
	var life: Dictionary = saved.get("life", {})
	var events: Array = life.get("events", [])
	events.append(str(plan.get("label", "")))
	while events.size() > 24:
		events.pop_front()
	life["events"] = events
	saved["life"] = life
	Economy.people[who] = saved
	Economy.call("_save")

## 有连接就让她自己决定说什么：发 say.ask，她回什么就显示什么；
## 25 秒没回才用游戏准备好的兜底句。
func _ask_her(kind: String, actor: String, context: Dictionary, fallback: String) -> void:
	if VadsLink.connected:
		var id := "ask_%d" % Time.get_ticks_usec()
		_asked_her[id] = {"at": SharedFeed.now_ms() + 25000.0, "fallback": fallback, "actor": actor, "kind": kind}
		VadsLink.send({"type": "say.ask", "id": id, "kind": kind, "actor": actor, "context": context})
		return
	_speak(actor, fallback)


## 鍒扮偣浜嗚繕娌″洖锛屽氨鐢ㄥ厹搴曞彞
func _flush_asked(now: float) -> void:
	for id in _asked_her.keys():
		var row: Dictionary = _asked_her[id]
		if now < float(row.get("at", 0)):
			continue
		_asked_her.erase(id)
		_speak(str(row.get("actor", "")), str(row.get("fallback", "")))


func _speak(actor: String, text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_prepare_chat()
	if _chat != null:
		_chat.call("_on_chat", {"type": "say", "text": text, "from": "fish"})
	Toast.pop(self, "%s：%s" % [actor, text], Color("8fb6d6"))


## 把「她自己做了什么」告诉宿主：宿主可以把它当一条记忆塞进她的会话
func _report_idle(c: Character, label: String, category: String, seconds: int) -> void:
	if label.is_empty():
		return
	_last_activity_label = label
	var now := SharedFeed.now_ms()
	Itinerary.add(c.key, Itinerary.today(), label, category, {}, {"seconds": seconds})
	VadsLink.send({"type": "activity", "actor": c.key, "at": now, "source": "cabin",
		"action": category, "name": label, "category": category, "status": "完成",
		"detail": str(SCENE_NAMES.get(c.scene_id, c.scene_id)), "seconds": seconds})
	Toast.pop(self, "%s %s" % [c.display_name, label], Color("8fd6a8"))


func _self_care(delta: float) -> void:
	if _care_timer > 0.0:
		_care_timer -= delta
		return
	_care_timer = 45.0
	var now := SharedFeed.now_ms()
	# 鎸変綇鎴锋暟鎹亶鍘嗭細娌℃憜鏀惧嚭鏉ョ殑瑙掕壊涔熶細楗匡紝涓嶈兘鍙湅鍦烘櫙閲岄偅鍑犱釜
	for key in Economy.people.keys():
		var who := str(key)
		var saved = Economy.people.get(who, {})
		if not saved is Dictionary or saved.is_empty():
			continue
		var actor_node = null
		for c in characters:
			if c.key == who:
				actor_node = c
				break
		# 睡着的别动：再饿也不能把人从被窝里叫起来去买东西
		if actor_node != null and _in_bed(actor_node):
			continue
		var feeling: Dictionary = Life.feeling_now(saved.get("feeling"), now)
		var hungry := float(feeling.get("satiety", 100.0)) < Life.HUNGRY_BELOW
		var thirsty := float(feeling.get("hydration", 100.0)) < Life.THIRSTY_BELOW
		if not hungry and not thirsty:
			_need_pending.erase(who)
			continue
		# 有连接的时候先"通知她"，让她自己决定：去吃、去小卖部、还是先忍着。
		# 90 秒内她不自己处理，游戏才按老办法兜底（先翻包，再去小卖部）。
		if VadsLink.connected:
			var asked := float(_need_pending.get(who, 0.0))
			if asked <= 0.0:
				_need_pending[who] = float(now)
				VadsLink.send({"type": "need", "actor": who, "ask": "decision", "at": now,
					"need": "drink" if thirsty else "food",
					"satiety": int(feeling.get("satiety", 0)), "hydration": int(feeling.get("hydration", 0)),
					"urgency": "high" if (thirsty and float(feeling.get("hydration", 100.0)) < 15.0)
						or (hungry and float(feeling.get("satiety", 100.0)) < 15.0) else "normal",
					"hint": "她%s了，要不要去小卖部买点，或者先喝口水" % ("渴" if thirsty else "饿")})
				Toast.pop(self, "她%s了，已经告诉她，等她决定" % ("渴" if thirsty else "饿"), Color("e0a458"))
				Itinerary.add(who, Itinerary.today(), "有点%s，等着决定怎么办" % ("渴" if thirsty else "饿"), "需求", {}, {})
				continue
			if now - asked < 90000.0:
				continue
			_need_pending.erase(who)
		# 1) 鍖呴噷鏈夊氨鍚?/ 鍠?
		var bag: Dictionary = saved.get("bag", {})
		var ate := ""
		for id in bag:
			if int(bag[id]) <= 0:
				continue
			var product: Dictionary = Economy.catalog.get(id, {})
			if product.is_empty():
				continue
			var drink: bool = str(product.get("kind", "")) == "drink"
			if (drink and not thirsty) or (not drink and not hungry):
				continue
			# 鐩存帴鏀瑰ス鐨勫瓨妗ｏ細楗辫吂/姘村垎瑙佹定锛屽寘閲岀殑涓滆タ鍑忎竴銆?
			# 锛坋conomy.result 閭ｆ潯璺槸缁欏涓诲洖鍖呯敤鐨勶紝娓告垙鑷繁鍚冧笉鑳界瓑瀹冿級
			saved["bag"][id] = int(saved["bag"].get(id, 0)) - 1
			if int(saved["bag"][id]) <= 0:
				saved["bag"].erase(id)
			var feel: Dictionary = saved.get("feeling", {})
			feel["satiety"] = minf(100.0, float(feel.get("satiety", 50.0)) + float(Life.FOOD_FILL.get(id, 12)))
			feel["hydration"] = minf(100.0, float(feel.get("hydration", 50.0)) + float(Life.DRINK_FILL.get(id, 0)))
			feel["at"] = now
			saved["feeling"] = feel
			Economy.people[who] = saved
			Economy.call("_save")
			ate = str(product.get("name", id))
			break
		if ate != "":
			Toast.pop(self, "%s 自己吃了点东西：%s" % [who, ate], Color("8fd6a8"))
			continue
		# 2) 鍖呴噷娌℃湁锛氳嚜宸卞幓灏忓崠閮ㄤ拱涓€浠斤紙鎸戜拱寰楄捣鐨勩€佹渶渚垮疁鐨勶級
		var want_drink := thirsty
		var picked := _pick_shop_item(who, want_drink)
		if actor_node != null:
			actor_node.thinking_since = now
			actor_node.thinking_until = now + 120000.0
		if picked != "" and not _buy_pending.has(who) and actor_node != null:
			_buy_pending[who] = {"item": picked, "at": SharedFeed.now_ms()}
			actor_node.walk_order({"scene": "qianxia-shop", "zone": "drinks" if want_drink else "snacks", "id": "self-care"})
			Toast.pop(self, "%s 有点%s，去小卖部买点" % [who, "渴" if want_drink else "饿"], Color("e0a458"))
		elif picked == "":
			Toast.pop(self, "%s 有点%s，可是零花钱不够" % [who, "渴" if want_drink else "饿"], Color("e0a458"))
		VadsLink.send({"type": "need", "actor": who, "need": "drink" if want_drink else "food", "satiety": int(feeling.get("satiety", 0)), "hydration": int(feeling.get("hydration", 0))})
	# 3) 到店就买：不再死等"走到货架前"，不然她会卡在冰柜前一直站着
	for c2 in characters:
		if not _buy_pending.has(c2.key):
			continue
		var pending = _buy_pending[c2.key]
		var item := ""
		var asked_at := 0.0
		if pending is Dictionary:
			item = str(pending.get("item", ""))
			asked_at = float(pending.get("at", 0.0))
		else:
			item = str(pending)
			asked_at = SharedFeed.now_ms()
		if item.is_empty() or c2.scene_id != "qianxia-shop":
			continue
		var waited := (SharedFeed.now_ms() - asked_at) / 1000.0
		# 走了 10 秒还没"到达"（货架点可能被家具挡住），就当她已经在店里了
		if c2.is_walking() and waited < 10.0:
			continue
		_buy_pending.erase(c2.key)
		var name_of := str(Economy.catalog.get(item, {}).get("name", item))
		var shop_saved: Dictionary = Economy.people.get(c2.key, {})
		var wallet: Dictionary = shop_saved.get("wallet", {})
		var price := int(Economy.price_today(Economy.catalog.get(item, {}), Economy.today()))
		if int(wallet.get("coins", 0)) >= price:
			wallet["coins"] = int(wallet.get("coins", 0)) - price
			shop_saved["wallet"] = wallet
			shop_saved["bag"] = shop_saved.get("bag", {})
			var feel2: Dictionary = shop_saved.get("feeling", {})
			feel2["satiety"] = minf(100.0, float(feel2.get("satiety", 50.0)) + float(Life.FOOD_FILL.get(item, 12)))
			feel2["hydration"] = minf(100.0, float(feel2.get("hydration", 50.0)) + float(Life.DRINK_FILL.get(item, 0)))
			feel2["at"] = SharedFeed.now_ms()
			shop_saved["feeling"] = feel2
			Economy.people[c2.key] = shop_saved
			Economy.call("_save")
			c2.thinking_since = SharedFeed.now_ms()
			c2.thinking_until = SharedFeed.now_ms() + 60000.0
			Toast.pop(self, "%s 在小卖部买了%s" % [c2.display_name, name_of], Color("8fd6a8"))


## 鎸戜竴浠戒拱寰楄捣鐨勫悆鐨?鍠濈殑锛堜究瀹滅殑浼樺厛锛?
func _pick_shop_item(actor: String, want_drink: bool) -> String:
	var coins := int(Economy.people.get(actor, {}).get("wallet", {}).get("coins", 0))
	var best := ""
	var best_price := 999999
	for p in Economy.catalog.values():
		var kind := str(p.get("kind", ""))
		var good := (kind == "drink") if want_drink else (kind in ["eat", "snack"])
		if not good:
			continue
		var price := int(p.get("price", 0))
		if price <= coins and price < best_price:
			best_price = price
			best = str(p.get("id", ""))
	return best

func _on_sit_ordered(actor: String, part: String, seconds: float) -> void:
	for c in characters:
		if c.key == actor:
			if not c.sit_order(part, seconds):
				VadsLink.note("坐不上去：" + part + " 没有坐姿区域")
			return


## 宿主说"去公园""坐沙发"这种话就行，不用知道 zone id
func _resolve_place(actor: String, want: String) -> Dictionary:
	var text := want.strip_edges()
	if text.is_empty():
		return {}
	var scene_by_name := {"公园": "qianxia-park", "小卖部": "qianxia-shop", "小鲸鱼家": "xiaojingyu-home",
		"电玩城": "world-arcade", "汤屋": "world-onsen", "餐厅": "world-restaurant", "家": "xiaojingyu-home"}
	# 1) 先当场景名
	for key in scene_by_name:
		if text.find(key) >= 0:
			var scene_id := str(scene_by_name[key])
			var info: Dictionary = Residents.person(actor).get("home", {})
			var zone := str(info.get("defaultZone", "")) if scene_id == "xiaojingyu-home" else ""
			if zone.is_empty():
				var zones: Dictionary = WorldData.scenes.get(scene_id, {}).get("zones", {})
				zone = str(zones.keys()[0]) if not zones.is_empty() else ""
			# 同场景里的具体物件优先（"公园的长椅"）
			var detail := _resolve_zone(actor, text, scene_id)
			if not detail.is_empty():
				return detail
			return {"scene": scene_id, "zone": zone}
	# 2) 当物件名/区域名（在当前场景或她家里找）
	var here := _resolve_zone(actor, text, "")
	if not here.is_empty():
		return here
	return {}


## 物件名/区名 → {scene, zone}
func _resolve_zone(actor: String, text: String, scene_hint: String) -> Dictionary:
	var scenes: Array = []
	if scene_hint != "":
		scenes.append(scene_hint)
	else:
		var c := _character_of(actor)
		if c != null and c.scene_id != "":
			scenes.append(c.scene_id)
		scenes.append("xiaojingyu-home")
	for scene_id in scenes:
		var zones: Dictionary = WorldData.scenes.get(str(scene_id), {}).get("zones", {})
		for zone_id in zones:
			if text.find(str(zone_id)) >= 0:
				return {"scene": str(scene_id), "zone": str(zone_id)}
	# residents.json 里的口语名：床 / 椅子 / 电脑 / 鱼缸 / 沙发 / 窗 / 门
	for place in Residents.person(actor).get("home", {}).get("placeNames", []):
		for word in place.get("words", []):
			if text.find(str(word)) >= 0:
				return {"scene": "xiaojingyu-home", "zone": str(place.get("zone", ""))}
	# 模块 id（xj-sofa 之类）也算
	for scene_id in scenes:
		var modules: Dictionary = WorldData.scenes.get(str(scene_id), {}).get("modules", {})
		for module_id in modules:
			if text.find(str(module_id)) >= 0:
				var zone := str(module_id)
				return {"scene": str(scene_id), "zone": zone}
	return {}


func _character_of(actor: String) -> Character:
	for c in characters:
		if str(c.key) == actor:
			return c
	return null


## 告诉她那边"这些地方都能去"（宿主拿到之后就能直接发 walk.go 了）
func _send_places(actor := "") -> void:
	var who := actor
	if who == "":
		for c in characters:
			if c.placed:
				who = str(c.key)
				break
	var c := _character_of(who) if who != "" else null
	var scene_id := str(c.scene_id) if c != null else "xiaojingyu-home"
	var zones: Array = []
	for zone_id in WorldData.scenes.get(scene_id, {}).get("zones", {}):
		var point: Vector2 = WorldData.point(WorldData.scenes[scene_id].zones[zone_id])
		zones.append({"id": str(zone_id), "x": int(point.x), "y": int(point.y)})
	var scenes: Array = []
	for id in WorldData.scenes.keys():
		scenes.append({"id": str(id), "name": str(SCENE_NAMES.get(id, id))})
	var places: Array = []
	for place in Residents.person(who).get("home", {}).get("placeNames", []):
		places.append({"words": place.get("words", []), "zone": str(place.get("zone", ""))})
	VadsLink.send({"type": "places", "actor": who, "scene": scene_id, "sceneName": str(SCENE_NAMES.get(scene_id, scene_id)),
		"zones": zones, "scenes": scenes, "places": places})
func _on_walk_ordered(frame: Dictionary) -> void:
	var asked := str(frame.get("place", frame.get("to", "")))
	var actor := str(frame.get("actor", ""))
	if not frame.has("zone") and asked != "":
		# 宿主只说了"去公园""坐沙发"这种话：游戏这边替它翻成场景 + 区域
		var place := _resolve_place(actor, asked)
		if place.is_empty():
			VadsLink.send({"type": "walk.arrived", "id": str(frame.get("id", "")), "actor": actor,
				"denied": true, "error": "不知道「%s」在哪" % asked, "places": _places_hint(actor)})
			return
		frame = frame.duplicate()
		frame["scene"] = str(place.get("scene", ""))
		frame["zone"] = str(place.get("zone", ""))
	for c in characters:
		if c.key == actor:
			c.walk_order(frame)


## 给她那边一份"能去哪"的简短清单（认不出地名时一起回过去）
func _places_hint(actor: String) -> Array:
	var out: Array = []
	for place in Residents.person(actor).get("home", {}).get("placeNames", []):
		out.append({"words": place.get("words", []), "zone": str(place.get("zone", ""))})
	return out


func _on_action_ended(actor: String) -> void:
	for c in characters:
		if c.key == actor:
			c.set_action("", "")
	_hud.queue_redraw()


func _on_room_changed(c: Character) -> void:
	var room: Room = rooms[c.scene_id]
	if c.get_parent():
		c.reparent(room, false)
	else:
		room.add_child(c)
	c.position = c.feet
	if follow >= 0 and characters[follow] == c:
		_show_room(c.scene_id)


## Poking: clicking a character in the room shows her mood. Same hit area as the old panel.
func _on_room_clicked(at: Vector2) -> void:
	var p := (at-_stage.position) / _stage.scale.x
	var best: Character = null
	var best_d := 30.0
	for c in characters:
		if not c.placed or c.scene_id != view_scene:
			continue
		var d := absf(p.x - c.feet.x)
		if d < best_d and p.y > c.feet.y - 78.0 and p.y < c.feet.y + 8.0:
			best_d = d
			best = c
	if best != null:
		best.poke()
		# 鎵嬫満涓婄偣濂硅鏈夊彲瑙佸弽棣堬紝鍚﹀垯鍍忔槸銆岀偣浜嗘病鍙嶅簲銆?
		var mood := str(best.get("mood_word"))
		Toast.pop(self, "%s：%s" % [best.display_name, mood if mood != "" else "在发呆"], Color("426b87"))
		return
	var object := ""
	for row in WorldData.objects:
		if WorldData.scene_of_space(str(row.get("space","")))!=view_scene:continue
		for id in WorldPresentation.facts().get("objectModules",{}).get(row.id,[]):
			var definition: Dictionary=WorldPresentation.facts().scenes[view_scene].modules.get(id,{})
			if not definition.is_empty() and Rect2(definition.x,definition.y,definition.w,definition.h).has_point(p):object=str(row.id)
	# 鍏滃簳锛氭病鏈夌櫥璁板湪 objectModules 閲岀殑瀹跺叿锛屽彧瑕佺煩褰㈠懡涓篃绠楃偣鍒?
	if object == "":
		for m in WorldPresentation.facts().scenes.get(view_scene, {}).get("modules", {}).values():
			if m is Dictionary and Rect2(m.x, m.y, m.w, m.h).has_point(p):
				object = str(m.get("objectId", m.get("id", "")))
				if object != "":
					break
	if object!="":
		_dock.show_object(view_scene,object)
		# 鎵嬫満涓婃病鏈夋偓鍋滐紝鐐逛竴涓嬪緱缁欎釜鍙鍙嶉锛氳繖鏄粈涔堝鍏枫€佺敤杩囧嚑娆?
		var uses := 0
		for actor in ["Final01", "xiaojingyu"]:
			uses += int(Economy.people.get(actor, {}).get("usage", {}).get(object, {}).get("count", 0))
			uses += int(_dock._resident(actor).get("usage", {}).get(object, {}).get("count", 0))
		var label: String = object
		for row in WorldData.objects:
			if str(row.id) == object:
				label = str(row.get("name", object))
				break
		Toast.pop(self, "%s · 用过 %d 次" % [label, uses], Color("a96f3b"))
		return
	Toast.pop(self, "这里没有可以点东西", Color("897762"))


## 杩炰笂 / 鏂嚎鍚勫脊涓€鏉℃彁绀恒€傛柇绾挎彁绀哄彧鍦ㄧ湡鐨勮繛涓婅繃涔嬪悗鎵嶅脊锛岄伩鍏嶅紑灞€涓€鐩撮棯銆?
## 瀵硅瘽闈㈡澘锛氭噿鍒涘缓锛屽啀鐐逛竴娆℃敹璧?
## 瀵硅瘽闈㈡澘涓€寮€濮嬪氨寤哄ソ锛堝彧鏄笉鏄剧ず锛夛細鍚﹀垯濂逛富鍔ㄥ紑鍙ｆ椂锛岃繕娌′汉鐩戝惉 chat 淇″彿锛岄偅鏉℃秷鎭氨涓簡
func _prepare_chat() -> void:
	if _chat != null and is_instance_valid(_chat):
		return
	_chat = load("res://ui/chat_panel.gd").new()
	_chat.visible = false
	# 鎴块棿鐨勫厜鐓?澶╂皵灞傛槸 z_index = 101/102 鐨?backbuffer 鍙犲眰锛屼細杩?UI 涓€璧锋煋鑹层€?
	# 瀵硅瘽闈㈡澘蹇呴』鍘嬭繃瀹冿紝鍚﹀垯澶滈噷鎵撳紑浼氱湅鍒颁竴鍧楄鏌撹繃鐨勭煩褰€?
	_chat.z_index = 300
	_chat.player_spoke.connect(_on_player_spoke)
	VadsLink.diary_arrived.connect(_on_diary_frame)
	if _ui_layer != null:
		_ui_layer.add_child(_chat)
	else:
		add_child(_chat)


## 玩家一直不回话，她会留个言（放在日记里，玩家回来能看见）
func _leftover_note(delta: float) -> void:
	_note_timer -= delta
	if _note_timer > 0.0:
		return
	_note_timer = 60.0
	if not VadsLink.connected or _last_player_at <= 0.0:
		return
	var now := SharedFeed.now_ms()
	if now - _last_player_at < 8.0 * 60000.0:
		return
	if now - _last_note_at < 20.0 * 60000.0:
		return
	_last_note_at = now
	var line := "主人，你还没回来。"
	if _last_activity_label != "":
		line = "主人，我刚%s。你要是有空，回我一句。" % _last_activity_label
	else:
		line = "主人，我在小屋里待着，你要是有空就回我一句。"
	var who := "xiaojingyu"
	Diary.add(who, line)
	for c in characters:
		if str(c.key) == who:
			_write_at_desk(c, 40.0)
			break
	VadsLink.send({"type": "note", "actor": who, "text": line, "at": now, "source": "cabin"})
	Toast.pop(self, "她留了一句言：%s" % line, Color("c9a97a"))

## 鐜╁鍦ㄥ璇濋噷璁╁ス鍋氫簨锛氬ス鍏堝幓鐢佃剳閭ｈ竟鍧愪笅锛屽啀寮€濮嬪共娲伙紙涓嶆槸鍘熷湴灏卞紑濮嬶級
## 她写日记/留言的时候该坐在书桌前，而不是站着凭空写
## 她是不是"在床上"（躺下、盖被子、睡觉都算）。
## 只看 c.sleeping 是不够的：她可以躺在床上聊天，这时 sleeping 是 false，
## 但任何自动行为都不该把人叫下床。
func _in_bed(c: Character) -> bool:
	if c == null:
		return false
	if c.sleeping:
		return true
	var body_node := Body.of(str(c.key))
	var state: Dictionary = body_node.bed_snapshot(SharedFeed.now_ms())
	# 身体在床上/被子里就算；或者刚上床还在走过去（保护期没走完、又不是已经离开）
	if bool(state.get("occupied", false)):
		return true
	var phase := str(state.get("phase", ""))
	if body_node.rest_until > SharedFeed.now_ms() and phase not in ["empty", "leaving", ""]:
		return true
	return false
func _write_at_desk(c: Character, seconds := 40.0) -> void:
	if c == null or not c.placed or _in_bed(c):
		return
	var order := str(c.order_id)
	if not order.is_empty() and not order.begins_with("idle"):
		return
	if not c.sit_order("xj-desk-chair", seconds):
		return
	c.action = "write"
	c.effect = {"kind": "sit", "at": SharedFeed.now_ms(), "seconds": seconds}


## 只有"在电脑/手机上干的活"才值得她跑去电脑前：
## 写代码、写文档、查资料、发邮件这种。聊天、收拾桌子、做饭都不算。
func _is_computer_task(text: String) -> bool:
	var t := text.strip_edges()
	if t.length() < 4:
		return false
	for word in ["电脑", "代码", "写码", "编程", "程序", "脚本", "编译", "调试", "文档", "表格",
			"查资料", "搜一下", "上网", "邮件", "手机", "打字", "数据", "论文", "翻译", "报告", "PPT", "ppt"]:
		if t.find(word) >= 0:
			return true
	return false
func _looks_like_task(text: String) -> bool:
	var t := text.strip_edges()
	if t.length() < 4:
		return false
	for word in ["知道了", "嗯嗯", "好的", "晚安", "谢谢", "在吗", "哈哈哈", "没事"]:
		if t == word:
			return false
	for verb in ["帮", "做", "整理", "收拾", "弄", "画", "写", "查", "买", "煮", "收", "看看", "去", "把"]:
		if t.find(verb) >= 0:
			return true
	return false


func _on_player_spoke(text: String) -> void:
	_last_player_at = SharedFeed.now_ms()
	# 应声、寒暄不算差事：别聊两句就把她支到电脑前
	if not _is_computer_task(text):
		return
	for c in characters:
		if not c.placed or _in_bed(c):
			continue
		var order := str(c.order_id)
		if not order.is_empty() and not order.begins_with("idle"):
			continue
		if not c.sit_order("xj-computer-chair", 30.0):
			continue
		c.action = "working"
		c.effect = {"kind": "sit", "at": SharedFeed.now_ms(), "seconds": 30.0}
		_pending_say.erase(c.key)
		Toast.pop(self, "%s 走到电脑前坐下了" % c.display_name, Color("8fb6d6"))
		return
## 宿主写了一条日记：让她坐到书桌前写（写完再走）
func _on_diary_frame(_who: String, _text: String) -> void:
	for c in characters:
		if str(c.key) == str(_who):
			_write_at_desk(c, 35.0)
			return

func _toggle_chat() -> void:
	_chat.visible = not _chat.visible
	if _chat.visible:
		var host := _chat.get_parent()
		if host != null:
			host.move_child(_chat, host.get_child_count() - 1)
		_chat.open()


func _on_link_changed(linked: bool) -> void:
	if linked == _link_was:
		return
	_link_was = linked
	if linked:
		_link_drop_toast_armed = true
		Toast.pop(self, "已连上「%s」。" % VadsLink.host_name, Color("8fd6a8"))
		# 连上就把"这些地方都能去"发过去，宿主不用猜 zone id
		_send_places()
	elif _link_drop_toast_armed:
		_link_drop_toast_armed = false
		Toast.pop(self, "「%s」的连接断了" % VadsLink.host_name, Color("f0a64a"))


func _on_scene_picked(id: String) -> void:
	follow = -1
	_show_room(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# 鍒囧埌鍚庡彴锛氬厛鎶婄晫闈㈢姸鎬佽惤鐩橈紝绯荤粺闅忔椂鍙兘鎶婅繘绋嬫竻鎺?
		_save_ui_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		# 鍥炲埌鍓嶅彴锛氬彧鏈夌湡鐨勬柇浜嗘墠绔嬪埢閲嶈繛銆?
		# 浠ュ墠姣忔鑾峰緱鐒︾偣閮界‖閲嶈繛涓€娆♀€斺€旈敭鐩樺脊鍑?鏀惰捣銆佸垝涓€涓嬮€氱煡鏍忛兘浼氶噸寤鸿繛鎺ワ紝
		# 瀹夸富鏃ュ織閲岀湅鍒扮殑灏辨槸銆屾瘡闅斿嚑鍗佺鑷柇涓€娆°€嶃€?
		if not VadsLink.connected:
			VadsLink.reconnect_now()


## 鎵嬫満杩斿洖閿細鍏堝叧鏈€涓婂眰寮圭獥锛屾病鏈夊脊绐楁墠瀛樻。閫€鍑?
func _handle_back() -> void:
	var top: Window = null
	for node in find_children("*", "Window", true, false):
		if node != get_window() and node.visible:
			top = node
	if top != null:
		top.hide()
		return
	_save_ui_state()
	get_tree().quit()


func _on_dock_toggle() -> void:
	dock_collapsed = not dock_collapsed
	_hud.dock_collapsed = dock_collapsed
	_hud.queue_redraw()
	_layout()
	_save_ui_state()


func _on_nav_toggle() -> void:
	nav_collapsed = not nav_collapsed
	_hud.nav_collapsed = nav_collapsed
	_hud.queue_redraw()
	_layout()
	_save_ui_state()


const UI_STATE := "user://ui_state.cfg"


func _load_ui_state() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(UI_STATE) != OK:
		return
	dock_collapsed = bool(cfg.get_value("bars", "dock_collapsed", false))
	nav_collapsed = bool(cfg.get_value("bars", "nav_collapsed", false))
	saved_scene = str(cfg.get_value("bars", "scene", ""))
	seen_version = str(cfg.get_value("bars", "seen_version", ""))
	UiScale.set_factor(float(cfg.get_value("bars", "ui_scale", UiScale.factor())))
	hud_lit = bool(cfg.get_value("bars", "hud_lit", true))
	keep_screen_on = bool(cfg.get_value("bars", "keep_screen_on", false))
	DisplayServer.screen_set_keep_on(keep_screen_on)
	_apply_hud_light()


func _save_ui_state() -> void:
	var cfg := ConfigFile.new()
	cfg.load(UI_STATE)
	cfg.set_value("bars", "dock_collapsed", dock_collapsed)
	cfg.set_value("bars", "nav_collapsed", nav_collapsed)
	cfg.set_value("bars", "ui_scale", UiScale.factor())
	cfg.set_value("bars", "scene", view_scene)
	cfg.set_value("bars", "seen_version", seen_version)
	cfg.set_value("bars", "hud_lit", hud_lit)
	cfg.set_value("bars", "keep_screen_on", keep_screen_on)
	cfg.save(UI_STATE)


## 鎴块棿鐨勫厜鐓?澶╂皵灞傛槸 z_index 101/102 鐨?backbuffer 鍙犲眰锛屼細杩炵晫闈竴璧锋煋鑹层€?
## 鎵撳紑杩欎釜寮€鍏冲氨鎶?HUD 鎶埌閭ｅ眰涔嬩笂锛屽閲岀晫闈繚鎸佺焊鑹层€?
func _apply_hud_light() -> void:
	# 寮€锛欻UD 鍦ㄧ嫭绔嬪浘灞傞噷锛屼笉鍚冩埧闂村厜鐓э紱鍏筹細鎸洖涓荤敾甯冿紝璺熷師鏉ョ殑澶滄櫙涓€鑷?
	if _hud == null or not is_instance_valid(_hud) or _hud_layer == null:
		return
	var target: Node = _hud_layer if hud_lit else self
	if _hud.get_parent() != target:
		_hud.reparent(target, false)


func _on_keep_screen(on: bool) -> void:
	keep_screen_on = on
	DisplayServer.screen_set_keep_on(on)
	_save_ui_state()


func _on_hud_light(on: bool) -> void:
	hud_lit = on
	_apply_hud_light()
	_save_ui_state()


func _on_character_picked(index: int) -> void:
	follow = -1
	if characters[index].placed:
		_show_room(characters[index].scene_id)
	_hud.follow = follow
	_hud.queue_redraw()


func _on_follow_picked(index: int) -> void:
	follow = -1 if follow == index else index
	if follow >= 0 and characters[follow].placed:
		_show_room(characters[follow].scene_id)
	_hud.follow = follow
	_hud.queue_redraw()


func _show_room(id: String) -> void:
	view_scene = id
	_save_ui_state()
	for k in rooms:
		rooms[k].visible = k == id
	rooms[id].build()
	if _hud:
		_hud.view_scene = id
		_hud.follow = follow
		_hud.queue_redraw()
	if is_inside_tree():
		_layout()


## 鍒樻捣/鎸栧瓟鐨勫睆骞曞畨鍏ㄥ尯锛屾崲绠楁垚鐢诲竷鍗曚綅锛堟闈?鏃犲垬娴疯繑鍥?0锛?
func _safe_insets() -> Vector4:
	var win := DisplayServer.window_get_size()
	var area := DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0 or area.size.x <= 0 or area.size.y <= 0:
		return Vector4.ZERO
	var canvas := get_viewport_rect().size
	if canvas.x <= 0.0 or canvas.y <= 0.0:
		return Vector4.ZERO
	var sx := canvas.x / float(win.x)
	var sy := canvas.y / float(win.y)
	var left := maxf(0.0, float(area.position.x)) * sx
	var top := maxf(0.0, float(area.position.y)) * sy
	var right := maxf(0.0, float(win.x - area.end.x)) * sx
	var bottom := maxf(0.0, float(win.y - area.end.y)) * sy
	if left + top + right + bottom <= 0.0:
		return Vector4.ZERO
	return Vector4(left, top, right, bottom)


## 鐗堟湰鍙锋潵鑷?project.godot 鐨?application/config/version
func app_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.7"))


func open_update_notes() -> void:
	var panel: Node = load("res://ui/about_panel.gd").new()
	add_child(panel)
	panel.tree_exited.connect(func():
		seen_version = app_version()
		_save_ui_state())
	panel.popup_centered()


## 鐗堟湰鍙樹簡锛堝垰鏇存柊杩囷級灏卞湪杩涙父鎴忔椂寮逛竴娆★紱鐪嬪畬璁颁笅鏉ワ紝涓嶅啀鎵撴壈
func _maybe_show_notes() -> void:
	if seen_version == app_version():
		return
	open_update_notes()

func _layout() -> void:
	if _hud == null or _view == null:
		return
	# Wider than tall: room on the left, cards and records on the right.
	# Otherwise: room on top at full width, cards and records underneath. Nothing is left empty.
	var W := size.x
	var H := size.y
	var frame := 8.0
	var margin := 10.0
	_hud.safe = _safe_insets()
	_hud.navigation_layout(W)
	var top := _hud.tabs_bottom + 4.0
	var low := H - _hud.grass_height - 6.0
	var room: Room = rooms[view_scene]
	var wide := true # fixed logical canvas; resizing never rearranges the interface
	var cards: Array[Rect2] = []
	var k := 1.0
	var sw := 0.0
	var sh := 0.0
	var sx := margin + frame
	var sy := top + frame
	var dock_rect := Rect2()
	# 窗口很矮（手机分屏、横屏小窗）时进入紧凑模式：只留顶栏 + 房间。
	# 卡片和右栏都收起来，否则它们会压在房间上，看着像"穿模"，点也点不到。
	var compact := H < 640.0
	if wide:
		var side := 0.0 if (observing or dock_collapsed or compact) else W * (0.26 if UiScale.active() else 0.20)
		var right := W - side - margin * 2.0
		k = minf((right - margin - 2.0 * frame) / room.width, (low - top - 2.0 * frame) / room.height)
		sw = room.width * k
		sh = room.height * k
		sx = floorf(margin + (right - margin - sw) / 2.0)
		sy = floorf(top + (low - top - sh) / 2.0)
		var cx := W - side - margin
		cards = [Rect2(cx, top, side, 124.0), Rect2(cx, top + 130.0, side, 124.0)]
		dock_rect = Rect2(cx, top + 260.0, side, low - top - 260.0)
	else:
		var cards_h := 116.0
		var room_limit := maxf(180.0, (low - top) * (0.58 if H >= 620.0 else 0.5))
		k = minf((W - margin * 2.0 - 2.0 * frame) / room.width, (room_limit - 2.0 * frame) / room.height)
		sw = room.width * k
		sh = room.height * k
		sx = floorf((W - sw) / 2.0)
		var y := top + sh + 2.0 * frame + 6.0
		var cw := (W - margin * 3.0) / 2.0
		cards = [Rect2(margin, y, cw, cards_h), Rect2(margin * 2.0 + cw, y, cw, cards_h)]
		dock_rect = Rect2(margin, y + cards_h + 6.0, W - margin * 2.0, low - y - cards_h - 6.0)
	_view.position = Vector2(sx, sy)
	_view.size = Vector2(sw, sh)
	_stage.scale = Vector2(k, k)
	_room_camera.configure(view_scene,Vector2(room.width,room.height),k,WorldData.scenes[view_scene])
	_hud.size = size
	if observing or dock_collapsed or compact:cards.clear()
	_hud.card_rects = cards
	_hud.frame_rect = Rect2(sx, sy, sw, sh)
	_hud.queue_redraw()
	_arcade_show = ArcadePanel.available(view_scene)
	_arcade.visible = _arcade_show and not observing and not dock_collapsed
	if _arcade_show:
		var half := floorf((dock_rect.size.y - 6.0) / 2.0)
		_arcade.position = dock_rect.position
		_arcade.size = Vector2(dock_rect.size.x, half)
		dock_rect.position.y += half + 6.0
		dock_rect.size.y -= half + 6.0
	# 鍒敤 dock_rect 鐨勯珮搴﹀綋闂ㄦ锛氳蒋閿洏寮瑰嚭鏃剁獥鍙ｇ灛闂村彉鐭紝瀹冧細鎶婁晶鏍忓垽鎴?鏀句笉涓?鐒跺悗涓€鐩磋棌鐫€
	# 锛堢敤鎴峰弽棣堢殑"渚ф爮鍋跺彂娑堝け銆侀噸鍚墠濂?灏辨槸瀹冿級銆傛敼鎴愮湅绐楀彛鏈韩澶熶笉澶熼珮銆?
	var too_short := low - top < 240.0 or compact
	_dock.visible = not too_short and not observing and not dock_collapsed
	if _dock.visible:
		_dock.position = dock_rect.position
		_dock.size = dock_rect.size
	_landscape.size = size
	_landscape.queue_redraw()
	_petals.emission_rect_extents = Vector2(W / 2.0, 2.0)
	_petals.position = Vector2(W / 2.0, -4.0)


## Rooms are built the first time they are shown, and their baked art used to load on the main thread then
## (a 50-220 ms hitch on the first visit to each scene). Load every scene's art on background threads right after
## start-up and keep a reference so Room's own load() finds it cached. Purely a cache: nothing is shown or changed.
var _warm_paths: Array = []
var _warm_held: Array = []
var _room_warm_complete:bool=false
var _keepsake_poll:float=0.0
var _keepsake_sent:Dictionary={}
func _warm_room_art() -> void:
	var seen := {}
	for id in WorldData.layers:
		var manifest = WorldData.layers[id]
		if not manifest is Dictionary: continue
		var files: Array = []
		if manifest.get("ground") is Dictionary: files.append(str(manifest.ground.get("file", "")))
		for layer in manifest.get("layers", []): files.append(str(layer.get("file", "")))
		for f in files:
			if f == "" or f.begins_with("roomkit:"): continue
			var p: String = "res://assets/baked/" + f
			if seen.has(p) or not ResourceLoader.exists(p): continue
			seen[p] = true
			if ResourceLoader.load_threaded_request(p) == OK: _warm_paths.append(p)
	await load("res://entities/scene_warmup.gd").run(self)
	_room_warm_complete=true

func _collect_warm_art() -> void:
	for i in range(_warm_paths.size() - 1, -1, -1):
		var status := ResourceLoader.load_threaded_get_status(_warm_paths[i])
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		if status == ResourceLoader.THREAD_LOAD_LOADED: _warm_held.append(ResourceLoader.load_threaded_get(_warm_paths[i]))
		_warm_paths.remove_at(i)

func _discover_keepsakes()->void:
	if not VadsLink.connected:_keepsake_sent.clear()
	for c in get_tree().get_nodes_in_group("world_residents"):
		if not c.placed or c.is_walking() or _in_bed(c):continue
		var notes:Array=Economy.people.get(c.key,{}).get("keepsakes",{}).get("notes",[])
		if notes.any(func(n):return n.get("status")=="placed" and n.get("scene")==c.scene_id):
			Economy.answer({"id":"discovery-"+c.key+"-"+str(Time.get_ticks_usec()),"actor":c.key,"op":"keepsake","use":"discover","scene":c.scene_id})
		if not VadsLink.connected:continue
		# Replay durable discovery receipts after reconnect. The shared journal
		# deduplicates these IDs, even if a previous connection lost its reply.
		for note in notes:
			if not note.has("foundAt") or _keepsake_sent.has(note.id):continue
			VadsLink.send({"type":"economy.activity","actor":c.key,"id":"found-"+str(note.id),"at":note.foundAt,"action":"discover","name":"发现主人留下的心意","detail":note.text,"space":note.scene,"status":"complete"})
			_keepsake_sent[note.id]=true

func _process(delta: float) -> void:
	_self_care(delta)
	_idle_wander(delta)
	_flush_pending_say(SharedFeed.now_ms())
	_leftover_note(delta)
	_keepsake_poll+=delta
	if _keepsake_poll>=1:
		_keepsake_poll=0
		pass # Retired keepsake discovery; preserve historical save records.
	if not _warm_paths.is_empty(): _collect_warm_art()
	if _arcade != null and _arcade_show != ArcadePanel.available(view_scene): _layout()
	if _test_seconds < 0.0:
		return
	_test_clock += delta
	if _trace_file and _test_clock >= _next_log:
		_next_log = _test_clock + 0.25
		var line := "%.2f" % _test_clock
		for c in characters:
			line += " | %s %s %.0f %.0f %s" % [c.key, c.scene_id, c.feet.x, c.feet.y, "walk" if c.is_walking() else "still"]
		_trace_file.store_line(line)
		_trace_file.flush()
	if _test_clock >= _test_seconds:
		_test_seconds = -1.0
		_finish_test()


func _finish_test() -> void:
	if _trace_file:
		_trace_file.store_line("# reads %d" % SharedFeed.reads)
		_trace_file.close()
	if _shot != "":
		if _test_scene != "":
			follow = -1
			_show_room(_test_scene)
		if _test_pick >= 0:
			_on_character_picked(_test_pick)
		for c in characters:
			if c.key == _test_poke:
				c.poke()
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot)
	get_tree().quit()
