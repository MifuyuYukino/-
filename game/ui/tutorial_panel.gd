class_name TutorialPanel
extends AcceptDialog
## 游戏内使用教程。设置 → 常用 → 「使用教程」。

const SECTIONS := [
	["这是什么",
		"《鲸鱼小屋》是一座像素小屋。小鲸鱼住在里面，你可以看她走动、买东西、摆家具、下棋、看海。\n" +
		"不连宿主（机器人软件）也能一个人玩，只是很多记录看不到；连上之后，AI 才能真的进这个世界做事。"],
	["最基本的操作",
		"· 点房间里的东西：桌子、床、鱼缸、电脑……能点的会亮一下。\n" +
		"· 点小鲸鱼：看她现在的状态；再点「跟随」她就会跟着你选的人。\n" +
		"· 顶栏切场景：公园、小卖部、小鲸鱼家、电玩城、汤屋、餐厅。\n" +
		"· 右栏四个标签：记录 / 道具 / 背包 / 日记。背包和道具是本机的，记录和日记要连上宿主才有内容。"],
	["手机上怎么用",
		"· 列表可以按住拖动来滚（不是只有电脑滚轮才行）。\n" +
		"· 返回键：有弹窗时先关弹窗，没弹窗才退出游戏，不会手滑就退。\n" +
		"· 觉得字小或大：设置 → 常用 → 「界面缩放」100 / 120 / 150 / 180%。\n" +
		"· 屏幕不够用：顶栏点「收起侧栏」让房间占满；点「导航」可以把整排场景收成一枚菜单。"],
	["连上机器人软件",
		"1. 先让宿主（机器人软件）跑起来，它会监听一个端口并给一个 token。\n" +
		"2. 进 设置 → 常用 → 「连接机器人软件」。\n" +
		"3. 宿主在手机上（例如 proot）：地址 127.0.0.1、端口 18791、口令 dshcabin。\n" +
		"   宿主在电脑上：地址填电脑的局域网 IP（如 192.168.1.10），端口和口令按宿主给的填。\n" +
		"4. 点「保存并重连」。连上时屏幕底部会弹一条「已连上」，右栏的记录才有内容。\n" +
		"连不上时，那个面板最下面有「最近发生了什么」，点「复制连接日志」就能把原因发给开发者。"],
	["自定义家具",
		"设置 → 常用 → 「家具布置」进入编辑，或者在家具工坊里从三步走：基本设置 → 家具图片 → 机器人动作。\n" +
		"注意：安卓上「选择 PNG」走的是引擎自带的文件浏览器，很可能看不到相册里的图。这一条还缺系统相册选择器，属于已知限制。"],
	["和她说话",
		"顶栏点「对话」（或 设置 → 「和肥鱼对话」），在左下角弹出输入框，写完按回车或点发送。\n" +
		"注意：这句话是发给机器人软件的，她能不能回，取决于宿主有没有实现对话（chat）。宿主没实现时，面板会停在「已发出，等回话…」，12 秒后状态栏会明说「宿主没回话」，不会假装成功。\n" +
		"对话记录存在本机，关掉再开还在。"],
	["宿主需要做什么（给改宿主的人）",
		"她能不能回话，全看宿主多做一步。这个 App 只负责「发出去」和「显示回来」，中间这段要宿主补：\n" +
		"1）认出这个帧：{\"type\":\"chat\",\"id\":1,\"text\":\"在吗\"}\n" +
		"2）把它送进「她的会话」：会话不存在就先建一条，别直接丢掉；也别用那种把来源写死成「用户」的网关，否则她说的话会变成你说的。\n" +
		"3）把回复发回来：{\"type\":\"say\",\"text\":\"在。\",\"from\":\"fish\"}\n" +
		"回帧很宽松——type 叫 say、chat.reply、line 都认，或者任意 type 只要带了 from 字段；一条文本就够，不用回 id。\n" +
		"补完之后不用重装这个 App、不用重连，直接就能回话。\n" +
		"怎么确认卡在哪：发一句，看宿主日志里有没有 chat 帧——有，就卡在第 2 步；没有，就是宿主把不认识的帧过滤了。这个 App 里 设置 → 连接机器人软件 → 「复制连接日志」也会记下「收到未知帧」。"],
	["遇到问题",
		"· 设置 → 常用 → 「给开发者留言」：写完一键复制，粘到 QQ 里发出去就行，会自动带上版本和机型。\n" +
		"· 也欢迎直接进 QQ 群 1132074689。\n" +
		"· 更新了什么：设置 → 常用 → 「更新公告 · 关于」。"],
]


func _ready() -> void:
	title = "使用教程"
	var canvas := get_tree().root.get_visible_rect().size
	var box_size := Vector2i(
		mini(UiScale.px(980), int(canvas.x * 0.92)),
		mini(UiScale.px(800), int(canvas.y * 0.88)))
	size = box_size
	min_size = Vector2i(mini(UiScale.px(700), box_size.x), mini(UiScale.px(520), box_size.y))

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])
	var theme_of := Theme.new()
	theme_of.default_font = font
	theme_of.default_font_size = UiScale.px(17)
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
	scroll.custom_minimum_size = Vector2(mini(UiScale.px(880), box_size.x - UiScale.px(90)), mini(UiScale.px(700), box_size.y - UiScale.px(140)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)
	TouchScroll.attach(scroll)
	UiScale.style_scrollbar(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiScale.px(8))
	scroll.add_child(box)

	for section in SECTIONS:
		_heading(box, section[0])
		_line(box, section[1])

	ok_button_text = "知道了"
	var ok := get_ok_button()
	if ok != null:
		ok.add_theme_color_override("font_color", Color("493c30"))
		ok.add_theme_color_override("font_disabled_color", Color("493c30"))
		ok.add_theme_color_override("font_focus_color", Color("493c30"))
		var box_style := StyleBoxFlat.new()
		box_style.bg_color = Color("fff4dc")
		box_style.border_color = Color("a96f3b")
		box_style.set_border_width_all(UiScale.px(2))
		box_style.set_corner_radius_all(UiScale.px(4))
		box_style.set_content_margin_all(UiScale.px(10))
		ok.add_theme_stylebox_override("normal", box_style)


func _heading(parent: Node, text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiScale.px(10))
	parent.add_child(gap)
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.bbcode_enabled = true
	label.text = "[b]%s[/b]" % text
	label.custom_minimum_size.x = UiScale.px(820)
	label.add_theme_font_size_override("normal_font_size", UiScale.px(22))
	label.add_theme_color_override("default_color", Color("426b87"))
	parent.add_child(label)


func _line(parent: Node, text: String) -> void:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.bbcode_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = UiScale.px(820)
	label.text = text
	label.add_theme_color_override("default_color", Color("493c30"))
	parent.add_child(label)
