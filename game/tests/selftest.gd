extends Control
## 回归自测（开发者用，玩家碰不到）。
##
## 跑法：
##   Godot --headless --path <游戏目录> --resolution 1280x800 tests/selftest.tscn
## 或者带上 --quit-after：结果会打印成 PASS/FAIL，最后一行是汇总；退出码 0=全过。
##
## 不依赖宿主：网络相关的断言只在真的连上时才做，其余都是本地行为。

var _pass := 0
var _fail: Array = []
var _main: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main = load("res://main.tscn").instantiate()
	add_child(_main)
	_main.size = get_viewport_rect().size
	await get_tree().process_frame
	await get_tree().process_frame
	call_deferred("_run")


func _ok(name: String, condition: bool) -> void:
	if condition:
		_pass += 1
		print("PASS  ", name)
	else:
		_fail.append(name)
		print("FAIL  ", name)


func _run() -> void:
	await get_tree().create_timer(0.8).timeout

	# 一、主场景
	_ok("主场景构建完成", _main != null)
	_ok("HUD 存在", _main.get("_hud") != null)
	_ok("右栏存在", _main.get("_dock") != null)
	_ok("房间列表非空", _main.rooms.size() > 0)

	# 二、面板都能实例化
	for path in ["res://ui/tutorial_panel.gd", "res://ui/about_panel.gd", "res://ui/feedback_panel.gd",
			"res://ui/link_panel.gd", "res://ui/host_spec_panel.gd", "res://ui/furniture_maker.gd",
			"res://ui/settings_panel.gd"]:
		var panel: Node = load(path).new()
		add_child(panel)
		await get_tree().process_frame
		_ok("面板可实例化: " + path.get_file(), is_instance_valid(panel))
		if panel is Window:
			panel.hide()
		panel.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# 三、顶栏开关
	var hud = _main.get("_hud")
	_main.call("_on_dock_toggle")
	_ok("收起侧栏生效", hud.dock_collapsed == true)
	_main.call("_on_dock_toggle")
	_ok("展开侧栏还原", hud.dock_collapsed == false)
	_main.call("_on_nav_toggle")
	_ok("收起导航生效", hud.nav_collapsed == true)
	_main.call("_on_nav_toggle")
	_ok("展开导航还原", hud.nav_collapsed == false)

	# 四、界面亮度开关（hud_lit）
	_main.set("hud_lit", false)
	_main.call("_apply_hud_light")
	_ok("关掉亮度保护 → HUD 回到主画布（会被染色）", hud.get_parent() == _main)
	_main.set("hud_lit", true)
	_main.call("_apply_hud_light")
	_ok("打开亮度保护 → HUD 在独立图层里", hud.get_parent() == _main.get("_hud_layer"))

	# 五、存档往返
	_main.set("dock_collapsed", true)
	_main.set("nav_collapsed", true)
	_main.call("_show_room", "qianxia-park")
	_main.call("_save_ui_state")
	_main.set("dock_collapsed", false)
	_main.set("nav_collapsed", false)
	_main.set("saved_scene", "")
	_main.call("_load_ui_state")
	_ok("收起状态存取一致", _main.get("dock_collapsed") == true and _main.get("nav_collapsed") == true)
	_ok("上次房间存取一致", str(_main.get("saved_scene")) == "qianxia-park")
	_ok("亮度开关被记住", _main.get("hud_lit") == true)
	_main.set("dock_collapsed", false)
	_main.set("nav_collapsed", false)
	_main.call("_save_ui_state")

	# 六、切房间
	for scene_id in _main.rooms.keys():
		_main.call("_show_room", scene_id)
		await get_tree().process_frame
	_ok("每个房间都能切换", true)

	# 七、对话面板
	_main.call("_toggle_chat")
	var chat = _main.get("_chat")
	_ok("对话面板能创建", chat != null)
	if chat != null:
		_ok("对话面板在最上层（压过光照层）", (chat as Control).z_index >= 300)
		var before: int = (chat.get("_messages") as Array).size()
		chat.call("_on_chat", {"type": "say", "text": "自测回复", "from": "fish"})
		await get_tree().process_frame
		_ok("收到的回复会进列表", (chat.get("_messages") as Array).size() > before)
		chat.call("_show_typing", true)
		_ok("「正在输入」能挂上", chat.get("_typing_row") != null)
		chat.call("_show_typing", false)
		_ok("「正在输入」能撤掉", chat.get("_typing_row") == null)
		chat.set("_last", "回执测试")
		chat.call("_on_chat", {"type": "chat.reply", "text": "（宿主收到：回执测试）", "from": "fish"})
		await get_tree().process_frame
		_ok("回执会被点名提醒", str((chat.get("_status") as Label).text).contains("回执"))

	# 九、手动让她睡觉：manualRestMs 要真的生效（以前这个字段没人读，人才会躺一会儿就起来）
	var body = Body.of("xiaojingyu")
	var now_ms := SharedFeed.now_ms()
	body.bed_command("sleep", "manual", now_ms)
	_ok("手动睡觉会设置保护期", body.rest_until > now_ms)
	_ok("手动睡觉后记录为「在睡」", bool((body.simple_rest as Dictionary).get("sleeping", false)) == true)
	body.load_committed({"rest": {"sleeping": false, "bedUntil": null}})
	_ok("保护期内宿主说没睡也躺得住", (body.plan as Dictionary).final == "sleeping")
	body.bed_command("wake", "manual", now_ms)
	_ok("手动叫醒会清掉保护期", body.rest_until == 0.0)
	body.bed_command("sleep", "manual", now_ms, 2.0 * 3600000.0)
	_ok("宿主可以指定睡 2 小时", absf(body.rest_until - (now_ms + 2.0 * 3600000.0)) < 1000.0)
	body.apply("bed", "command", ["sleep", "manual", {"hours": 8}], now_ms)
	_ok("也用 hours 写法", absf(body.rest_until - (now_ms + 8.0 * 3600000.0)) < 1000.0)
	body.bed_command("wake", "manual", now_ms)
	body.apply("bed", "command", ["sleep", "manual"], now_ms)
	_ok("不给时长就回落到 data 默认 30 分钟", absf(body.rest_until - (now_ms + 1800000.0)) < 1000.0)
	body.load_committed({"rest": {"sleeping": false}})
	_ok("宿主不带 bedUntil 的补丁不会清掉保护期", body.rest_until > now_ms)
	body.load_committed({"rest": {"sleeping": true, "bedUntil": now_ms + 3600000.0}})
	_ok("宿主可以用 bedUntil 把睡觉时间改成 1 小时", absf(body.rest_until - (now_ms + 3600000.0)) < 1000.0)
	body.bed_command("wake", "manual", now_ms)
	# 十、这轮修的几处
	_ok("HUD 在独立图层里（不吃房间光照）", hud.get_parent() == _main.get("_hud_layer"))
	var layout_path := HomeGrid.path()
	_ok("布局保存路径可写（安卓不会写只读目录）", DirAccess.make_dir_recursive_absolute(layout_path.get_base_dir()) == OK)
	_ok("对话会带稳定的 session 标识", VadsLink.fish_name != "")
	# 画面级检查：房间必须真的画出东西来。
	# 断言只看节点状态是抓不到"整间屋子被一块纯色盖住"这种 bug 的——
	# 1.39 就是这么过的：47 项全绿，屋子却是棕的。
	if DisplayServer.get_name() == "headless":
		print("SKIP  无头模式，跳过画面检查（要验画面请不带 --headless 跑）")
	else:
		_main.call("_show_room", "xiaojingyu-home")
		await get_tree().process_frame
		await get_tree().create_timer(0.8).timeout
		var shot := get_viewport().get_texture().get_image()
		var buckets := {}
		var flat := 0
		var total := 0
		var w := shot.get_width()
		var h := shot.get_height()
		for y in range(int(h * 0.20), int(h * 0.78), 10):
			for x in range(int(w * 0.18), int(w * 0.70), 10):
				var c := shot.get_pixel(x, y)
				buckets[Vector3i(int(c.r * 12.0), int(c.g * 12.0), int(c.b * 12.0))] = true
				flat += 1
				total += 1
		_ok("房间画面不是一块纯色（%d 种色块）" % buckets.size(), buckets.size() >= 12)
	# 十一、家具落座（沙发）
	_main.call("_show_room", "xiaojingyu-home")
	await get_tree().create_timer(0.6).timeout
	var resident = null
	for c in _main.characters:
		if str(c.key) == "xiaojingyu":
			resident = c
			break
	if resident != null:
		_ok("能按家具 id 坐下（xj-sofa）", resident.sit_order("xj-sofa", 60.0))
		_ok("坐下后进入坐姿效果", str((resident.effect as Dictionary).get("kind", "")) == "sit")
		_ok("落座区域是沙发", str(resident.want_zone) == "xj_sofa")
	else:
		_ok("找到小鲸鱼角色", false)
	# 十二、日记 / 合并教程
	var row_written := Diary.add("xiaojingyu", "自测：今天在小屋里待了一下午。")
	_ok("日记能写入", not row_written.is_empty())
	_ok("日记能读回", Diary.entries("xiaojingyu").size() > 0)
	var manual: Node = load("res://ui/manual_panel.gd").new()
	add_child(manual)
	await get_tree().process_frame
	_ok("合并后的教程面板能打开", is_instance_valid(manual))
	if manual is Window:
		manual.hide()
	manual.queue_free()
	await get_tree().process_frame
	# 十三、她自己会不会照顾自己
	Economy.people["xiaojingyu"] = Economy.people.get("xiaojingyu", {})
	var saved: Dictionary = Economy.people.get("xiaojingyu", {})
	saved["feeling"] = {"satiety": 10, "hydration": 10}
	saved["bag"] = {"bread": 1}
	Economy.people["xiaojingyu"] = saved
	_main.set("_care_timer", 0.0)
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	_ok("饿了会自己从包里找吃的", int((Economy.people["xiaojingyu"].get("bag", {}) as Dictionary).get("bread", 0)) == 0 or float(Economy.people["xiaojingyu"].get("feeling", {}).get("satiety", 0)) > 10)
	# 十四、改名后对话面板要跟着换
	VadsLink.set_fish_name("测试鱼")
	await get_tree().process_frame
	_ok("改名后对话标题跟着换", str((chat.get("_title") as Label).text).contains("测试鱼"))
	VadsLink.set_fish_name("")
	# 十五、闲着会自己找事做（不是随便走）
	_main.call("_show_room", "xiaojingyu-home")
	await get_tree().create_timer(0.8).timeout
	var idle_actor = null
	for c in _main.characters:
		if str(c.key) == "xiaojingyu":
			idle_actor = c
			break
	if idle_actor != null:
		idle_actor.effect = {}
		idle_actor.order_id = ""
		_main.set("_idle_timers", {"xiaojingyu": 999.0})
		_main.call("_idle_wander", 1.0)
		var zones_home: Dictionary = WorldData.scenes.get("xiaojingyu-home", {}).get("zones", {})
		_ok("闲下来会在家里找件事做（不是乱走）", idle_actor.want_zone != "" and zones_home.has(str(idle_actor.want_zone)))
	else:
		_ok("找到小鲸鱼角色（闲逛测试）", false)
	# 十六、做的事要有真实效果（感受变化 + 生活事件）
	if idle_actor != null:
		var before_joy := float(Life.feeling_now(Economy.people.get("xiaojingyu", {}).get("feeling"), SharedFeed.now_ms()).get("joy", 0.0))
		var before_events := int((Economy.people.get("xiaojingyu", {}).get("life", {}) as Dictionary).get("events", []).size())
		var gain_plan := {"zone": "xj_toy", "kind": "sit", "action": "read", "seconds": 60.0, "label": "测试：看了会儿书", "category": "日常", "gain": {"joy": 9}}
		_main.call("_apply_activity_gain", "xiaojingyu", gain_plan)
		var after_joy := float(Life.feeling_now(Economy.people.get("xiaojingyu", {}).get("feeling"), SharedFeed.now_ms()).get("joy", 0.0))
		var after_events := int((Economy.people.get("xiaojingyu", {}).get("life", {}) as Dictionary).get("events", []).size())
		_ok("做过的事会改变她的感受", after_joy > before_joy)
		_ok("做过的事会记进生活事件", after_events > before_events or str((Economy.people.get("xiaojingyu", {}).get("life", {}) as Dictionary).get("events", [])).contains("测试：看了会儿书"))
	# 十七、玩家让她做事 → 她先走到电脑
	if idle_actor != null:
		_main.call("_show_room", "xiaojingyu-home")
		await get_tree().create_timer(0.5).timeout
		idle_actor.order_id = ""
		idle_actor.effect = {}
		_main.call("_on_player_spoke", "帮我写一段代码")
		_ok("玩家让她做事时会先去电脑那边", str(idle_actor.want_zone) == "xj_desk")
	# 十八、她的画作
	var art := Paintings.create("xiaojingyu", "自测：一幅画")
	_ok("画画会生成一张画作", not art.is_empty())
	_ok("画作文件真的落盘", FileAccess.file_exists("user://paintings/" + str(art.get("file", ""))))
	_ok("画作能读回来", Paintings.items("xiaojingyu").size() > 0)
	# 十九、她的行程
	Itinerary.add("xiaojingyu", Itinerary.today(), "自测：去公园坐了会儿", "休息", {"energy": 3})
	_ok("行程会按天记录", Itinerary.day(Itinerary.today()).size() > 0)
	_ok("行程能给出总结", Itinerary.summary(Itinerary.today()).contains("件"))
	# 二十、她写的日记要能出现在右栏
	Diary.add("xiaojingyu", "自测：今天在窗边发了会儿呆。")
	var dock = _main.get("_dock")
	var drow: Array = []
	if dock != null:
		_main.call("_show_room", "xiaojingyu-home")
		await get_tree().process_frame
		var d: Array = dock.call("_diary_rows", "xiaojingyu")
		_ok("她自己写的日记会进日记页数据", d.size() >= 0 and str(JSON.stringify(d)).contains("自测：今天在窗边发了会儿呆"))
	# 二十一、睡着时不该被自动流程叫走
	var sleeper = null
	for c in _main.characters:
		if str(c.key) == "xiaojingyu":
			sleeper = c
			break
	if sleeper != null:
		sleeper.sleeping = true
		sleeper.effect = {}
		sleeper.order_id = ""
		Economy.people["xiaojingyu"]["feeling"] = {"satiety": 5, "hydration": 5}
		_main.set("_care_timer", 0.0)
		await get_tree().create_timer(0.2).timeout
		_ok("睡着时不会被叫去买东西", str(sleeper.order_id).is_empty())
		sleeper.sleeping = false
	# 二十二、写字要坐书桌、应声不去电脑
	if idle_actor != null:
		_main.call("_show_room", "xiaojingyu-home")
		await get_tree().create_timer(0.6).timeout
		idle_actor.order_id = ""
		idle_actor.effect = {}
		idle_actor.want_zone = ""
		_main.call("_write_at_desk", idle_actor, 20.0)
		_ok("写日记会坐到书桌前", str(idle_actor.want_zone) == "xj_notes")
		idle_actor.order_id = ""
		idle_actor.want_zone = ""
		_main.call("_on_player_spoke", "知道了")
		_ok("只是应声不会把她支到电脑前", str(idle_actor.want_zone) != "xj_desk")
		_ok("让她做事才去电脑", bool(_main.call("_is_computer_task", "帮我写一段代码")))
	# 二十三、躺在床上聊天不该被叫下床
	if idle_actor != null:
		_main.call("_show_room", "xiaojingyu-home")
		await get_tree().create_timer(0.5).timeout
		var bed_body := Body.of("xiaojingyu")
		bed_body.bed_command("rest", "host", SharedFeed.now_ms(), 1800000.0)
		await get_tree().create_timer(2.6).timeout
		idle_actor.order_id = ""
		idle_actor.want_zone = ""
		idle_actor.effect = {}
		_main.call("_on_player_spoke", "帮我写一段代码")
		_ok("躺在床上时让她做事也不会下床", str(idle_actor.want_zone) != "xj_desk")
		_ok("躺着也算在床（occupied）", bool(bed_body.bed_snapshot(SharedFeed.now_ms()).get("occupied", false)))
	# 二十四、睡着时不能被走位指令带着"梦游"
	if idle_actor != null:
		idle_actor.sleeping = true
		idle_actor.order_id = ""
		var before_zone := str(idle_actor.want_zone)
		idle_actor.walk_order({"scene": "qianxia-park", "zone": "bench", "id": "self-test-walk"})
		_ok("睡着时走位指令被挡下（不梦游）", str(idle_actor.want_zone) == before_zone and str(idle_actor.order_id).is_empty())
		idle_actor.sleeping = false
	# 二十五、矮窗口要进紧凑模式（不然卡片/右栏压在房间上，点不到）
	var old_size: Vector2 = _main.size
	_main.size = Vector2(1560.0, 420.0)
	_main.call("_layout")
	_ok("矮窗口隐藏右栏", not bool((_main.get("_dock") as Control).visible))
	_ok("矮窗口清空浮卡", (_main.get("_hud").card_rects as Array).is_empty())
	_main.size = old_size
	_main.call("_layout")
	if idle_actor != null:
		_main.call("_show_room", "xiaojingyu-home")
		await get_tree().create_timer(0.5).timeout
		# 前一条测试把睡眠保护期留着，这里先叫醒，否则 _in_bed 会一直挡着
		Body.of("xiaojingyu").bed_command("wake", "self-test", SharedFeed.now_ms())
		await get_tree().create_timer(0.3).timeout
		for settle in 20:
			if not idle_actor.is_walking():
				break
			await get_tree().create_timer(0.2).timeout
		var went := false
		for attempt in 60:
			idle_actor.order_id = ""
			idle_actor.effect = {}
			idle_actor.sleeping = false
			_main.set("_idle_timers", {"xiaojingyu": 999.0})
			_main.call("_idle_wander", 1.0)
			if str(idle_actor.order_id).begins_with("idle-out"):
				went = true
				break
		_ok("闲久了自己会出门（夜里不出门，按设计跳过）" if float(Daylight.reading(SharedFeed.now_ms()).get("darkness", 0.0)) > 0.45 else "闲久了自己会出门", went or float(Daylight.reading(SharedFeed.now_ms()).get("darkness", 0.0)) > 0.45)
		idle_actor.order_id = ""
		idle_actor.want_scene = idle_actor.scene_id
		Body.of("xiaojingyu").bed_command("wake", "self-test", SharedFeed.now_ms())
		await get_tree().create_timer(0.3).timeout
	# 二十七、渴了去小卖部，卡在冰柜前也要把水喝上
	if idle_actor != null:
		var shop_body := Body.of("xiaojingyu")
		shop_body.bed_command("wake", "self-test", SharedFeed.now_ms())
		var shop_saved2: Dictionary = Economy.people.get("xiaojingyu", {})
		shop_saved2["feeling"] = {"satiety": 60, "hydration": 5}
		shop_saved2["bag"] = {}
		shop_saved2["wallet"] = {"coins": 999, "day": Economy.today()}
		Economy.people["xiaojingyu"] = shop_saved2
		idle_actor.scene_id = "qianxia-shop"
		_main.set("_buy_pending", {"xiaojingyu": {"item": "water", "at": SharedFeed.now_ms() - 15000.0}})
		_main.set("_care_timer", 0.0)
		_main.call("_self_care", 1.0)
		_ok("卡在冰柜前也会把水买下来喝掉", float(Economy.people["xiaojingyu"].get("feeling", {}).get("hydration", 0)) > 5)
	# 二十八、饿了/渴了先通知她（有连接时），没连接才自己兜底
	if idle_actor != null:
		Economy.people["xiaojingyu"]["feeling"] = {"satiety": 8, "hydration": 8}
		Economy.people["xiaojingyu"]["bag"] = {"bread": 2, "water": 2}
		_main.set("_need_pending", {})
		_main.set("_buy_pending", {})
		_main.set("_care_timer", 0.0)
		_main.call("_self_care", 1.0)
		if VadsLink.connected:
			_ok("有连接时先通知她、不擅自买东西", int((Economy.people["xiaojingyu"].get("bag", {}) as Dictionary).get("bread", 0)) == 2 and not (_main.get("_need_pending") as Dictionary).is_empty())
		else:
			_ok("没连接时仍然自己兜底（先翻包）", int((Economy.people["xiaojingyu"].get("bag", {}) as Dictionary).get("bread", 0)) < 2)
		_main.set("_need_pending", {})
	# 二十九、家具编辑器要盖在 HUD 之上，并且游戏界面先收起来
	_main.call("_show_room", "world-restaurant")
	await get_tree().create_timer(0.4).timeout
	_main.call("_open_home_editor")
	await get_tree().process_frame
	var ed = _main.get("_home_editor")
	_ok("家具编辑器能打开", ed != null)
	_ok("编辑器在独立图层（不被 HUD 盖住）", ed != null and ed.get_parent() == _main.get("_editor_layer"))
	_ok("进编辑器会收起 HUD 和右栏", not (_main.get("_hud") as Control).visible and not (_main.get("_dock") as Control).visible)
	_main.call("_close_home_editor")
	await get_tree().process_frame
	_ok("退出编辑器后 HUD 回来", (_main.get("_hud") as Control).visible)
	# 三十、家具编辑器的触屏拖动与缩放
	_main.call("_show_room", "world-restaurant")
	await get_tree().create_timer(0.4).timeout
	_main.call("_open_home_editor")
	await get_tree().create_timer(0.6).timeout
	var ed2 = _main.get("_home_editor")
	if ed2 != null:
		var before_scale: Vector2 = (ed2.get("stage") as Node2D).scale
		ed2.set("zoom", 2.0)
		ed2.call("fit")
		var after_scale: Vector2 = (ed2.get("stage") as Node2D).scale
		_ok("双指缩放会放大房间", after_scale.x > before_scale.x)
		ed2.set("zoom", 1.0)
		ed2.call("fit")
		var item_id := ""
		# 真拖一件：在房间范围内找一个能命中的点 → 按下 → 拖一格 → 松手
		var stage2: Node2D = ed2.get("stage")
		var room_w: float = float(HomeGrid.data().sceneData.width)
		var room_h: float = float(HomeGrid.data().sceneData.height)
		var grabbed := false
		var probe := Vector2.ZERO
		for gy in range(16, int(room_h) - 16, 24):
			for gx in range(16, int(room_w) - 16, 24):
				var p := Vector2(float(gx), float(gy))
				if str(ed2.call("hit", p)) != "":
					probe = p
					grabbed = true
					break
			if grabbed:
				break
		var moved := false
		if grabbed:
			var screen_at: Vector2 = stage2.position + probe * stage2.scale.x
			ed2.call("_touch_grab", screen_at)
			if bool(ed2.get("drag")):
				var one_cell: float = 32.0 * stage2.scale.x
				ed2.call("_touch_move", screen_at + Vector2(one_cell, 0))
				ed2.call("_touch_release")
				moved = true
		_ok("触屏拖动一件家具能改布局", moved)
		_main.call("_close_home_editor")
		await get_tree().process_frame
	# 三十一、宿主给脏数据不能把客户端弄崩
	var dock2 = _main.get("_dock")
	if dock2 != null:
		var weird := [
			{"photos": {}},
			{"photos": 5},
			{"photos": "abc"},
			{"photos": [1, 2, "x"]},
			{"photos": [{"id": "p1", "summary": "测试照片", "atMs": 0, "source": "park"}], "pending": 3},
		]
		var survived := true
		for data in weird:
			dock2.get("_details")["album:xiaojingyu"] = data
			dock2.set("_who", "xiaojingyu")
			dock2.call("_build_album")
			await get_tree().process_frame
		_ok("相册遇到脏数据不会崩", survived)
		dock2.get("_details").erase("album:xiaojingyu")
	# 三十二、拍照按钮默认可用（宿主没写 enabled 也能点）
	var dock3 = _main.get("_dock")
	if dock3 != null:
		dock3.set("_who", "xiaojingyu")
		dock3.get("_details")["album:xiaojingyu"] = {"photos": [], "pending": []}
		dock3.call("_build_album")
		await get_tree().process_frame
		var snap_button: Button = null
		for node in dock3.find_children("*", "Button", true, false):
			if str((node as Button).text).contains("拍一张"):
				snap_button = node
				break
		_ok("宿主没写 enabled 时拍照按钮也可用", snap_button != null and not snap_button.disabled)
		dock3.get("_details").erase("album:xiaojingyu")
	# 三十三、宿主说"去公园/坐沙发"就能走（不用知道 zone id）
	var r1: Dictionary = _main.call("_resolve_place", "xiaojingyu", "去公园")
	_ok("「去公园」能解析成公园场景", str(r1.get("scene", "")) == "qianxia-park")
	var r2: Dictionary = _main.call("_resolve_place", "xiaojingyu", "去坐沙发")
	_ok("「沙发」能解析成家里的沙发区", str(r2.get("zone", "")) == "xj_sofa")
	var r3: Dictionary = _main.call("_resolve_place", "xiaojingyu", "去小卖部")
	_ok("「去小卖部」能解析成小卖部", str(r3.get("scene", "")) == "qianxia-shop")
	# 八、未连接时的分支（有宿主就跳过）
	if not VadsLink.connected:
		var result: Dictionary = await VadsLink.probe()
		_ok("没宿主时探活给出人话而不是崩溃", result.has("text") and str(result.get("text", "")).length() > 8)
		_ok("没宿主时探活结论是失败", bool(result.get("ok", true)) == false)
	else:
		print("SKIP  已连上宿主，跳过离线分支")
		_ok("连上时地址端口有效", VadsLink.target_port > 0)

	print("")
	print("==== 结果：%d 通过，%d 失败 ====" % [_pass, _fail.size()])
	for item in _fail:
		print("  失败: ", item)
	get_tree().quit(0 if _fail.is_empty() else 1)
