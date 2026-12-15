extends Control
## 산타의 작업실: 강화 · 장비 · 펫 · 스킨 · 환생 · 시즌 패스 · 랭킹 · 도감.
## B 로 열고 닫는다. Q / E 로 탭을 바꾸고, ↑ ↓ 로 고른 뒤 Space / Enter, 또는 마우스 클릭.

const UI := preload("res://common/ui.gd")
const TABS := ["대기", "강화", "장비", "펫", "스킨", "환생", "패스", "랭킹", "도감", "배수", "보석"]
const GOLD := Color(1.0, 0.84, 0.3)
const ICE := Color(0.7, 0.9, 1.0)

var g: Node          # 게임
var m: RefCounted    # 성장 데이터(meta.gd)
var font: Font
var tab := 0
var note := ""
var arm_rebirth := false
var arm_reset := false
var money: Label
var foot: Label
var tab_box: HBoxContainer
var rows: VBoxContainer
var tab_btns: Array[Button] = []


func setup(game: Node) -> void:
	g = game
	m = game.meta
	font = game.font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.08, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.style(Color(0.04, 0.07, 0.2, 0.96), 22, Color(1.0, 0.84, 0.3, 0.7), 2, 22))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(980.0, 600.0)
	panel.offset_left = -490.0
	panel.offset_right = 490.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := UI.label(font, 32, GOLD, 8)
	title.text = "산타의 작업실"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	money = UI.label(font, 24, Color.WHITE, 6)
	head.add_child(money)
	tab_box = HBoxContainer.new()
	tab_box.add_theme_constant_override("separation", 6)
	col.add_child(tab_box)
	for i in TABS.size():
		var b := _button(str(TABS[i]), 20)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_tab.bind(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_box.add_child(b)
		tab_btns.append(b)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(rows)
	foot = UI.label(font, 19, ICE, 6)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)


func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal", UI.style(Color(0.09, 0.13, 0.32, 0.95), 10, Color(1, 1, 1, 0.12), 1, 10))
	b.add_theme_stylebox_override("hover", UI.style(Color(0.14, 0.2, 0.45, 0.98), 10, Color(1, 1, 1, 0.3), 1, 10))
	b.add_theme_stylebox_override("focus", UI.style(Color(0.16, 0.24, 0.52, 0.98), 10, GOLD, 2, 10))
	b.add_theme_stylebox_override("pressed", UI.style(Color(0.2, 0.3, 0.6, 1.0), 10, GOLD, 2, 10))
	b.add_theme_stylebox_override("disabled", UI.style(Color(0.06, 0.08, 0.18, 0.8), 10, Color(1, 1, 1, 0.05), 1, 10))
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.68, 0.8))
	return b


## 꾹 누르고 있으면 계속 눌러 준다(강화 · 뽑기 · 보석 사기만. 환생이나 출격은 아니다).
const HOLDABLE := ["_buy_up", "_pull_gear", "_pull_pet", "_buy_gems", "_buy_boost"]
var hold_i := -1
var hold_t := 0.0
var hold_rep := 0.0


func _hold_start(i: int) -> void:
	hold_i = i
	hold_t = 0.0
	hold_rep = 0.0


func _process(delta: float) -> void:
	if hold_i < 0 or not visible:
		hold_i = -1
		return
	if not (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_SPACE)
			or Input.is_physical_key_pressed(KEY_ENTER)):
		hold_i = -1
		return
	hold_t += delta
	if hold_t < 0.4:
		return
	hold_rep -= delta
	if hold_rep > 0.0:
		return
	hold_rep = 0.07
	# 살 때마다 줄을 새로 그리므로, 같은 자리의 새 줄을 누른다
	var b: Button = rows.get_child(hold_i) as Button if hold_i < rows.get_child_count() else null
	if b == null or b.disabled or not b.has_meta("act"):
		hold_i = -1
		return
	(b.get_meta("act") as Callable).call()


func open() -> void:
	visible = true
	note = ""
	arm_reset = false
	arm_rebirth = false
	refresh()


func close() -> void:
	visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()


func step_tab(dir: int) -> void:
	_set_tab(posmod(tab + dir, TABS.size()))


func _set_tab(i: int) -> void:
	tab = i
	arm_reset = false
	note = ""
	arm_rebirth = false
	refresh()


## 한 줄 추가. act 가 비어 있으면 읽기만 하는 줄. icon 을 주면 글자 앞에 그림(장비 · 펫)이 붙는다.
func _row(text: String, act := Callable(), on := true, color := Color.WHITE, icon: Texture2D = null) -> void:
	var b := _button(text, 20)
	b.add_theme_color_override("font_color", color)
	if icon != null:
		b.icon = icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 34)
		b.add_theme_color_override("icon_disabled_color", Color.WHITE)
	if act.is_valid() and on:
		b.pressed.connect(act)
		if HOLDABLE.has(str(act.get_method())):
			b.set_meta("act", act)
			b.button_down.connect(_hold_start.bind(rows.get_child_count()))
	else:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		if act.is_valid():
			b.add_theme_color_override("font_disabled_color", Color(0.5, 0.52, 0.6))
		else:
			b.add_theme_color_override("font_disabled_color", color.darkened(0.12))
	rows.add_child(b)


func refresh() -> void:
	if not visible:
		return
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	money.text = "코인 %d      보석 %d      환생 별 %d" % [m.coins(), m.gems(), int(m.d["stars"])]
	for i in tab_btns.size():
		tab_btns[i].add_theme_color_override("font_color", GOLD if i == tab else Color(0.8, 0.85, 0.95))
		tab_btns[i].add_theme_stylebox_override("normal",
			UI.style(Color(0.18, 0.26, 0.55, 1.0) if i == tab else Color(0.07, 0.1, 0.25, 0.95), 10, GOLD if i == tab else Color(1, 1, 1, 0.1), 2 if i == tab else 1, 8))
	tab_btns[6].text = "패스 ●" if m.pass_waiting() > 0 else "패스"
	if m.FREE_TEST:
		money.text = "시험 중: 코인 · 패스 무료      보석 %d      환생 별 %d" % [m.gems(), int(m.d["stars"])]
	match tab:
		0:
			_tab_lobby()
		1:
			_tab_up()
		2:
			_tab_gear()
		3:
			_tab_pet()
		4:
			_tab_skin()
		5:
			_tab_rebirth()
		6:
			_tab_pass()
		7:
			_tab_rank()
		8:
			_tab_dex()
		9:
			_tab_boost()
		10:
			_tab_gems()
	foot.text = note if note != "" else "Q / E 탭 바꾸기   ·   ↑ ↓ 고르기   ·   Space 사기(꾹 누르면 계속)   ·   B 닫기"
	# 첫 번째로 누를 수 있는 줄에 초점을 둔다
	for c in rows.get_children():
		if c is Button and not c.disabled:
			_focus.call_deferred(c)
			break


func _focus(c: Variant) -> void:
	if is_instance_valid(c) and (c as Control).is_inside_tree() and visible:
		(c as Control).grab_focus()


func _say(text: String) -> void:
	note = text
	g.sfx("coin" if text != "" else "bad")
	if text == "":
		note = "코인이나 보석이 모자랍니다."
	g._meta_changed()
	refresh()


# ---------------------------------------------------------------- 탭

## 대기실: 출격하기 전에 지금 산타가 어떤 상태인지 한눈에 본다.
func _tab_lobby() -> void:
	if g.can_start():
		_row("▶  출격!      (%s 버전)" % ("방치형 RPG" if g.idle else "액션"), g.lobby_start, true, GOLD)
		_row("버전 바꾸기      지금: %s" % ("방치형 RPG — 산타가 알아서 싸웁니다" if g.idle else "액션 — 직접 움직이며 싸웁니다"), _mode, true, ICE)
	else:
		_row("싸우는 중입니다.  B 로 돌아갑니다.", Callable(), true, GOLD)
	var best: int = g.best_score()
	_row("최고 기록 %d   ·   등급 %s   ·   가장 멀리 간 단계 %d   ·   환생 %d번" % [best, m.RANKS[m.rank_of(best)]["name"], m.best_stage(), int(m.d["rebirths"])], Callable())
	_row("능력치      공격 ×%s  ·  공격 속도 ×%.1f  ·  코인 ×%s  ·  막을 확률 %d%%  ·  이동 ×%.2f" % [_times(m.atk()), m.boost_mult("rate"), _times(m.coin_mult()), roundi(m.block() * 100.0), m.speed()], Callable(), true, GOLD)
	for s: String in m.SLOT_ORDER:
		var gr: Dictionary = m.gear(s)
		_row("장비      " + m.gear_text(s), Callable(), true, Color(0.6, 0.63, 0.72) if gr.is_empty() else m.rarity_color(int(gr["rar"])), m.gear_icon(s))
	var team: Array[String] = []
	for k: String in m.squad():
		if team.size() < 3:          # 줄에 다 들어가게 앞의 셋만 적는다
			team.append("%s Lv %d" % [m.pet_name(k), m.pet_lv(k)])
	var rest: int = m.pet_count() - team.size()
	_row("분대      " + ((", ".join(team) + ((" 외 %d마리" % rest) if rest > 0 else "")) if not team.is_empty() else "아직 없음 — 펫 탭에서 뽑아 보세요"), Callable())
	_row("스킨      %s   —   %s" % [m.SKINS[m.skin()]["name"], m.SKINS[m.skin()]["desc"]], Callable())
	_row("시험용 무료 모드   —   지금 %s   (켜면 코인 · 패스가 무료, 보석 상점도 무료)" % ("켜짐" if m.FREE_TEST else "꺼짐"), _toggle_free, true, ICE)
	if arm_reset:
		_row("정말 처음부터 다시 합니다 — 한 번 더 누르세요   (되돌릴 수 없습니다)", _do_reset, true, Color(1.0, 0.5, 0.45))
	else:
		_row("처음부터 다시 하기   (강화 · 보석 · 펫 · 장비 · 스킨 · 환생 · 도감을 모두 지웁니다)", _arm_reset, true, Color(1.0, 0.7, 0.6))


func _toggle_free() -> void:
	m.set_free(not m.FREE_TEST)
	_say("시험용 무료 모드를 %s." % ("켰습니다" if m.FREE_TEST else "껐습니다"))


func _arm_reset() -> void:
	arm_reset = true
	refresh()


func _do_reset() -> void:
	arm_reset = false
	m.reset()
	g.sfx("win")
	g.after_reset()


func _mode() -> void:
	g._toggle_mode()
	refresh()


func _tab_up() -> void:
	for k: String in m.UP_ORDER:
		var u: Dictionary = m.UPS[k]
		if m.up_maxed(k):
			_row("%s  Lv %d   (%s)   —   끝까지 올렸습니다" % [u["name"], m.up(k), m.up_now(k)], Callable(), true, GOLD)
		else:
			_row("%s  Lv %d   (%s)      %s      코인 %d" % [u["name"], m.up(k), m.up_now(k), u["unit"], m.up_cost(k)],
				_buy_up.bind(k), m.coins() >= m.up_cost(k))
	if m.speed_max() >= 3:
		_row("빠르기 ×3 까지 열었습니다   —   판을 하는 동안 F 로 바꿉니다", Callable(), true, GOLD)
	else:
		_row("빠르기 ×%d 열기      보석 %d      (판을 하는 동안 F 로 바꿉니다)" % [m.speed_max() + 1, int(m.SPEED_COST[m.speed_max()])],
			_buy_speed, m.gems() >= int(m.SPEED_COST[m.speed_max()]), ICE)
	if not m.auto_owned():
		_row("자동 강화 열기      보석 %d      (코인이 모이는 대로 가장 싼 강화부터 알아서 찍습니다)" % m.AUTO_COST, _buy_auto, m.gems() >= m.AUTO_COST, ICE)
	else:
		_row("자동 강화   —   지금 %s   (눌러서 바꾸기)" % ("켜짐" if m.auto_on() else "꺼짐"), _toggle_auto, true, GOLD if m.auto_on() else Color.WHITE)
	if not m.offline_owned():
		_row("꺼도 진행 열기      보석 %d      (방치형을 꺼 두어도 켜 둔 것과 같은 속도로 법니다. 없으면 절반만)" % m.OFFLINE_COST, _buy_offline, m.gems() >= m.OFFLINE_COST, ICE)
	else:
		_row("꺼도 진행   —   보유 중   (방치형을 꺼 두어도 켜 둔 것과 같은 속도로, 최대 %d시간)" % int(m.OFFLINE_MAX_H), Callable(), true, GOLD)
	if g.can_buy_card():
		_row("스킬 카드 한 장 더  (이번 판만)      코인 %d" % g.card_cost(), _buy_card, m.coins() >= g.card_cost(), ICE)
	else:
		_row("스킬 카드 사기는 액션 버전에서 판을 하는 동안 열립니다.", Callable(), true, Color(0.7, 0.75, 0.85))


func _buy_up(k: String) -> void:
	_say("%s 을(를) 올렸습니다." % m.UPS[k]["name"] if m.buy_up(k) else "")


func _buy_auto() -> void:
	_say("자동 강화를 열었습니다. 코인이 모이면 알아서 찍습니다." if m.buy_auto() else "")


func _buy_offline() -> void:
	_say("꺼도 진행을 열었습니다. 이제 방치형을 꺼 두어도 켜 둔 것과 같은 속도로 법니다." if m.buy_offline() else "")


func _toggle_auto() -> void:
	m.toggle_auto()
	_say("자동 강화를 %s." % ("켰습니다" if m.auto_on() else "껐습니다"))


func _buy_speed() -> void:
	_say("빠르기 ×%d 을(를) 열었습니다." % m.speed_max() if m.buy_speed() else "")
	g._apply_speed()


func _buy_card() -> void:
	if g.buy_card():
		g.sfx("coin")
		g.toggle_shop()   # 닫으면 바로 카드가 뜬다
	else:
		_say("")


func _tab_gems() -> void:
	_row("보석 상점   —   지금 가진 보석 %d" % m.gems(), Callable(), true, GOLD)
	for i in m.GEM_PACKS.size():
		var p: Dictionary = m.GEM_PACKS[i]
		if m.FREE_TEST:
			_row("%s      보석 %d      %s  →  시험 중 무료" % [p["name"], int(p["gems"]), p["price"]], _buy_gems.bind(i), true, ICE)
		else:
			_row("%s      보석 %d      %s" % [p["name"], int(p["gems"]), p["price"]], _buy_gems.bind(i), false)
	_row("실제 결제는 연결되어 있지 않습니다. 시험 중에는 누르면 바로 들어옵니다." if m.FREE_TEST
		else "실제 결제가 연결되어 있지 않아 지금은 살 수 없습니다.", Callable(), true, Color(0.7, 0.75, 0.85))


func _buy_gems(i: int) -> void:
	if m.buy_gems(i):
		_say("%s — 보석 %d개를 받았습니다." % [m.GEM_PACKS[i]["name"], int(m.GEM_PACKS[i]["gems"])])
	else:
		_say("")


func _tab_boost() -> void:
	_row("보석으로 여는 곱하기 부스트입니다. 한 번 열면 환생해도 그대로 남습니다.", Callable(), true, GOLD)
	for k: String in m.BOOST_ORDER:
		var b: Dictionary = m.BOOSTS[k]
		if m.boost(k) >= m.BOOST_COST.size():
			_row("%s   ×%.1f   —   끝까지 열었습니다 (%s)" % [b["name"], m.boost_mult(k), b["what"]], Callable(), true, GOLD)
		else:
			var cost := int(m.BOOST_COST[m.boost(k)])
			_row("%s   지금 ×%.1f  →  ×%.1f      (%s)      보석 %d" % [b["name"], m.boost_mult(k), m.boost_next(k), b["what"], cost],
				_buy_boost.bind(k), m.gems() >= cost)
	_row("보석은 보스 · 도감 · 시즌 패스 · 랭킹 보상 · 환생으로 얻습니다. 실제 돈으로 사는 기능은 없습니다.", Callable(), true, Color(0.7, 0.75, 0.85))


func _buy_boost(k: String) -> void:
	_say("%s 을(를) 한 단계 열었습니다." % m.BOOSTS[k]["name"] if m.buy_boost(k) else "")


func _tab_gear() -> void:
	var ch: int = m.chapter()
	var cost: int = m.gear_pull_cost()
	var odds: PackedStringArray = []
	for i in m.RARITY_ODDS.size():
		odds.append("%s %d%%" % [m.rarity_name(ch * m.CHAPTER + i), roundi(float(m.RARITY_ODDS[i]) * 100.0)])
	_row("장비 뽑기  %d장      보석 %d      (%s)" % [ch + 1, cost, " · ".join(odds)], _pull_gear, m.gems() >= cost, GOLD)
	for s: String in m.SLOT_ORDER:
		var gr: Dictionary = m.gear(s)
		_row(m.gear_text(s), Callable(), true, Color.WHITE if gr.is_empty() else m.rarity_color(int(gr["rar"])), m.gear_icon(s))
	_row("같은 장비는 녹여서 강화하고, +5 를 채우면 한 등급 위로 합성됩니다. 등급에는 끝이 없습니다.", Callable(), true, Color(0.7, 0.75, 0.85))
	# 다음 장: 세 장비가 모두 지금 장을 넘어서면 열린다. 거기서 처음 나오는 장갑을 미리 보여 준다
	var next: int = (ch + 1) * m.CHAPTER
	_row("다음 %d장   —   세 장비가 모두 [%s] 이(가) 되면 열림   ·   보석 %d   ·   새 등급 %s ~ %s" % [ch + 2, m.rarity_name(next),
		roundi(m.PULL_COST * pow(m.PULL_GROW, ch + 1)), m.rarity_name(next), m.rarity_name(next + m.CHAPTER - 1)],
		Callable(), true, m.rarity_color(next), m.gear_icon("glove", next, 0))


func _pull_gear() -> void:
	_say(m.pull_gear())


func _tab_pet() -> void:
	var gen: int = m.pet_gen()
	var cost: int = m.pet_pull_cost()
	_row("펫 뽑기  %d세대      보석 %d      (또 나오면 레벨 +1 · 다 자란 펫이면 보석 절반을 돌려받음)" % [gen + 1, cost],
		_pull_pet, m.gems() >= cost, GOLD)
	for k: String in m.pet_ids(gen):
		var lv: int = m.pet_lv(k)
		if lv == 0:
			_row("???   —   아직 만나지 못했습니다", Callable(), true, Color(0.6, 0.63, 0.72))
		else:
			var p: Dictionary = m.pet_info(k)
			_row("%s  Lv %d%s   —   %s" % [p["name"], lv, " (다 자람)" if lv >= m.PET_MAX else "", m.pet_text(k)], Callable(), true,
				Color.html(str(p["color"])).lightened(0.35) if p.has("color") else Color.WHITE, m.pet_icon(k))
	if gen > 0:
		var pw: float = m.pet_power()
		var pc: float = m.pet_coin()
		_row("지난 세대 %d마리는 다 자랐습니다   —   새 세대 효과 합계: 모든 피해 ×%s · 코인 ×%s" % [gen * 4,
			m.Endless.fmt(pw) if pw >= 10000.0 else "%.2f" % pw, m.Endless.fmt(pc) if pc >= 10000.0 else "%.2f" % pc], Callable(), true, GOLD)
	_row("네 마리를 모두 Lv %d 까지 키우면 다음 세대가 나옵니다 (보석 %d). 세대에는 끝이 없습니다." % [m.PET_MAX,
		roundi(m.PULL_COST * pow(m.PET_GROW, gen + 1))], Callable(), true, Color(0.7, 0.75, 0.85))
	_row("만난 펫은 함께 싸웁니다. 산타 옆에는 새 세대부터 %d마리가 서고, 나머지는 효과만 줍니다." % m.SQUAD_MAX, Callable(), true, Color(0.7, 0.75, 0.85))


func _pull_pet() -> void:
	_say(m.pull_pet())


func _set_pet(k: String) -> void:
	m.set_pet(k)
	_say("%s 을(를) 데리고 갑니다." % m.pet_name(k))


func _tab_skin() -> void:
	for k: String in m.SKIN_ORDER:
		var s: Dictionary = m.SKINS[k]
		var on: bool = m.skin() == k
		var text := "%s   —   %s" % [s["name"], s["desc"]]
		if on:
			_row(text + "      ◀ 입고 있음", Callable(), true, GOLD)
		elif m.has_skin(k):
			_row(text + "      갈아입기", _pick_skin.bind(k))
		else:
			_row(text + "      보석 %d" % int(s["cost"]), _pick_skin.bind(k), m.gems() >= int(s["cost"]))


func _pick_skin(k: String) -> void:
	_say(m.pick_skin(k))


func _tab_rebirth() -> void:
	var n: int = m.rebirth_gain()
	_row("환생 %d번   ·   환생 별 %d개   (별 하나마다 피해 +15%%, 코인 +10%%)" % [int(m.d["rebirths"]), int(m.d["stars"])], Callable(), true, GOLD)
	if m.best_stage() > m.Stages.DEEP_FROM:
		_row("이번 생에서 가장 멀리 간 단계: %d단계   (깊이 %d · %d단계 뒤로는 %d단계마다 깊이 1 · 환생 별은 깊이로 셉니다)" % [m.best_stage(), m.best_reach(),
			m.Stages.DEEP_FROM, roundi(1.0 / m.Stages.DEEP_RATE)], Callable())
	else:
		_row("이번 생에서 가장 멀리 간 단계: %d단계" % m.best_stage(), Callable())
	_row("환생하면 코인과 코인 강화, 단계 기록이 처음으로 돌아갑니다.", Callable(), true, Color(0.7, 0.75, 0.85))
	_row("보석 · 펫 · 장비 · 스킨 · 부스트 · 도감 · 시즌 패스는 그대로 남고, 보석 20개를 받습니다.", Callable(), true, Color(0.7, 0.75, 0.85))
	if n <= 0:
		_row("5단계까지 가면 환생할 수 있습니다.", Callable(), true, ICE)
	elif arm_rebirth:
		_row("정말 환생합니다 — 한 번 더 누르세요   (환생 별 +%d)" % n, _do_rebirth, true, Color(1.0, 0.5, 0.45))
	else:
		_row("환생하기   (환생 별 +%d)" % n, _arm, true, ICE)


func _arm() -> void:
	arm_rebirth = true
	refresh()


func _do_rebirth() -> void:
	arm_rebirth = false
	if m.rebirth():
		g.sfx("win")
		g.after_rebirth()


func _tab_pass() -> void:
	var tier: int = m.pass_tier()
	var into := int(float(m.d["pass_xp"])) % int(m.PASS_STEP)
	_row("%s 시즌   ·   %d / %d 칸   ·   다음 칸까지 %d / %d" % [str(m.d["season"]), tier, m.PASS_TIERS,
		0 if tier >= m.PASS_TIERS else into, m.PASS_STEP], Callable(), true, GOLD)
	_row("눈사람을 쓰러뜨리고 보스를 잡으면 패스 점수가 쌓입니다. 달이 바뀌면 새 시즌이 시작됩니다.", Callable(), true, Color(0.7, 0.75, 0.85))
	var wait: int = m.pass_waiting()
	_row("보상 받기   (받을 보상 %d개)" % wait, _claim_pass, wait > 0, ICE)
	if not m.pass_is_open():
		_row("프리미엄 줄 열기      보석 %d      (칸마다 코인과 보석을 더 받습니다)" % m.PASS_PREMIUM_COST, _open_pass, m.gems() >= m.PASS_PREMIUM_COST)
	else:
		_row("프리미엄 줄이 열려 있습니다.", Callable(), true, GOLD)
	# 다음 칸 몇 개를 미리 보여 준다
	for i in range(tier + 1, mini(tier + 4, m.PASS_TIERS) + 1):
		var a: Array = m.pass_reward(i, false)
		var b: Array = m.pass_reward(i, true)
		_row("%d칸      무료: 코인 %d%s      프리미엄: 코인 %d · 보석 %d" % [i, a[0], (" · 보석 %d" % a[1]) if int(a[1]) > 0 else "", b[0], b[1]],
			Callable(), true, Color(0.8, 0.84, 0.92))


func _claim_pass() -> void:
	var r: Array = m.pass_claim()
	_say("코인 %d, 보석 %d 을(를) 받았습니다." % [r[0], r[1]])


func _open_pass() -> void:
	_say("프리미엄 줄을 열었습니다." if m.pass_unlock() else "")


func _tab_rank() -> void:
	var best: int = g.best_score()
	var mine: int = m.rank_of(best)
	_row("내 최고 점수 %d   ·   지금 등급: %s" % [best, m.RANKS[mine]["name"]], Callable(), true, GOLD)
	for i in range(1, m.RANKS.size()):
		var r: Dictionary = m.RANKS[i]
		_row("%s   —   %d점      보상: 코인 %d · 보석 %d%s" % [r["name"], r["score"], r["coins"], r["gems"],
			"      ✔ 받음" if i <= int(m.d.get("rank_paid", 0)) else ""], Callable(), true,
			Color.WHITE if i <= mine else Color(0.62, 0.66, 0.76))
	_row("등급 보상은 그 점수를 처음 넘긴 판이 끝날 때 자동으로 들어옵니다. (이 컴퓨터 안의 기록입니다)", Callable(), true, Color(0.7, 0.75, 0.85))


func _tab_dex() -> void:
	var extra: int = m.dex_extra()   # 끝없는 등급의 장비 · 새 세대 펫은 전체 수가 없어서 찾은 만큼만 센다
	var zgen: int = m.dex_gen()      # 끝없는 스테이지의 눈사람 무리 · 구역 보스도 찾은 만큼만 센다
	_row("도감 %d / %d%s%s   ·   올린 항목 하나마다 모든 피해 +1%%   (지금 +%d%%)" % [m.dex_count() - extra - zgen, m.DEX_TOTAL,
		("  +  끝없는 등급 %d" % extra) if extra > 0 else "", ("  +  구역 %d" % zgen) if zgen > 0 else "", m.dex_count()], Callable(), true, GOLD)
	var book: Dictionary = m.d.get("dex", {})
	for grp: Array in m.DEX_GROUPS:
		var names: PackedStringArray = []
		var total := 0
		match str(grp[1]):
			"foe:", "boss:":
				for key: String in m.DEX:
					if key.begins_with(str(grp[1])):
						total += 1
						names.append("%s ×%d" % [m.DEX[key], int(book[key])] if book.has(key) else "???")
			"evo:":
				total = g.ORDER.size()
				for k: String in g.ORDER:
					if book.has("evo:" + k):
						names.append(str(g.EVO[k][0]))
			"pet:":
				# 새로 찾은 것부터 보여 준다. 전체 수는 지금까지 열린 세대까지만 센다(세대에는 끝이 없다)
				total = (m.pet_gen() + 1) * 4
				for gen in range(m.pet_gen(), -1, -1):
					for k: String in m.pet_ids(gen):
						if book.has("pet:" + k) and names.size() < 12:
							names.append(m.pet_name(k))
			"gear:":
				# 전체 수는 지금 장에서 나올 수 있는 등급까지만 센다(등급에는 끝이 없다)
				var top: int = (m.chapter() + 1) * m.CHAPTER
				total = 3 * (top + 1)
				for r in range(top, -1, -1):
					for s: String in m.SLOT_ORDER:
						if book.has("gear:%s%d" % [s, r]) and names.size() < 12:
							names.append(("%s %s" % [m.RARITY[r], m.SLOTS[s]["name"]]) if r < m.RARITY.size() else m.gear_name(s, r))
		var text := ", ".join(names) if names.size() > 0 else "아직 없음"
		if text.length() > 44:
			text = text.substr(0, 42) + "…"
		_row("%s  (%d / %d)      %s" % [grp[0], _have(book, str(grp[1])), total, text], Callable())
	var zs := int(m.d.get("zone_seen", 0))
	if zs > 0:
		_row("구역의 눈사람 무리  (%d)   ·   구역 보스  (%d)      마지막: %s" % [zs, int(m.d.get("gen_boss", 0)),
			m.Stages.theme(zs - 1)["name"]], Callable())
	_row("처음 올릴 때마다 보석 3개를 받습니다. (구역의 무리와 구역 보스는 보석 없이 피해만 오릅니다)", Callable(), true, Color(0.7, 0.75, 0.85))


## 배수를 짧게 적는다. 끝없는 등급에서는 수가 아주 커지므로 만 배부터는 줄여 쓴다.
func _times(v: float) -> String:
	return ("%.2f" % v) if v < 10000.0 else str(m.Endless.fmt(v))


func _have(book: Dictionary, prefix: String) -> int:
	var n := 0
	for key: String in book:
		if key.begins_with(prefix):
			n += 1
	return n
