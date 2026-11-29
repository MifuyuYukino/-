class_name Troubleshoot
extends RefCounted
## 「设置 → 答疑」那一页的内容：用户可能遇到的问题 + 怎么解决。
## 只放排版，文案在下面这张表里，改起来不用动界面代码。

const ENTRIES := [
	["连不上机器人软件（一直显示未连接）", [
		["先看它到底在试哪儿", "右栏那句会写「正在试 127.0.0.1:18791」。地址不对就先改地址：设置 → 常用 → 连接机器人软件。"],
		["宿主在手机上", "地址 127.0.0.1，端口填宿主实际监听的端口（默认 18791），口令填宿主给的 token（默认 dshcabin）。"],
		["宿主在电脑上", "地址填电脑的局域网 IP（例如 192.168.1.10），并且宿主必须监听 0.0.0.0 而不是只绑 127.0.0.1；手机和电脑要在同一网段。"],
		["宿主没起来", "先在电脑/手机里把宿主跑起来，它会打印监听的端口。宿主后起也没关系，游戏每 2 秒会自动重试。"],
	]],
	["连上了，但右栏「记录」是空的", [
		["看提示文案", "如果写「已连上「X」，但这些记录还没下来」，说明链路没问题，是宿主还没回 panel.data。"],
		["要让宿主补", "宿主需要在收到 panel.get 后回 {\"type\":\"panel.data\",\"id\":…,\"panel\":\"usage\",\"ok\":true,\"data\":{…}}。具体结构在「宿主对接说明」第三、四、五节。"],
	]],
	["右上角时钟一直「等待时钟」/ 天气不更新", [
		["原因", "宿主没有下发 clock / weather 帧，或者字段名不对。"],
		["怎么给", "{\"type\":\"clock\",\"now\":<毫秒时间戳>}；天气用 {\"type\":\"weather\",\"local\":{\"city\":\"长沙\",\"temperature\":18.5,\"condition\":\"多云\",\"at\":<毫秒>}}。"],
	]],
	["说一句话，她不回 / 回的是「（宿主收到：…）」", [
		["先分清是谁的问题", "「（宿主收到：…）」是宿主回的回执，不是她的原话——游戏只是把收到的文字显示出来。"],
		["宿主要做的事", "收 chat 之后把话送进她的会话，拿到她的原话再回 {\"type\":\"chat.reply\",\"id\":…,\"text\":\"她的原话\",\"from\":\"fish\"}。"],
		["桥里那几行", "见「宿主对接说明」第十三节，有一份可以直接抄的代码。"],
	]],
	["设置 → 住户 里的开关存不了", [
		["原因", "宿主没把住户资料推给游戏过，游戏不认识这位住户。"],
		["怎么给", "宿主发一帧 {\"type\":\"economy.do\",\"actor\":\"xiaojingyu\",\"op\":\"sync\",\"rev\":1,\"options\":{\"paused\":false,\"lamps\":\"auto\"},…}，游戏回 economy.result 后开关就能存了。详见对接说明第十二节。"],
	]],
	["字太小 / 太大", [
		["调缩放", "设置 → 常用 → 界面缩放：100% / 120% / 150% / 180%，选完立刻生效并记住。"],
		["屏幕不够用", "顶栏「收起侧栏」让房间占满；「导航」可以把整排场景收成一枚菜单。"],
	]],
	["列表滑不动 / 滑起来跳", [
		["怎么滑", "按住列表拖动就能滚（不需要滚轮）。对话面板左边那根细条也能拖。"],
		["还是不行", "把界面缩放调小一档再试；仍然不行就留言，把机型和系统版本带上。"],
	]],
	["自定义家具选不了 PNG", [
		["已知限制", "安卓上「选择 PNG」走的是引擎自带的文件浏览器，通常看不到相册里的图。这一版没接系统相册选择器。"],
		["绕法", "暂时只能在电脑上做好家具再同步；或者等后续版本补相册选择。"],
	]],
	["点按钮没有震动", [
		["正常现象", "部分手机/系统会限制应用的震动权限，不震不影响功能。设置里把「界面缩放」换一档可以验证点击是否生效。"],
	]],
	["返回键 / 手势返回会退出", [
		["现在的行为", "有弹窗时先关弹窗；没有弹窗才存档退出，不会手滑丢进度。"],
	]],
	["游戏挂到后台，回来就断线 / 机器人掉了", [
		["原因", "游戏是普通 App，没有前台服务。切到后台后系统会暂停、甚至直接清掉进程，连接当然就断了——这一点游戏自己保不住。"],
		["现在能做到", "回到游戏会立刻重连（不再等 2 秒的重试间隔），切后台前也会先把界面状态存盘，不会丢进度。"],
		["让系统少杀它", "设置 → 应用 → 电池 → 设为「不受限制」；最近任务列表里把鲸鱼小屋「锁定」；小米/华为/OPPO 还要单独关掉省电策略。"],
		["宿主那边", "如果宿主跑在 Termux / proot 里，记得执行 termux-wake-lock，否则锁屏后 proot 也会被挂起，游戏再连就没人应了。"],
	]],
	["她在小屋里只会说话，不会走动 / 坐 / 睡", [
		["原因", "动作不是游戏自己发起的——要宿主把动作工具接进来。宿主没装/没启用这套工具，她就只能说话。"],
		["宿主要有这几个动作", "walk.go（走到地点）、body.do（上床/坐下/用电脑）、action.start（画画、看书写字这类有时长的动作）、say（说话）。"],
		["怎么坐", "body.do 的 part 必须是家具模块 id（例如 xj-sofa、xj-computer-chair），不是 sofa、chair 这种类型名；从 1.38 起带 args:[\"sit\"] 会真的走过去坐下，还能跟一个秒数。"],
		["怎么确认通了", "让她做一次动作，然后看 设置 → 连接机器人软件 的「最近发生了什么」：能收到对应帧、没有「坐不上去」的提示，就是通的。"],
	]],	["想反馈问题", [
		["最快的办法", "设置 → 常用 → 给开发者留言：写完全文复制，粘到 QQ 里发出去，会自动带上版本、机型、屏幕和缩放。"],
		["连接类问题", "设置 → 常用 → 连接机器人软件 → 「复制连接日志」，里面记了最近 60 条连接事件（尝试、已连上、断开、未知帧）。"],
		["也可以进群", "QQ 群 1132074689。"],
	]],
]


## 把整页内容塞进给定的容器（设置面板的标签页）
static func build_into(parent: Control) -> void:
	var head := Label.new()
	head.text = "遇到问题先看这里。左边是现象，右边是原因和办法；每条都写了要宿主配合时该发什么。"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_color_override("font_color", Color("6e5a48"))
	parent.add_child(head)

	for entry in ENTRIES:
		var card := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("fffaf0")
		style.border_color = Color("dfd1ba")
		style.set_border_width_all(UiScale.px(1))
		style.set_corner_radius_all(UiScale.px(6))
		style.set_content_margin_all(UiScale.px(12))
		card.add_theme_stylebox_override("panel", style)
		parent.add_child(card)

		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", UiScale.px(6))
		card.add_child(column)

		var title := Label.new()
		title.text = str(entry[0])
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_color_override("font_color", Color("1f2a4d"))
		title.add_theme_font_size_override("font_size", UiScale.px(19))
		column.add_child(title)

		for pair in entry[1]:
			var line := RichTextLabel.new()
			line.fit_content = true
			line.scroll_active = false
			line.bbcode_enabled = true
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.text = "[color=#426b87][b]%s[/b][/color]  %s" % [pair[0], pair[1]]
			line.add_theme_color_override("default_color", Color("493c30"))
			column.add_child(line)
