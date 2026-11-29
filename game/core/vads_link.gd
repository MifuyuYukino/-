extends Node
## The connection to VADS. VADS publishes a port and a one-time token in its data folder; this reads them and connects.
## While connected, world data arrives here directly and the game does not open shared.json.

## INTERFACE: the game's side of the host link. Full reference: ../docs/INTERFACES.md
## Reads <data>/world/game-link.json: port (required), token (required), at (optional).
## Messages are one JSON object per line.
##   Sends:    hello (token, game, actions, economy, walk, residents), ping, quit, action.phase and action.finished through Actions, economy.result through Economy, walk.arrived through Character.
##   Also sends panel.get and panel.do through Dock, seat.result through Seats, entry.result through Entry, body.state through Body.
##   Receives: welcome (residents: true when the game owns the bodies), world (presence), clock (now), weather (reading), pong, quit, action.start, action.done, action.interrupt, action.skip, economy.do, walk.go, panel.data, panel.did, seat.claim, seat.release, entry.route, entry.pass, entry.revoke, body.sync, body.do, body.get.
signal connection_changed(connected: bool)
signal walk_ordered
## 宿主问"她能去哪"：{"type":"places.get"}
signal places_requested(frame: Dictionary)
signal restaurant_requested(frame: Dictionary)
signal panel_arrived(frame: Dictionary)
## 宿主发来的对话（她说话 / 旁白）
signal chat_arrived(frame: Dictionary)
## 她写了一条日记
signal diary_arrived(row: Dictionary)
## 她改名字了（对话面板要跟着换标题）
signal fish_name_changed(name: String)
## 宿主让某位住户坐到某件家具上（body.do 的 part 是模块 id）
signal sit_ordered(actor: String, part: String, seconds: float)
## True once VADS has agreed the game owns where everyone is.
var owns_bodies := false
var social_enabled := false
signal panel_done(frame: Dictionary)

const ResidentSleep = preload("res://core/resident_sleep.gd")
const WorldRules = preload("res://core/world_rules.gd")
const Records = preload("res://core/arcade_records.gd")
const Board = preload("res://core/arcade_board.gd")
const Strategy = preload("res://core/arcade_strategy.gd")
var _board_jobs := {}
const Hall = preload("res://core/arcade_hall.gd")
var _hall := Hall.new()
var arcade_view := {"sessions":{},"history":[],"rules":{}}
const BodySave = preload("res://core/body_save.gd")
var body_persistence := false

const ToolPoses = preload("res://core/tool_poses.gd")

const RETRY := 2.0
const PING := 2.0
const SILENT := 30.0
const HELLO := 4.0
const UNIT_FIRST_LINK := 30.0 # launched by VADS: leave if it never answers
const UNIT_LOST_LINK := 6.0 # or if it goes away, so no orphan is left behind

var connected := false
## 最近一次连不上的原因（给界面显示用，空 = 没问题）
var last_problem := ""
var last_problem_code := ""
## Optional welcome.host metadata; missing metadata preserves the VADS audio contract.
var host_name := "机器人软件"
## 对话里显示的名字：宿主用 welcome.fishName（或 welcome.resident）告诉游戏她叫什么
var fish_name := "肥鱼"
## 玩家自己设的名字（设了就不再跟宿主的 fishName 走）
var fish_name_custom := ""
var supports_audio_settings := true

var _peer: StreamPeerTCP = null
var _sent_hello := false
var _token := ""
## 玩家手动指定的宿主（连接设置里填的），优先级高于 game-link.json
var manual_host := ""
var manual_port := 0
var manual_token := ""
## 当前正在尝试的地址，界面拿来显示
var target_host := "127.0.0.1"
var target_port := 18791
## 最近 60 条连接事件，供「连接设置」里查看/复制
var _log_lines: Array = []
var _pong_at := 0.0
## 已经在日志里提过的未知帧类型（同一种只提一次，免得刷屏）
var _unknown_seen := {}
var _buffer := PackedByteArray()
var _retry := 0.0
var _ping := 0.0
var _heard := 0.0
var _clock := 0.0
var _began := 0.0
var _unit := false
var _lost_at := 0.0
var _diag_prints := 0


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--body-lab") or OS.get_cmdline_user_args().has("--home-editor"): return
	_load_endpoint()
	_unit = OS.get_cmdline_user_args().has("--unit")
	get_tree().auto_accept_quit = false
	_try_connect()


func _notification(what: int) -> void:
	if OS.get_cmdline_user_args().has("--home-editor"):return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave_together()


## Notify intentional window closure; VADS stays available to reopen the game.
func leave_together() -> void:
	if connected and _peer:
		_write({"type": "quit"})
		_peer.poll()
	get_tree().quit()


func _process(delta: float) -> void:
	if OS.get_cmdline_user_args().has("--body-lab") or OS.get_cmdline_user_args().has("--home-editor"): return
	_collect_boards()
	if connected and owns_bodies: _hall.advance(delta)
	_clock += delta
	if _unit and not connected and _clock - _lost_at > (UNIT_LOST_LINK if _lost_at > 0.0 else UNIT_FIRST_LINK):
		get_tree().quit()
		return
	if _peer == null:
		_retry -= delta
		if _retry <= 0.0:
			_try_connect()
		return
	_peer.poll()
	var status := _peer.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING:
		if _clock - _began > HELLO:
			_drop()
		return
	if status != StreamPeerTCP.STATUS_CONNECTED:
		_drop()
		return
	if not _sent_hello:
		_sent_hello = true
		_write({"type": "hello", "token": _token, "game": "cabin-world", "furnitureMaker":1, "restaurant": 2, "personal":1, "residentRegistry":1, "actions": 1, "economy": 1, "walk": 1, "go": 1, "places": 1, "residents": 1, "arcadeProfiles": Hall.profiles(), "worldRules": 1, "social": 1, "bodySave": 1, "sleepProfiles": ResidentSleep.profiles(), "toolPoses": ToolPoses.profiles()})
		_heard = _clock
	_read()
	if _peer == null:
		return
	if not connected and _clock - _began > HELLO:
		last_problem_code = "no_welcome"
		last_problem = "%s:%d 能连上，但它没回 welcome（口令可能不对）" % [target_host, target_port]
		_drop() # wrong or old token: VADS said nothing
		return
	if connected:
		last_problem = ""
		last_problem_code = ""
		_ping -= delta
		if _ping <= 0.0:
			_ping = PING
			_write({"type": "ping"})
		if _clock - _heard > SILENT:
			_drop()


func _try_connect() -> void:
	_retry = RETRY
	var link_port := 0
	var link_token := ""
	var link_host := ""
	var file := SharedFeed.data_dir.path_join("world").path_join("game-link.json")
	if FileAccess.file_exists(file):
		var info = JSON.parse_string(FileAccess.get_file_as_string(file))
		if info is Dictionary and info.has("port") and info.has("token"):
			link_port = int(info["port"])
			link_token = str(info["token"])
			link_host = str(info.get("host", "127.0.0.1"))
	# 玩家在「连接设置」里手动填的地址优先于 game-link.json：手机上没有宿主写这个文件时全靠它
	if not manual_host.is_empty() and manual_port > 0:
		link_host = manual_host
		link_port = manual_port
		link_token = manual_token
	if link_port == 0:
		# 手机端：没有 game-link.json 时直接找本机固定端口
		link_port = 18791
		link_token = "dshcabin"
	if link_host.is_empty():
		link_host = "127.0.0.1"
	target_host = link_host
	target_port = link_port
	_token = link_token
	var peer := StreamPeerTCP.new()
	var err := peer.connect_to_host(link_host, link_port)
	if _diag_prints < 6 and (err != OK or _peer == null):
		_diag_prints += 1
		print("[link] try ", link_host, ":", link_port, " token=", link_token, " err=", err)
	if err != OK:
		last_problem_code = "refused"
		last_problem = "连不上 %s:%d（端口没开，或地址写错）" % [link_host, link_port]
		return
	_peer = peer
	_sent_hello = false
	_buffer.clear()
	_began = _clock


## 手动指定的宿主地址（空 = 用 game-link.json 或默认 127.0.0.1:18791）
## 玩家在连接设置里改她的名字（留空 = 回到宿主给的名字）
func set_fish_name(name: String) -> void:
	fish_name_custom = name.strip_edges().left(24)
	fish_name = fish_name_custom if not fish_name_custom.is_empty() else "肥鱼"
	_save_endpoint()
	fish_name_changed.emit(fish_name)


func apply_endpoint(host: String, port: int, token: String) -> void:
	manual_host = host.strip_edges()
	manual_port = port
	manual_token = token.strip_edges()
	_save_endpoint()
	reconnect_now()


func clear_endpoint() -> void:
	manual_host = ""
	manual_port = 0
	manual_token = ""
	_save_endpoint()
	reconnect_now()



## 一次性链路自检：另开一条连接试握手，把结果说成人话。不会动现有连接。
func probe() -> Dictionary:
	var host := target_host
	var port := target_port
	var token := _token
	if not manual_host.is_empty() and manual_port > 0:
		host = manual_host
		port = manual_port
		token = manual_token
	var peer := StreamPeerTCP.new()
	var err := peer.connect_to_host(host, port)
	if err != OK:
		return {"ok": false, "text": "连不上 %s:%d：端口没开，或者地址写错了。" % [host, port]}
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 4000:
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_ERROR:
			peer.disconnect_from_host()
			return {"ok": false, "text": "%s:%d 拒绝连接：那个端口上没人在听（宿主没起）。" % [host, port]}
		if st == StreamPeerTCP.STATUS_CONNECTED:
			break
		await get_tree().process_frame
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		peer.disconnect_from_host()
		return {"ok": false, "text": "%s:%d 四秒内没连上：地址不对，或不在同一个网络。" % [host, port]}
	peer.put_data((JSON.stringify({"type": "hello", "token": token, "game": "cabin-world"}) + "\n").to_utf8_buffer())
	var sent_at := Time.get_ticks_msec()
	var incoming := ""
	while Time.get_ticks_msec() - sent_at < 4000:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var available := peer.get_available_bytes()
		if available > 0:
			var chunk = peer.get_data(available)
			if chunk[0] == OK:
				incoming += (chunk[1] as PackedByteArray).get_string_from_utf8()
				var at := incoming.find("\n")
				while at >= 0:
					var line := incoming.substr(0, at).strip_edges()
					incoming = incoming.substr(at + 1)
					at = incoming.find("\n")
					var frame = JSON.parse_string(line)
					if frame is Dictionary and str(frame.get("type", "")) == "welcome":
						var who := str(frame.get("name", "宿主"))
						peer.disconnect_from_host()
						return {"ok": true, "text": "通了：它是「%s」，握手正常，可以保存了。" % who}
		await get_tree().process_frame
	peer.disconnect_from_host()
	return {"ok": false, "text": "%s:%d 能连上，但它没回 welcome：口令不对，或者那端口不是小屋宿主。" % [host, port]}

func reconnect_now() -> void:
	if _peer != null:
		_drop()
	_retry = 0.0
	_try_connect()


func _endpoint_file() -> String:
	return "user://link.cfg"


func _load_endpoint() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_endpoint_file()) != OK:
		return
	manual_host = str(cfg.get_value("link", "host", ""))
	manual_port = int(cfg.get_value("link", "port", 0))
	manual_token = str(cfg.get_value("link", "token", ""))
	fish_name_custom = str(cfg.get_value("link", "fish_name", ""))
	fish_name = fish_name_custom if not fish_name_custom.is_empty() else fish_name


func _save_endpoint() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_endpoint_file())
	cfg.set_value("link", "host", manual_host)
	cfg.set_value("link", "port", manual_port)
	cfg.set_value("link", "token", manual_token)
	cfg.set_value("link", "fish_name", fish_name_custom)
	cfg.save(_endpoint_file())


func send(frame: Dictionary) -> void:
	if connected:
		_write(frame)


func _write(frame: Dictionary) -> void:
	if _peer:
		_peer.put_data((JSON.stringify(frame, "", false, true) + "\n").to_utf8_buffer())


func _read() -> void:
	var available := _peer.get_available_bytes()
	if available <= 0:
		return
	var got := _peer.get_data(available)
	if got[0] != OK:
		_drop()
		return
	_buffer.append_array(got[1])
	if _buffer.size()>36*1024*1024:
		_drop();return
	_heard = _clock
	while true:
		var at := _buffer.find(10)
		if at < 0:
			return
		var line := _buffer.slice(0, at).get_string_from_utf8()
		_buffer = _buffer.slice(at + 1)
		var frame = JSON.parse_string(line)
		if frame == null and not line.strip_edges().is_empty():
			# 解析失败时把前 120 字记下来，不然只能看到引擎的报错
			note("收到无法解析的帧: " + line.left(120))
		if frame is Dictionary:
			_handle(frame)
			if _peer == null:
				return


func _handle(frame: Dictionary) -> void:
	# Deleted identities retain recovery saves, but stale hosts may not act on them.
	var removed_actor:String=str(frame.get("actor",frame.get("owner","")))
	if removed_actor!="" and load("res://core/resident_registry.gd").removed(removed_actor) and frame.get("type")!="resident.do":
		var responses:={"economy.do":"economy.result","personal.do":"personal.result","body.open":"body.saved","body.patch":"body.saved","body.get":"body.state","body.do":"body.state","body.sync":"body.state","seat.claim":"seat.result","walk.go":"walk.arrived","restaurant.do":"restaurant.result","restaurant.get":"restaurant.result","entry.route":"entry.result","entry.pass":"entry.result","action.start":"action.cancelled"}
		if responses.has(frame.get("type")):send({"type":responses[frame.type],"id":frame.get("id",""),"actor":removed_actor,"ok":false,"error":"住户已删除"})
		return
	match frame.get("type"):
		"welcome":
			var host_info: Dictionary = frame.get("host", {}) if frame.get("host", {}) is Dictionary else {}
			host_name = str(host_info.get("name", "VADS")).strip_edges().left(40)
			if host_name.is_empty(): host_name = "机器人软件"
			supports_audio_settings = host_info.get("audioSettings", true) == true
			# 有些宿主把 clock / presence / weather 直接塞在 welcome 里，而不是单独发帧——
			# 不认这几种写法，状态栏会一直卡在「等待时钟 / 离线」。
			if frame.has("name") and host_name == "VADS":
				var top_name := str(frame["name"]).strip_edges().left(40)
				if not top_name.is_empty(): host_name = top_name
			# 她叫什么：宿主可以用 fishName / resident / npc / fish 告诉她名字，不给就还是「肥鱼」
			for key in ["fishName", "resident", "npc", "fish"]:
				var given := str(frame.get(key, "")).strip_edges().left(24)
				if not given.is_empty():
					fish_name = given
					break
			var inline_clock = frame.get("clock", null)
			if inline_clock is Dictionary and inline_clock.has("now"):
				SharedFeed.set_clock(float(inline_clock["now"]))
			elif inline_clock is float or inline_clock is int:
				SharedFeed.set_clock(float(inline_clock))
			var inline_presence = frame.get("presence", null)
			if inline_presence is Dictionary:
				SharedFeed.receive(inline_presence)
			var inline_weather = frame.get("weather", null)
			if inline_weather is Dictionary:
				SharedFeed.weather = inline_weather
			connected = true
			owns_bodies = frame.get("residents") == true
			body_persistence = owns_bodies and frame.get("bodySave") == 1
			social_enabled = owns_bodies and frame.get("social") == 1
			if body_persistence:
				BodySave.load_rows()
				for actor in BodySave.people:
					if not load("res://core/resident_registry.gd").removed(actor):Body.of(actor).load_committed(BodySave.people[actor])
			_ping = 0.0
			SharedFeed.set_link(true)
			connection_changed.emit(true)
			note("已连上 %s:%d（%s）" % [target_host, target_port, host_name])
			_ping = 0.0
			_write({"type": "ping"})
			print("[link] connected to ", host_name, " owns_bodies=", owns_bodies)
		"world":
			SharedFeed.receive(frame.get("presence", {}))
		"clock":
			SharedFeed.set_clock(float(frame.get("now", 0)))
		"weather":
			if frame.has("reading"): SharedFeed.weather = frame.reading
			if frame.has("local"): SharedFeed.local_weather = frame.local
		"quit":
			get_tree().quit()
		"window.show":
			if DisplayServer.get_name() != "headless":
				if get_window().mode == Window.MODE_MINIMIZED:
					get_window().mode = Window.MODE_WINDOWED
				get_window().show()
				get_window().grab_focus()
		"economy.do":
			Economy.handle(frame)
		"walk.go", "walk.cancel", "go":
			# go = {"type":"go","actor":"xiaojingyu","to":"公园"}：说人话就能走，
			# 由主场景把"公园/沙发/鱼缸"翻成场景 + 区域；认不出会回 walk.arrived(denied)
			if str(frame.get("type", "")) == "go":
				walk_ordered.emit({"type": "walk.go", "id": frame.get("id", ""), "actor": frame.get("actor", ""),
					"place": frame.get("to", frame.get("place", ""))})
			else:
				walk_ordered.emit(frame)
		"places.get":
			places_requested.emit(frame)
		"restaurant.do", "restaurant.get":
			restaurant_requested.emit(frame)
		"resident.do":
			var reply:Dictionary=load("res://core/resident_registry.gd").accept(frame)
			send(reply.merged({"type":"resident.result","id":frame.get("id",""),"actor":frame.get("actor","")}))
			if reply.get("ok",false) and frame.get("action") in ["remove","rename_home"]:
				send({"type":"resident.changed","actor":frame.get("actor",""),"removed":frame.get("action")=="remove"})
		"furniture.do":
			var reply:Dictionary=load("res://core/furniture_maker.gd").accept(frame)
			send(reply.merged({"type":"furniture.result","id":frame.get("id",""),"actor":frame.get("actor","")}))
		"personal.do":
			var reply:Dictionary=load("res://core/resident_personal.gd").accept(frame)
			send(reply.merged({"type":"personal.result","id":frame.get("id",""),"actor":frame.get("actor","")}))
		"diary":
			# 她自己写日记：{"type":"diary","actor":"xiaojingyu","text":"...","day":"2026-11-27"}
			var wrote: Dictionary = Diary.add(str(frame.get("actor", "xiaojingyu")), str(frame.get("text", "")), str(frame.get("day", "")))
			if not wrote.is_empty():
				diary_arrived.emit(wrote)
		"chat.reply", "chat.message", "chat":
			chat_arrived.emit(frame)
		"panel.data":
			panel_arrived.emit(frame)
		"panel.did":
			panel_done.emit(frame)
		"body.open", "body.patch":
			if body_persistence:
				var reply := BodySave.accept(frame)
				if reply.ok:
					var b := Body.of(frame.actor)
					var changes: Dictionary = frame.get("patch", {}).duplicate()
					# The staged computer is replayed live, including its current job.
					# Its durable snapshot is used on restart, never as a tool event.
					changes.erase("computer")
					if frame.type == "body.open" and not reply.state.has("bed"):
						b.load_committed(reply.state)
					else:
						b.load_committed(changes)
				reply.merge({"type": "body.saved", "actor": frame.actor, "id": frame.id})
				send(reply)
		"arcade.view":
			if owns_bodies and frame.get("sessions") is Dictionary:
				arcade_view = {"sessions":Board.restore_numbers(frame.sessions),"history":frame.get("history",[]),"rules":frame.get("rules",{})}
		"arcade.watch":
			if owns_bodies: _hall.watch(frame)
		"arcade.records":
			if owns_bodies and frame.get("history") is Array:
				var history = Records.merge_history(frame.history)
				send({"type":"arcade.history","id":frame.id,"ok":history!=null,"history":history})
		"rules.ask":
			if owns_bodies:
				_answer_rule(frame)
		"body.sleep":
			var profile: Dictionary = Residents.person(str(frame.actor)).get("sleep", {})
			if owns_bodies and not profile.is_empty():
				var decision := ResidentSleep.decide(profile, frame.facts)
				# 玩家亲手让她躺下的这段时间里别回答"该起床了"，否则宿主会照做，她躺一会儿就下床
				var who := str(frame.actor)
				if decision == "wake" and Body.known(who) and SharedFeed.now_ms() < Body.of(who).rest_until:
					decision = "idle"
				send({"type": "body.sleepPlan", "id": frame.id, "actor": frame.actor, "decision": decision})
		"body.tool":
			if owns_bodies:
				var visual := ToolPoses.resolve(frame.actor, frame.name, frame.location)
				send({"type": "body.toolPose", "actor": frame.actor, "name": frame.name, "location": frame.location, "visual": visual})
		"body.sync", "body.do", "body.get":
			# body.do 的 part 若是家具模块 id（xj-sofa 这种），那是「坐过去」，
			# 不是床/道具/电脑那几个内置部件。以前这类帧被静默丢掉，宿主以为她坐下了。
			var furniture_part := str(frame.get("part", ""))
			if frame.get("type") == "body.do" and not furniture_part in ["bed", "items", "computer", "personal", ""]:
				var args: Array = frame.get("args", [])
				var want_sit := args.is_empty() or str(args[0]) in ["sit", "use", "rest", "lie"]
				if want_sit:
					var secs := 90.0
					if args.size() > 1 and (args[1] is float or args[1] is int):
						secs = maxf(5.0, float(args[1]))
					elif args.size() > 1 and args[1] is Dictionary:
						secs = maxf(5.0, float(args[1].get("seconds", args[1].get("duration", 90))))
					sit_ordered.emit(str(frame.get("actor", "")), furniture_part, secs)
					return
			Body.handle(frame)
		"entry.route", "entry.pass", "entry.revoke":
			Entry.handle(frame)
		"seat.claim":
			Seats.handle_claim(frame)
		"seat.release":
			Seats.release(str(frame.get("owner", "")))
		"action.skip":
			Actions.skip(frame)
		"action.start":
			Actions.start(frame)
		"action.done":
			Actions.phase_done(frame)
		"action.interrupt":
			Actions.interrupt(frame)
		"pong":
			_pong_at = _clock
		_:
			# 兜底：宿主回一帧带 text 的「话」就能显示。但不能把任何带 text 的帧都当说话——
			# 只认 chat* 开头、几个常见的说话类型，或者带了 from 的；其余只记一次日志（不刷屏）。
			var kind := str(frame.get("type", "?"))
			var spoken := str(frame.get("text", "")).strip_edges()
			var speaks := kind.begins_with("chat") or kind in ["say", "speech", "line", "narrate", "message", "reply"]
			if spoken != "" and not frame.has("id") and (speaks or frame.has("from")):
				chat_arrived.emit({"text": spoken, "from": str(frame.get("from", "fish"))})
			elif not _unknown_seen.has(kind):
				_unknown_seen[kind] = true
				note("收到未知帧: " + kind)


## 记一条连接事件：谁连谁、收到什么、为什么断。给用户排查用。
func note(text: String) -> void:
	var stamp := Time.get_time_string_from_system()
	_log_lines.append("%s  %s" % [stamp, text])
	while _log_lines.size() > 60:
		_log_lines.pop_front()


func link_log() -> String:
	return "\n".join(PackedStringArray(_log_lines))


func _drop() -> void:
	_hall.sessions.clear()
	for row in arcade_view.sessions.values():
		if row.get("status") in ["waiting","playing"]:
			row.status = "interrupted"
			row.reason = "世界连接中断"
			row.endedAt = SharedFeed.now_ms()
	if _peer:
		note("断开 %s:%d" % [target_host, target_port])
		_peer.disconnect_from_host()
	_peer = null
	_retry = RETRY
	if connected:
		connected = false
		_lost_at = _clock
		Actions.clear()
		SharedFeed.set_link(false)
		connection_changed.emit(false)

## Only pure decisions cross this boundary. A delayed clothing reply belongs to
## its original connection; a disconnected host finishes its local timer.
func _answer_rule(frame: Dictionary) -> void:
	var peer := _peer
	var value: Variant
	match frame.rule:
		"residentAt":
			value=false
			for resident in get_tree().get_nodes_in_group("world_residents"):
				if resident.key==frame.args.actor:
					value=resident.placed and not resident.is_walking() and resident.order_id=="" and resident.scene_id==frame.args.scene and resident.want_zone==frame.args.zone
					break
		"meetDistance":
			var spots := []
			for actor in frame.args.actors:
				for resident in get_tree().get_nodes_in_group("world_residents"):
					if resident.key!=actor: continue
					if resident.placed and not resident.is_walking() and resident.order_id=="" and resident.scene_id==frame.args.scene:
						var zones: Dictionary=WorldData.scenes[resident.scene_id].zones
						if zones.has(resident.want_zone): spots.append(WorldData.point(zones[resident.want_zone]))
					break
			value={"arrived":spots.size()==2,"near":spots.size()==2 and spots[0].distance_to(spots[1])<=160}
		"changeClothes":
			await get_tree().create_timer(2.5).timeout
			value = true
		"arcadeStep":
			value = Board.advance(frame.args.board, frame.args.action)
		"arcadeAuto":
			# Search can visit thousands of chess positions. Only the result is
			# delivered on the main thread; the board belongs to this request.
			if _board_jobs.size()<8:
				var board: Dictionary = frame.args.board
				var session := _hall.match_for(frame.args)
				if session.get("board") is Dictionary:
					if session.board.ticks>board.ticks:
						send({"type":"rules.answer","id":frame.id,"ok":true,"value":session.board})
						return
					if session.board.ticks==board.ticks: board=session.board.duplicate(true)
				var task := WorkerThreadPool.add_task(_auto_board.bind(board))
				_board_jobs[task]={"id":frame.id,"peer":peer,"board":board,"key":frame.args.get("key",""),
					"matchId":frame.args.get("matchId",""),"at":frame.args.get("at",0)}
				return
		"arcadeLobby":
			value = Board.lobby(frame.args)
		"arcadeSeat":
			value = Hall.seat(frame.args)
		_:
			value = WorldRules.resolve(frame.rule, frame.args)
	if peer == _peer and connected:
		send({"type":"rules.answer", "id":frame.id, "ok":value != null, "value":value})

static func _auto_board(board: Dictionary) -> void:
	Board.restore_numbers(board)
	Board.advance(board,Strategy.suggest(board))

func _collect_boards() -> void:
	for task in _board_jobs.keys():
		if not WorkerThreadPool.is_task_completed(task): continue
		WorkerThreadPool.wait_for_task_completion(task)
		var job: Dictionary=_board_jobs[task]
		_board_jobs.erase(task)
		if connected and _peer==job.peer:
			var session := _hall.match_for(job)
			if not session.is_empty():
				if job.board.status=="playing" and job.at-session.startedAt>Hall.LIMIT[job.board.kind]:
					job.board.status="draw"
					job.board.reason="时间到了"
				session.board=job.board
			send({"type":"rules.answer","id":job.id,"ok":true,"value":job.board})

func _exit_tree() -> void:
	for task in _board_jobs:
		WorkerThreadPool.wait_for_task_completion(task)
