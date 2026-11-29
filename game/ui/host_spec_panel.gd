class_name HostSpecPanel
extends AcceptDialog
## 宿主对接说明（装进游戏里，改宿主的人打开就能照着做）。
## 每个代码块右边有「复制」，底部有「复制全文」。

const BLOCKS := [
	["h", "一、传输与握手"],
	["p", "裸 TCP，一行一个 JSON（\\n 结尾，UTF-8，不带 BOM）。默认 127.0.0.1:18791，口令 dshcabin。\n游戏连上后发 hello（带能力位），宿主回 welcome 即算在线。之后游戏每 2 秒发一次 ping，30 秒收不到任何字节就断开重连。"],
	["code", '{"type":"welcome","name":"DSH","fishName":"达婧鱼","clock":{"now":1764140000000},"residents":true}'],
	["p", "fishName 是她在游戏里被称呼的名字（对话面板标题、她的气泡都会用它）；不写就还是「肥鱼」。"],

	["h", "二、panel.data 总则"],
	["p", "data 是平铺的字段，不套表名、不按实体 id 再包一层。ok 必须是 true，data 必须是对象，否则整帧被丢弃（静默）。"],
	["code", '{"type":"panel.data","id":7,"panel":"usage","ok":true,"data":{ ... }}'],

	["h", "三、usage（右栏「道具 / 近况」）"],
	["code", '{"residents":{\n  "xiaojingyu":{\n    "today":{"count":12,"props":3},\n    "usage":{"xj_bed":{"count":2},"xj_desk":{"count":5}},\n    "life":{ ...见第五节... }\n  }\n}}'],
	["p", "residents 是字典（也接受数组，按 id/actor/who 归一）。usage 的键必须是家具/道具 id（和 assets 里的 id 对齐），值 {\"count\":N}。today 是 {count, props}，显示在记录页顶部。"],

	["h", "四、activity（右栏「记录」）"],
	["code", '{"residents":{"xiaojingyu":[\n  {"id":"e1","at":1764140000000,"action":"eat","name":"吃了碗面",\n   "detail":"在小卖部","status":"完成","category":"吃饭"}\n]},\n "activity":[], "pluginActivity":[]}'],
	["p", "注意：这里的 residents[id] 是事件数组，和 usage 里不一样。activity / pluginActivity 会拼在一起显示。字段：id、at（毫秒时间戳，不是秒、不是 ts）、name（缺省用 action）、detail（缺省用 text）、action、status、category。"],

	["h", "五、life（嵌在 usage 里）"],
	["code", '{"mood":{"word":"平静","cause":"刚吃完饭"},\n "thought":"在想晚上要不要去汤屋",\n "feeling":{"joy":70,"energy":55,"satiety":80,"hydration":60},\n "needs":{"social":40,"fun":65},\n "wishes":[{"text":"学会做鱼","done":false,"progress":"差 3 条鱼"}],\n "bond":{"with":"Final01","word":"朋友","closeness":42,"talks":17,"given":3,"got":2},\n "events":["第一次看她钓鱼"],\n "records":{"fishCount":12,"bestFish":"约32厘米的鲫鱼","kite":3,"skipBest":7,"foodsTried":9,"wishes":2},\n "achievements":["钓到第一条鱼"]}'],
	["p", "数值一律 0–100 的整数（进度条直接用，不乘 100）。records.arcade 的键用 mines/xiangqi/snake/blocks，值是 {played,won,lost,draw}。"],

	["h", "六、world"],
	["p", "几乎不用发：游戏只读一个 meetup。feeling/needs/wishes 那一大票字段是从 usage.life 和 body.state 读的，不走这里。"],
	["code", '{"meetup":{"today":1,"maxPerDay":3,"lastError":""}}'],

	["h", "七、memory（日记 / 记忆页）"],
	["code", '{"report":{"events":128,"knowledge":{"hot":9,"warm":30,"cold":89,"pending":2,"superseded":1},\n           "commitments":{"open":1,"fulfilled":4,"broken":0},\n           "metrics":{"coldQueries":7},\n           "anchors":{"confirmed":["a1"],"proposals":[{"id":"p1","part":"p1","text":"她怕黑"}]}},\n "parts":{"p1":"性格"}, "topics":{}}'],
	["p", "data.topics 必须是对象（哪怕是 {}），否则这一页直接不渲染。"],

	["h", "八、clock 与 weather"],
	["code", '{"type":"clock","now":1764140000000}\n{"type":"weather","local":{"city":"长沙","temperature":18.5,"condition":"多云","wind":3.2,"at":1764140000000}}'],
	["p", "clock 只要 now（毫秒），不要时区。weather 接受 local（本地天气，界面优先）或 reading（宿主天气）。超过 90 分钟不更新会显示「天气待更新」。"],

	["h", "九、对话：怎么让她回话"],
	["p", "游戏发："],
	["code", '{"type":"chat","id":1,"session":"cabin","text":"在吗"}'],
	["p", "session 是固定的对话标识（一直是 cabin）。宿主应该按 session 找同一条会话、复用下去；每来一句话就新建一条会话，用户那边就会看到一串新对话——这是要避免的。id 只是这一句的编号，别拿它当会话 id。"],
	["p", "宿主回（一行文本就够）："],
	["code", '{"type":"say","text":"在。","from":"fish"}'],
	["p", "回帧很宽松：type 以 chat 开头、或是 say/speech/line/narrate/message/reply、或任意 type 只要带 from，都会被显示。from 写 narrator 会标成「旁白」。"],
	["p", "但「能显示」不等于「她能回话」——宿主必须在中间走一趟：把这句话送进她的会话（会话不存在就先建一条）、等她的回复、再发回来。别用那种把来源写死成「用户」的网关，否则她说的话会变成你说的。"],
	["code", '// 注意：下面这段是示意，fish.session / fish.say 不是任何现成库的接口，\n// 真实投递方式取决于你的宿主（见第十三节给了三种能直接跑的做法）\nif (msg.type === "chat") {\n  const reply = await deliver(String(msg.text || "").slice(0, 500));\n  send({ type: "chat.reply", id: msg.id, text: reply, from: "fish" });\n}'],

	["h", "十、心跳与超时"],
	["p", "游戏每 2 秒一次 ping，连上后立刻补一次；30 秒收不到任何字节判定断开。建议宿主：收到任何一帧就刷新 heard，静默超时设 60 秒以上，别写死 9 秒（那会让游戏每 20 多秒断一次）。"],

	["h", "十二、住户资料：住户页的开关为什么存不了"],
	["p", "「设置 → 住户」里的暂停探索、灯光、改名要能保存，前提是宿主先把这位住户的状态推给游戏一次。方向是**宿主发给游戏**（很多人以为是反过来等游戏来要）。"],
	["code", '{"type":"economy.do","id":"sync-1","actor":"xiaojingyu","op":"sync","rev":1,\n "wallet":{"coins":120,"day":"2026-11-26"},\n "bag":{"xj_bed":1},\n "options":{"paused":false,"lamps":"auto"},\n "feeling":{"joy":70,"energy":55,"satiety":80,"hydration":60},\n "life":{"mood":{"word":"平静","cause":"刚吃完饭"}}}'],
	["p", "游戏收到后会回 {\"type\":\"economy.result\",\"id\":\"sync-1\",\"ok\":true,…}，并把这位住户记进本地；之后再拨开关就是本地生效，游戏反过来用 economy.social 通知宿主。rev 用来比新旧：只有比本地大的 rev 才会覆盖。"],
	["p", "只要 options 里带上 paused / lamps，住户页那几个开关就能存了；wallet、bag、feeling、life 没给也不影响开关，只是面板显示不全。"],
	["h", "十三、桥里那几行怎么改（回执 → 她的原话）"],
	["p", "如果游戏里回的是「（宿主收到：…）」这种回执，说明桥收到话以后没有真的等她回，而是直接回了个占位。把占位换成她的原话就行："],
	["code", '// 收到 chat\nif (msg.type === "chat") {\n  const text = String(msg.text || "").slice(0, 500);\n  const reply = await 转接(文本);        // ← 这一步要真的等她的结果\n  send({ type: "chat.reply", id: msg.id, text: reply.text ?? reply, from: "fish" });\n}'],
["p", "别去找「现成的鱼接口」——没有。能直接跑的有三种，按你手上有什么挑一种：①先回一句固定的话（echo），验证游戏能显示；②POST 到你自己的投递地址，等到回复再返回；③写一行到队列文件，等谁把她的回复写进另一个文件。三种都只是 deliver() 里面那几行的差别。"],
	["p", "自查三步：①收到 chat 的日志里，有没有她真的收到这句话的记录；②有没有她的回复原文（不是「已转达」这类回执）；③如果第②步是空的，就是转接那一层断了，不是游戏的问题。"],
	["p", "不放心的话可以用仓库里那份 test-chat.mjs：先关掉游戏（桥通常只允许一个连接），在 proot 里 node test-chat.mjs，它会把桥上收到的每一帧打印出来——回的是回执还是她的话，一眼就看出来。"],
	["h", "十四、她睡多久，由你决定"],
	["p", "游戏里让她躺下的命令可以带第三个参数，指明这一次睡多久。不给就按她资料里的 manualRestMs（默认 30 分钟）。这期间游戏不会理会「该起床了」，也不会被一条「没在睡」的补丁叫起来。"],
	["code", '{"type":"body.do","actor":"xiaojingyu","part":"bed","method":"command",\n "args":["sleep","manual",{"hours":8}],"at":1764140000000}'],
	["p", "第三个参数可以写成：{\"hours\":8}、{\"minutes\":90}、{\"durationMs\":28800000}，或者 {\"bedUntil\":<毫秒时间戳>}（直接睡到某个时刻）。已经在床上时再发一次，就是延长或缩短这次睡眠。"],
	["p", "也可以不走命令、直接改她的休息记录：{\"type\":\"body.patch\",\"actor\":\"xiaojingyu\",\"patch\":{\"rest\":{\"sleeping\":true,\"bedUntil\":1764160000000}}}。注意补丁里不带 bedUntil 的话，已经定好的睡眠时间不会被清掉。"],
	["h", "十五、她自己做过的事（游戏兜底）"],
	["p", "宿主没下指令、她又闲着的时候，游戏会让她自己找件事做（看书、画画、泡温泉、荡秋千、回家……），做完发一帧告诉你。你收到以后把这句话当成一条记忆塞进她的会话，她就知道自己刚才干了什么。"],
	["code", '{"type":"activity","actor":"xiaojingyu","at":1764140000000,"source":"cabin",\n "action":"日常","name":"在书桌前看了一会儿书","category":"日常","status":"完成",\n "detail":"小鲸鱼家","seconds":90}'],

	["p", "name 就是那句可以直接念出来的话；detail 是地点。宿主想接管的话，用 walk.go / action.start 下指令即可，游戏自己的安排会让位。"],
	["p", "游戏开着的时候，她的饱腹或水分掉到 35 以下，会给你发一帧 need（带 ask:\"decision\"）。这条的意思不是「你替我买」，而是「告诉她这件事，让她自己决定怎么办」。90 秒内她没处理，游戏才按老办法兜底（先翻包，包里没有就去小卖部）。"],
	["code", '{"type":"need","actor":"xiaojingyu","ask":"decision","at":1764140000000,\n "need":"drink","satiety":8,"hydration":8,"urgency":"normal",\n "hint":"她渴了，要不要去小卖部买点，或者先喝口水"}'],
	["p", "你可以回一条 chat.reply 让她自己说要去买，也可以直接发 walk.go / body.do 带她去；只要她自己动手了，游戏这边就不再自动处理。"],
	["h", "十七、相册（album）"],
	["p", "请求：panel.get，panel=album。回复里 data 必须是对象；photos / pending 必须是数组，元素必须是对象。类型不对的字段会被忽略（不会崩），但也不会显示。"],
	["code", '{"type":"panel.data","id":12,"panel":"album","data":{\n "photos":[{"id":"p1","atMs":1764140000000,"summary":"在公园拍的","source":"park",\n            "image":"iVBORw0KGgoAAAANSUhEUg..."}],\n "pending":[{"id":"j1","status":"running","progress":40,"summary":"正在拍"}],\n "enabled":true}}'],
	["p", "照片本体有三种给法，任选一种：① image：整张图的 base64（PNG/JPG/WebP 都行，带 data:image/png;base64, 前缀也认）；② url：http(s) 图片地址，客户端自己下载；③ 都不给：卡片会显示摘要文字，你之后再点「拍一张」由客户端自己截房间图。"],
	["p", "客户端自己拍的照存在 user://photos/（图片 + index.jsonl），相册里会一起排出来。点「拍一张」时客户端会先截当前房间存一张（立刻能看到），再给你发 {\"action\":\"album.snap\"}。"],
	["p", "source 认这几个：park / shop / onsen / arcade / home / restaurant / self，认不出的显示成「自己拍着玩的」。enabled 只在明确写 false 时才禁用拍照按钮——没写就是可用。"],
	["p", "补充：客户端对所有面板数据都是「宽进」——不认识的键、类型不对的值一律忽略并照常显示其余内容，不会再因为一个字段被踢出游戏。"],
	["h", "十八、让她去某处（不用知道 zone id）"],
	["p", "最省事的写法：{\"type\":\"go\",\"actor\":\"xiaojingyu\",\"to\":\"公园\"}。to 可以直接说中文：公园 / 小卖部 / 小鲸鱼家 / 电玩城 / 汤屋 / 餐厅 / 家，也可以说家里的物件：床 / 椅子 / 电脑 / 鱼缸 / 沙发 / 窗 / 门，还可以说区名（xj_sofa 这类）。游戏负责翻译成场景+区域。"],
	["code", '{"type":"go","id":31,"actor":"xiaojingyu","to":"公园"}\n// 认不出地点时回：\n{"type":"walk.arrived","id":31,"actor":"xiaojingyu","denied":true,\n "error":"不知道「火星」在哪","places":[{"words":["床","被"],"zone":"xj_bed"}, ...]}'],
	["p", "想自己精确控制就发 walk.go（带 scene + zone）。不知道有哪些 zone 时先发 {\"type\":\"places.get\"}，或者看连接成功后游戏主动推的 places 帧：里面有当前场景的 zones（id/x/y）、所有场景的 id+name、以及她家的口语地名表。"],
	["code", '{"type":"places","actor":"xiaojingyu","scene":"qianxia-shop","sceneName":"小卖部",\n "zones":[{"id":"snacks","x":120,"y":300}, ...],\n "scenes":[{"id":"qianxia-park","name":"公园"}, ...],\n "places":[{"words":["床","被"],"zone":"xj_bed"}, ...]}'],
	["h", "十一、自测顺序"],
	["p", "1. 只发 welcome（带 clock）→ 右栏显示已连上、天气钟有时间、圆点变绿。\n2. 发一帧 usage（只给 today）→ 记录页顶部数字变。\n3. 发一帧 activity（一条事件，at 用毫秒）→ 出现卡片。\n4. 发一帧 memory（topics:{}）→ 日记页不再是空。\n5. 发一句 chat，宿主回 say → 气泡出现。\n哪一步没过：设置 → 连接机器人软件 → 「复制连接日志」，里面有断开/未知帧的记录。"],
]

var _font_mono: SystemFont


func _ready() -> void:
	title = "宿主对接说明"
	var canvas := get_tree().root.get_visible_rect().size
	var box_size := Vector2i(mini(UiScale.px(1000), int(canvas.x * 0.94)), mini(UiScale.px(820), int(canvas.y * 0.9)))
	size = box_size
	min_size = Vector2i(mini(UiScale.px(720), box_size.x), mini(UiScale.px(520), box_size.y))

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])
	_font_mono = SystemFont.new()
	_font_mono.font_names = PackedStringArray(["Consolas", "Courier New", "monospace", "Noto Sans Mono CJK SC"])
	var theme_of := Theme.new()
	theme_of.default_font = font
	theme_of.default_font_size = UiScale.px(16)
	theme_of.set_color("font_color", "Label", Color("493c30"))
	theme_of.set_color("font_color", "Button", Color("493c30"))
	theme_of.set_color("font_disabled_color", "Button", Color("9c8a72"))
	theme_of.set_color("font_focus_color", "Button", Color("1f2a4d"))
	theme_of.set_stylebox("normal", "Button", _box(Color("fff4dc"), Color("a96f3b")))
	theme_of.set_stylebox("hover", "Button", _box(Color("ffe9c4"), Color("a96f3b")))
	theme = theme_of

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

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(mini(UiScale.px(900), box_size.x - UiScale.px(80)), mini(UiScale.px(680), box_size.y - UiScale.px(150)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)
	TouchScroll.attach(scroll)
	UiScale.style_scrollbar(scroll)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", UiScale.px(8))
	scroll.add_child(column)

	for block in BLOCKS:
		match block[0]:
			"h": _heading(column, block[1])
			"p": _paragraph(column, block[1])
			"code": _code(column, block[1])

	var copy_all := Button.new()
	copy_all.text = "复制全文（贴给对方）"
	copy_all.pressed.connect(func():
		DisplayServer.clipboard_set(_plain_text())
		ok_button_text = "已复制"
	)
	column.add_child(copy_all)

	ok_button_text = "关闭"


func _heading(parent: Node, text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiScale.px(8))
	parent.add_child(gap)
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.bbcode_enabled = true
	label.text = "[b]%s[/b]" % text
	label.custom_minimum_size.x = UiScale.px(860)
	label.add_theme_font_size_override("normal_font_size", UiScale.px(21))
	label.add_theme_color_override("default_color", Color("426b87"))
	parent.add_child(label)


func _paragraph(parent: Node, text: String) -> void:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = UiScale.px(860)
	label.text = text
	label.add_theme_color_override("default_color", Color("493c30"))
	parent.add_child(label)


func _code(parent: Node, text: String) -> void:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff4dc")
	style.border_color = Color("d0b98d")
	style.set_border_width_all(UiScale.px(1))
	style.set_corner_radius_all(UiScale.px(4))
	style.set_content_margin_all(UiScale.px(10))
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)

	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", UiScale.px(6))
	box.add_child(row)

	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_override("font", _font_mono)
	label.add_theme_font_size_override("font_size", UiScale.px(14))
	label.add_theme_color_override("font_color", Color("2b3a64"))
	row.add_child(label)

	var copy := Button.new()
	copy.text = "复制这一段"
	copy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	copy.pressed.connect(func(): DisplayServer.clipboard_set(text))
	row.add_child(copy)


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(UiScale.px(2))
	sb.set_corner_radius_all(UiScale.px(4))
	sb.set_content_margin_all(UiScale.px(8))
	return sb


func _plain_text() -> String:
	var out := PackedStringArray()
	out.append("鲸鱼小屋 · 宿主对接说明")
	for block in BLOCKS:
		match block[0]:
			"h": out.append("\n## " + block[1])
			"p": out.append(block[1])
			"code": out.append(block[1])
	return "\n".join(out)
