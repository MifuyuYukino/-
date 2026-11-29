class_name AboutPanel
extends AcceptDialog
## 更新公告 + 来源与致谢。按 LICENSE 要求署名原作 VADS，并说明本安卓版的改动。

const REPO := "https://github.com/BabyBus2022/cabin-world"
const NOTE := """[color=#6e5a48]本安卓版在原作基础上做了手机适配改动；代码按 MIT、美术/数据/文档按 CC BY 4.0，均要求署名并说明是否改动。[/color]"""

const NOTES := [
	["1.68", "关于页加上安卓移植作者「嘿嘿嘿（2858787648@qq.com）」，署名顺序：原作 VADS → 移植 嘿嘿嘿（本版）。"],
	["1.67", "相册真的能显示图了：宿主可以用 photos[].image（base64，PNG/JPG/WebP）或 photos[].url（http 地址）给图，客户端会存进 user://photos；点「拍一张」时客户端先自己截当前房间存一张（当场能看见），再发 album.snap 给宿主。对接说明第十七节已重写（本版）。"],
	["1.66", "让宿主能直接说人话：「{\\\"type\\\":\\\"go\\\",\\\"to\\\":\\\"公园\\\"}」就会走过去（公园/小卖部/床/沙发/鱼缸…都认）；连上时会主动推一帧 places（当前场景的 zone 列表 + 所有场景名 + 家里口语地名），host 不用再猜 zone id；认不出地点会回 walk.arrived(denied) 并附地名表。对接说明加第十八节（本版）。"],
	["1.65", "修「点拍一张没反应」：以前按钮要求宿主回 enabled:true 才可点，没写这个字段就是死的；现在按钮永远可点，断线/上一张还没拍完/已发出都会给一句明确提示（本版）。"],
	["1.64", "宿主面板数据一律「宽进」：photos/events/achievements 这些字段给成对象、数字、字符串或混着非对象的数组，都只当没给，不再把客户端弄崩；对接说明补了第十七节「相册（album）」的完整字段（本版）。"],
	["1.63", "家具布置加了触屏手势：单指按住家具直接拖到别的格子（松手确认，红色表示放不下），双指捏合放大/缩小房间、双指平移看局部；桌面鼠标拖动照旧（本版）。"],
	["1.62", "家具布置的手机适配：触屏设备上默认收起家具列表（右上角「家具」按钮开关），房间占满屏；提示文案换成触屏说法（点格子放下 / 再点一下取消 / 用「转向」改朝向），不再出现 Shift、R、方向键、Esc 这些键盘说法（本版）。"],
	["1.61", "修家具布置界面错乱：编辑器原来画在游戏 HUD 下面（标题、工具条被顶栏压住，侧栏还和房间叠着）；现在给它独立图层（在 HUD/右栏之上），进编辑器先收起 HUD 和右栏，退出自动恢复（本版）。"],
	["1.60", "全面复检：又扫出两处会被玩家看到的乱码（更新记录里引用的乱码常量、活动分类默认值「日常」），已清；其余 60 多处只剩代码注释里的乱码，不影响游戏（本版）。"],
	["1.59", "她饿了/渴了会先通知她：有连接时发一帧 need（ask:decision，带 urgency 和一句 hint），让她自己决定吃、买还是忍着；90 秒她没动作，游戏才兜底（先翻包再去小卖部）。对接说明加了第十六节（本版）。"],
	["1.58", "修「渴了去小卖部只会站在冰柜前」：以前要等她真正走到货架点才算到店，货架点被家具挡住时她永远到不了，就卡在那里；现在到店 10 秒内没走到也算到了，直接把水买下来喝掉（本版）。"],
	["1.57", "修应用名乱码：窗口标题被写成了传错的编码常量，在安卓的多任务/分屏标题上就显示成乱码；改回「小屋世界」，同时修掉一处「自己吃了点东西」的乱码提示（本版）。"],
	["1.56", "①矮窗口（手机分屏/横屏小窗）自动进紧凑模式：收起浮卡和右栏，房间独占，不会再互相压住导致点不到；②她会自己出门了：闲久了自己去公园/小卖部/电玩城/汤屋/餐厅转，不再整天关在屋里；③按 id 坐下时如果家具在别的房间，她会先走过去（本版）。"],
	["1.55", "①「去电脑」现在只认真正在电脑/手机上干的活（写代码、写文档、查资料、发邮件…），聊天、收拾桌子、做饭都不会再把人支过去；②睡着时任何走位指令一律挡下（回一条 ignored:asleep），不再出现梦游；想叫醒她要显式 wake / force（本版）。"],
	["1.54", "她躺在床上跟你聊天时不会再自己下床：以前只把「睡得正熟」当成在睡觉，躺着聊天（sleeping=false）会被当成闲着，于是自己找事做把人叫走了；现在「在床上」本身就算忙，自动行为一律不碰（本版）。"],
	["1.53", "①真正的乱码源是源码里 7 条被写成 GBK 的中文（走到电脑前、在小卖部买了…等），全部改回 UTF-8；②她写日记/留言时会先坐到书桌前；③只是应声（知道了/嗯/晚安）不会把她支到电脑前，只有真像差事才去（本版）。"],
	["1.52", "①聊天里出现的乱码字符会被清掉（控制字符/替换符不再进气泡）；②晚上的活动不再显示成「睡午觉」，夜里自动叫「睡觉」；③刚上床就下床的老毛病又犯了：现在不管这条「睡」是玩家下的还是宿主同步来的，都会锁一段时间，只有 wake/leave 或带 bedUntil 的补丁能叫她起来；④她睡着时不会被「自己找吃的」叫起来（本版）。"],
	["1.51", "修：她在应用里写的日记不进右栏。原因是日记页一天只留一条，宿主给过当天的话就把她写的那条吃掉了；现在同一天可以有多条，按天分组全部显示（本版）。"],
	["1.50", "①新增「她的行程」：每天按时间记下她做了什么、收获了什么，右栏日记页能看到当天行程和总结；②做完事那句话和留言，有连接时先问她（say.ask），由她自己决定说什么，25 秒没回才用兜底句（本版）。"],
	["1.49", "①玩家一直不回话，她会留一句言（放进日记，也会发 note 给宿主）；②画画是真的画：每次画完生成一幅画，存进 user://paintings，右栏「日记」页底部有一格一格的「她的画作」（本版）。"],
	["1.48", "①她做完事会主动开口：「我刚在书桌前看了一会儿书，心里静下来不少。」——带感受的那种；②玩家在对话里让她办事时，她会先走到电脑那边坐下再开始，而不是原地开工（本版）。"],
	["1.47", "闲下来的每件事都有真实后果了：看书/画画/用电脑/泡温泉/荡秋千/下棋/吃饭……都会改她的感受（心情、精神、温暖、饱腹），并记一条生活事件；不是只播个动作（本版）。"],
	["1.46", "改名真的即时生效了：连接设置里「她的名字」一失焦/回车就应用（以前必须点「保存并重连」才存）；对话标题、已有气泡、设置里的「和 X 对话」按钮都会跟着换（本版）。"],
	["1.45", "①她闲下来不再只是乱走：按场景挑正经事做（看书、画画、用电脑、窝沙发、看鱼缸、荡秋千、泡温泉、下象棋、回家…），每件带时长；②做完会发一帧 activity 告诉宿主，宿主能把它写进她的会话，让她自己知道刚才干了什么；对接说明补了第十五节（本版）。"],
	["1.44", "①她干完一件事不会就地杵着了：闲 55 秒就在当前场景换个地方待着，夜里在外面会自己回家；②改名后对话面板的标题和已有气泡会立刻跟着换（以前只有新消息用新名字）（本版）。"],
	["1.43", "①右栏单独一层（HUD 之上），点记录/道具/背包/日记的标签终于有反应了；②她会照顾自己了：饿了先翻包，包里没有就自己去小卖部买最便宜的吃的（钱不够会说），并给宿主发 need 帧（本版）。"],
	["1.42", "修「点哪都说没有可以点东西 + 顶栏按钮压住对话框」：对话面板原来和 HUD 同一图层、被 HUD 盖住，所以点对话框的点击全被 HUD 当成点房间；现在对话面板单独一层（15，HUD 是 10）。点家具也加了兜底命中，没登记进对象表的家具同样能点（本版）。"],
	["1.41", "回归自测补了「画面级」检查：不再只看节点状态，还会截图检查房间区域是不是被一块纯色盖住（以前 47 项全绿、屋子全棕就是这么漏的）（本版）。"],
	["1.40", "修「屋子变黑/点不了家具」：HUD 挪到独立图层后，房间框原来是把整块面积填成木色（以前被房间盖住看不见），现在改成「回」字边框；夜里关灯时的遮罩也加了上限，屋子始终看得清（本版）。"],
	["1.39", "五个反馈：①道具使用次数不再永远是 0（宿主没给就用游戏本地记录）；②她可以写日记了（宿主发 {\"type\":\"diary\"}，右栏日记页直接显示）；③点家具/点她有提示了（手机上点一下会告诉她是谁、这件东西用过几次）；④教程合并成一页「教程 · 对接说明」，底部一键复制整份 Markdown 给 DSH 读（本版）。"],
	["1.38", "①她的名字现在可以自己在「连接机器人软件」里填（留空就用宿主给的）；②修「每隔几十秒自断一次」——回前台不再无脑重连，只在真断线时重连；③沙发能坐了：body.do 的 part 是家具模块 id 时，游戏会真的带她走过去坐下（以前这类帧被静默丢掉）；④答疑补了「她只会说话不会动」怎么接动作工具（本版）。"],
	["1.37", "六个反馈一起修：①「界面不受环境光」开启后屋子变黑（改成独立图层，不再动 z_index）；②③家具自制/家具布置保存不了（安卓上写到了只读目录）；④侧栏偶发消失（用瞬时尺寸当门槛，键盘一弹就永久隐藏）；⑤每次对话新开会话（chat 帧加固定 session）；⑥对话里的名字可以用宿主给的 fishName（本版）。"],
	["1.36", "后台掉线：回到游戏会立刻重连（不再等 2 秒）、切后台前先存盘；设置里新增「屏幕常亮」；答疑页加了「挂后台为什么会被杀」以及怎么让系统少杀它（本版）。"],
	["1.35", "睡觉时长交给接进来的鱼自己定：她可以带一个时长（hours / minutes / durationMs / bedUntil）让游戏记住「这次睡多久」；已经在床上再下一次就是延长或缩短。对接说明补了第十四节（本版）。"],
	["1.34", "修：让她上床睡觉后一小会儿就自己下床。原因是从 data 里就有的 manualRestMs（30 分钟）从来没人读，宿主下一帧说「没在睡」就把人叫起来了；现在手动睡觉会真正锁住这段时间，并且这期间不再回答「该起床了」（本版）。"],
	["1.33", "四项优化：①连接设置加「测试一下」，连不上时直接说原因（端口没开/口令不对/网络不通）；②对话消息带时间戳、等回话时显示「正在输入」；③「界面不受环境光影响」变成可开关（设置 → 常用），夜里界面可选保持明亮；④内置回归自测（tests/selftest.tscn），29 项检查常驻（本版）。"],
	["1.32", "找到「灰色条」的真凶：房间的光照/天气叠层（z_index 101/102）会连 UI 一起染色，夜里盖在对话面板上就是那块灰。对话面板层级提到 300，现在怎么开都是纯纸色（本版）。"],
	["1.31", "对接说明里那段 fish.session / fish.say 标注清楚是示意（不是现成库），并加了「三种能直接跑的做法」，免得再有人照着找不存在的接口（本版）。"],
	["1.30", "对话界面手机上优化：打字时面板自动贴到屏幕上方、只占四成高，软键盘不会再盖住输入框；发完消息自动收起键盘并落回左下；发送按钮加宽（本版）。"],
	["1.29", "对话面板加了硬性裁剪（子节点不许画到矩形外），创建顺序挪到房间之后，不再靠 z_index 硬压（本版）。"],
	["1.28", "修：对话面板被小屋盖住（启动时就创建导致层级排在房间下面）；面板尺寸也改成每次打开重算，不会再歪到屏幕外（本版）。"],
	["1.27", "设置里新增「答疑」页：11 类常见问题（连不上 / 记录空 / 时钟不动 / 她不回 / 住户开关存不了 / 缩放 / 滑动 / 选图 / 震动…）各自怎么解决；《宿主对接说明》补了第十三节，把桥里那段代码原样放进去（本版）。"],
	["1.26", "对话：如果宿主只回「（宿主收到：…）」这类回执，状态栏会直接点出来，免得以为她回话了（本版）。"],
	["1.25", "对话列表不再用引擎的 ScrollContainer（那块灰就是它的默认底色）改成自绘裁剪滚动，彻底断根；《宿主对接说明》补了第十二节「住户资料：住户页的开关为什么存不了」（本版）。"],
	["1.24", "设置：工具区挪到「常用」最上面，教程/对接说明/连接/对话一眼能看到；住户设置的提示改成说实话（分清「没连上」和「连上了但宿主没下发住户资料」）（本版）。"],
	["1.23", "对话面板改为启动就建好（隐藏），她主动开口的消息不会再因为面板没开过而丢掉（本版）。"],
	["1.22", "家具工坊的「检查现有家具」不再触发窗口独占警告（本版）；全量自测 33 项、0 失败。"],
	["1.21", "对话面板：去掉引擎默认的深灰底（之前那块灰就是它）、滚动条移到左边且不压消息；顺手修了连接设置面板里一个会导致打不开的错误（本版）。"],
	["1.20", "把《宿主对接说明》整份做进游戏：设置 → 常用 → 「宿主对接说明」，每一段 JSON 都能单独复制，底部能复制全文（本版）。"],
	["1.19", "教程里加了「宿主需要做什么」一节：把要宿主补的三步（认帧 / 送进她会话 / 回一帧）连同样例 JSON 直接写进游戏，改宿主的人照着做就行（本版）。"],
	["1.18", "教程里补了「和她说话」一节：怎么发、为什么可能不回、宿主需要实现什么（本版）。"],
	["1.17", "收紧 1.16 的兜底：只认 chat*/say/line 这类或带 from 的帧，避免把别的 text 当她说的话；pong 正常处理，未知帧同种只记一次，日志不再被刷屏（本版）。"],
	["1.16", "宿主只要回一帧带 text 的消息（type 随便起）就会显示成她的话；收到不认识的帧会记进连接日志（本版）。"],
	["1.15", "对话面板重做排版：消息不再挤成一列、去掉那条灰带、输入框和按钮统一纸色；宿主 12 秒不回话会明说「可能没实现 chat 帧」（本版）。"],
	["1.14", "新增「对话」：在小屋里直接和肥鱼说话（走同一条链路，帧类型 chat / chat.reply）；panel.data 的 residents 写成数组也认；心跳 2 秒、连上立刻补一次，宿主不再被静默超时误杀（本版）。"],
	["1.13", "设置里加了「使用教程」；修连接相关：welcome 里内嵌的 clock/presence/weather 现在会认，静默断线从 9 秒放宽到 30 秒，连接面板能看到并复制最近事件（本版）。"],
	["1.12", "改名「鲸鱼小屋移植 beta 测试版」，应用名带上版本号（本版）。"],
	["1.11", "连上机器人软件时底部弹一条「已连上」，断线时也会提示一次。"],
	["1.10", "留言面板加了 QQ 群 1132074689：可以一键复制群号或直接打开 QQ 加群（本版）。"],
	["1.9", "连接设置：可以手填宿主的地址/端口/口令，手机上宿主不在默认端口、或者要连电脑上的宿主时用（本版）。"],
	["1.8", "给开发者留言：写下建议后一键复制到剪贴板、本机也存一份；连着机器人软件时会顺手转发一条（本版）。"],
	["1.7", "更新公告、署名与许可证说明。"],
	["1.6", "返回键先关弹窗再退出 · 适配刘海安全区 · 铺满屏去黑边 · 字体补安卓后备 · 界面缩放可调 · 顶栏收起时侧栏仍可开 · 记住上次房间 · 点按震动 · 分享版正式签名 + 32/64 位双架构。"],
	["1.5", "顶栏导航可收成一枚「菜单」，收起状态会记住。"],
	["1.4", "右侧栏可收起，房间占满整宽。"],
	["1.3", "手机端触摸滑动（9 个滚动区）；界面字号整体放大 1.5 倍，对话框同步放大。"],
	["1.2", "没有 game-link.json 时直接连本机 127.0.0.1:18791（token dshcabin），手机版带 AI 的前提。"],
	["1.1", "补 android.permission.INTERNET——此前安卓上完全无法建立任何连接。"],
	["1.0", "首次安卓导出（Godot 4.7.2，arm64-v8a）。"],
]

var _font: SystemFont


func _ready() -> void:
	title = "小屋世界 · 更新与说明"
	# 画布可能比对话框小（手机上是 1920x1080 逻辑画布），尺寸必须夹进可视区，否则底部按钮会被切掉
	var canvas := get_tree().root.get_visible_rect().size
	var box_size := Vector2i(
		mini(UiScale.px(980), int(canvas.x * 0.92)),
		mini(UiScale.px(780), int(canvas.y * 0.86)))
	size = box_size
	min_size = Vector2i(mini(UiScale.px(700), box_size.x), mini(UiScale.px(520), box_size.y))
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"])

	var theme_of := Theme.new()
	theme_of.default_font = _font
	theme_of.default_font_size = UiScale.px(17)
	theme = theme_of

	# 对话框自己的窗口底色默认是引擎深色主题，这里压一块纸色底板，文字才看得见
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
	scroll.custom_minimum_size = Vector2(mini(UiScale.px(880), box_size.x - UiScale.px(90)), mini(UiScale.px(680), box_size.y - UiScale.px(140)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)
	TouchScroll.attach(scroll)
	UiScale.style_scrollbar(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiScale.px(10))
	scroll.add_child(box)

	_line(box, "[b]鲸鱼小屋移植 beta 测试版[/b]　版本 " + str(ProjectSettings.get_setting("application/config/version", "1.12")))
	_line(box, "原作 Cabin World 的安卓移植，非官方版本；测试期功能与文案都可能变。")

	_heading(box, "更新了什么")
	for entry in NOTES:
		_line(box, "[b]%s[/b]　%s" % [entry[0], entry[1]])

	_heading(box, "来源与致谢")
	_line(box, "原作：[b]Cabin World（小屋世界）by VADS[/b]")
	_line(box, "安卓移植：[b]嘿嘿嘿[/b]（2858787648@qq.com）")
	_line(box, "开源仓库：" + REPO)
	_line(box, "许可：代码 MIT，美术、游戏数据与文档 CC BY 4.0")
	_line(box, NOTE)
	_line(box, "[b]例外[/b]：小卖部、电玩城、餐厅的店员像素图（Naiwa）不在上述许可范围内，仅作非商业同人使用，商用前需替换。")
	_line(box, "引擎：Godot Engine 4.7.2（MIT）· © Juan Linietsky、Ariel Manzur 与 Godot 贡献者")
	_line(box, "反馈与讨论：[b]QQ 群 1132074689[/b]")
	_line(box, "本安卓版由 [b]嘿嘿嘿[/b]（2858787648@qq.com）移植与打包：安卓导出、触屏滑动、界面缩放与收起、安全区适配、签名与发布。")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiScale.px(12))
	box.add_child(row)
	var repo_button := Button.new()
	repo_button.text = "打开原作仓库"
	repo_button.pressed.connect(func(): OS.shell_open(REPO))
	row.add_child(repo_button)
	var license_button := Button.new()
	license_button.text = "CC BY 4.0"
	license_button.pressed.connect(func(): OS.shell_open("https://creativecommons.org/licenses/by/4.0/"))
	var feedback_button := Button.new()
	feedback_button.text = "有建议？写给开发者"
	feedback_button.pressed.connect(func(): var panel: Node = load("res://ui/feedback_panel.gd").new(); add_child(panel); panel.popup_centered())
	row.add_child(feedback_button)
	row.add_child(license_button)

	ok_button_text = "知道了"


func _heading(parent: Node, text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiScale.px(6))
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
	label.text = text
	label.add_theme_color_override("default_color", Color("493c30"))
	label.custom_minimum_size.x = UiScale.px(820)
	label.add_theme_color_override("default_color", Color("493c30"))
	parent.add_child(label)
