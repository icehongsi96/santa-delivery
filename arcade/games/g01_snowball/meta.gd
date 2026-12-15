extends RefCounted
## 눈싸움 대작전의 "판이 끝나도 남는 것": 코인 · 보석 · 강화 · 환생 · 펫 · 장비 · 시즌 패스.
## 껍데기의 저장 파일(opt.g01_snowball / meta)에 사전 하나로 들어간다.
## 보석은 게임 안에서만 얻는다. 실제 돈으로 사는 기능은 없다.

# 코인으로 사는 강화. cost = base * grow^레벨
const UPS := {
	"atk": {"name": "공격력", "base": 40.0, "grow": 1.32, "max": 999, "unit": "모든 피해 +8%"},
	"def": {"name": "방어력", "base": 60.0, "grow": 1.4, "max": 10, "unit": "방어선에 닿은 눈사람을 막을 확률 +3%"},
	"hp": {"name": "하트 칸", "base": 300.0, "grow": 2.2, "max": 5, "unit": "하트 칸 +1"},
	"coin": {"name": "코인 벌이", "base": 50.0, "grow": 1.35, "max": 999, "unit": "얻는 코인 +10%"},
	"xp": {"name": "배움", "base": 50.0, "grow": 1.35, "max": 15, "unit": "경험치 +8%"},
	"start": {"name": "시작 카드", "base": 200.0, "grow": 2.0, "max": 5, "unit": "시작할 때 카드 +1장"},
}
const UP_ORDER := ["atk", "def", "coin", "xp", "start"]   # 하트가 없어져 "hp" 는 쓰지 않는다

const PETS := {
	"deer": {"name": "아기 루돌프", "desc": "옆에서 눈덩이를 같이 던집니다", "model": "reindeer", "scale": 1.3},
	"snowman": {"name": "꼬마 눈사람", "desc": "코인을 더 많이 줍습니다", "model": "snowman", "scale": 1.1},
	"gift": {"name": "선물 요정", "desc": "눈사람의 걸음을 늦춥니다", "model": "present-a-round", "scale": 1.5},
	"lantern": {"name": "길잡이 등불", "desc": "경험치를 더 많이 얻습니다", "model": "lantern", "scale": 0.8},
}
const PET_ORDER := ["deer", "snowman", "gift", "lantern"]
const PET_MAX := 10

const SLOTS := {
	"glove": {"name": "장갑", "what": "공격력", "base": [10.0, 20.0, 35.0, 60.0], "per": 3.0},
	"coat": {"name": "외투", "what": "막을 확률", "base": [4.0, 8.0, 12.0, 18.0], "per": 0.5},
	"boots": {"name": "장화", "what": "이동 속도", "base": [5.0, 10.0, 15.0, 22.0], "per": 1.0},
}
const SLOT_ORDER := ["glove", "coat", "boots"]
const RARITY := ["일반", "희귀", "영웅", "전설"]
const RARITY_COLOR := [Color(0.85, 0.88, 0.95), Color(0.45, 0.75, 1.0), Color(0.8, 0.5, 1.0), Color(1.0, 0.8, 0.25)]
const RARITY_ODDS := [0.6, 0.27, 0.1, 0.03]
const PULL_COST := 30
const MERGE_AT := 5   # 강화 +5 를 채우면 한 등급 위로 합성된다

# 끝없는 등급: 전설 다음에도 등급이 끝없이 이어진다(이름 · 색 · 그림은 endless.gd 가 등급 번호로 만들어 낸다).
# 저장에는 예전처럼 등급 번호(rar: 0 = 일반 … 3 = 전설, 4 부터가 새 등급)와 강화 단계(lv)만 들어간다.
const Endless := preload("res://games/g01_snowball/endless.gd")
const Stages := preload("res://games/g01_snowball/stages.gd")
const CHAPTER := 4          # 뽑기 한 "장"에 들어가는 등급 수. 세 장비가 모두 그 장을 넘으면 다음 장이 열린다
const PULL_GROW := 1.4      # 장이 넘어갈 때마다 장비 뽑기 값에 곱해지는 값
const GLOVE_GROW := 1.55    # 전설 다음부터 한 등급마다 장갑 공격력에 곱해지는 값
const COAT_STEP := 1.0      # 전설 다음부터 한 등급마다 외투의 막을 확률 +1%p (COAT_CAP 까지)
const COAT_CAP := 30.0
const BOOTS_STEP := 1.5     # 전설 다음부터 한 등급마다 장화의 이동 속도 +1.5%p (BOOTS_CAP 까지)
const BOOTS_CAP := 45.0
# 막을 확률과 이동 속도는 끝없이 오를 수 없어서, 새 등급의 외투 · 장화에는 끝없이 자라는 두 번째 효과가 붙는다.
const SIDE := {"coat": "코인", "boots": "피해"}
const SIDE_START := 10.0    # 첫 새 등급(신화)에서 +10%
const SIDE_GROW := 1.5      # 그다음 한 등급마다 곱해지는 값
const SIDE_LV := 0.1        # 강화 +1 마다 두 번째 효과 +10%
# 펫 세대: 한 세대(4마리)를 모두 끝까지 키우면 다음 세대가 뽑기에 걸린다.
const PET_GROW := 1.5       # 세대가 넘어갈 때마다 펫 뽑기 값에 곱해지는 값
const PET_EFF := 1.5        # 세대가 넘어갈 때마다 펫 효과에 곱해지는 값
const PET_REFUND := 0.5     # 다 자란 펫이 또 나오면 뽑기 값의 절반을 보석으로 돌려준다
const PET_OWN := 0.01       # 새 세대 펫의 레벨 하나마다 모든 피해 +1% (세대마다 PET_OWN_GROW 배)
const PET_OWN_GROW := 1.3
const SQUAD_MAX := 6        # 산타 옆에 서는 펫 수(가장 새로운 세대부터). 나머지는 효과만 준다

# 시즌 패스: 달마다 새로 시작. 칸마다 무료 보상과 프리미엄 보상이 있다.
const PASS_TIERS := 20
const PASS_STEP := 400          # 한 칸에 필요한 패스 점수
const PASS_PREMIUM_COST := 150  # 프리미엄 줄을 여는 값(보석)

var shell: Node
var game_id := ""
var d := {}


func _init(sh: Node, gid: String) -> void:
	shell = sh
	game_id = gid
	var saved: Variant = shell.opt(gid, "meta", {}) if shell else {}
	d = (saved as Dictionary).duplicate(true) if saved is Dictionary else {}
	_defaults()


## 처음부터 다시: 강화 · 보석 · 펫 · 장비 · 스킨 · 환생 · 도감 · 패스를 모두 지운다.
## 고른 버전(액션/방치형)과 시험용 무료 모드 설정만 남긴다.
func reset() -> void:
	var keep_mode := str(d.get("mode", "action"))
	var keep_free := FREE_TEST
	d = {}
	_defaults()
	d["mode"] = keep_mode
	d["free"] = keep_free
	FREE_TEST = keep_free
	save()


func set_free(on: bool) -> void:
	FREE_TEST = on
	d["free"] = on
	save()


func _defaults() -> void:
	_fill("free", true)
	FREE_TEST = bool(d["free"])
	_fill("coins", 0.0)
	_fill("gems", 60)          # 처음에 뽑기 두 번 해 볼 만큼
	_fill("stars", 0)
	_fill("rebirths", 0)
	_fill("up", {})
	_fill("life_best", 1)
	_fill("pets", {})
	_fill("pet", "")
	_fill("gear", {})
	_fill("mode", "action")
	_fill("idle_stage", 1)
	# 끝없는 스테이지가 생기기 전의 저장: 10단계 뒤의 단계를 새 번호로 옮긴다(예전 한 단계 = 새 1 / DEEP_RATE 단계). 한 번만 한다.
	if not d.has("stage_ver"):
		d["idle_stage"] = Stages.from_old(int(d["idle_stage"]))
		d["stage_ver"] = 1
	_fill("zone_seen", 0)      # 지금까지 본 구역 수(끝없는 스테이지의 눈사람 무리)
	_fill("gen_boss", 0)       # 지금까지 쓰러뜨린 구역 보스 수
	_fill("idle_time", 0)
	_fill("season", "")
	_fill("pass_xp", 0.0)
	_fill("pass_free", 0)
	_fill("pass_prem", 0)
	_fill("pass_open", false)
	var now := season_now()
	if str(d["season"]) != now:
		d["season"] = now
		d["pass_xp"] = 0.0
		d["pass_free"] = 0
		d["pass_prem"] = 0
		d["pass_open"] = false


func _fill(k: String, v: Variant) -> void:
	if not d.has(k):
		d[k] = v


func save() -> void:
	if shell:
		shell.set_opt(game_id, "meta", d.duplicate(true))


static func season_now() -> String:
	var t := Time.get_date_dict_from_system()
	return "%d-%02d" % [t["year"], t["month"]]


# ---------------------------------------------------------------- 돈

## 시험 중: 코인 · 시즌 패스를 값 없이 쓰고, 보석 상점의 묶음을 값 없이 산다. 정식으로 돌릴 때 false 로 바꾼다.
## (저장된 코인과 보석은 건드리지 않으므로, 끄면 원래 가진 만큼으로 돌아간다.)
var FREE_TEST := true   # 저장 파일의 "free" 값을 따른다(내 정보 탭에서 켜고 끈다)
const FREE_AMOUNT := 99999999


func coins() -> int:
	return FREE_AMOUNT if FREE_TEST else int(minf(float(d["coins"]), 9.0e18))   # 정수가 넘치지 않게


func gems() -> int:
	return int(d["gems"])   # 보석은 무료가 아니다. 대신 시험 중에는 보석 상점에서 값 없이 살 수 있다.


func add_coins(n: float) -> void:
	if FREE_TEST and n < 0.0:
		return
	d["coins"] = float(d["coins"]) + n


func add_gems(n: int) -> void:
	d["gems"] = int(d["gems"]) + n


func pass_is_open() -> bool:
	return FREE_TEST or bool(d["pass_open"])


func add_pass(n: float) -> void:
	d["pass_xp"] = float(d["pass_xp"]) + n


# ---------------------------------------------------------------- 강화

func up(k: String) -> int:
	return int((d["up"] as Dictionary).get(k, 0))


func up_cost(k: String) -> int:
	var u: Dictionary = UPS[k]
	return int(minf(roundf(float(u["base"]) * pow(float(u["grow"]), up(k))), 9.0e18))   # 정수가 넘치지 않게


func up_maxed(k: String) -> bool:
	return up(k) >= int(UPS[k]["max"])


func buy_up(k: String) -> bool:
	if up_maxed(k) or coins() < up_cost(k):
		return false
	add_coins(-up_cost(k))
	d["up"][k] = up(k) + 1
	save()
	return true


func up_now(k: String) -> String:
	var lv := up(k)
	match k:
		"atk":
			return "피해 +%d%%" % (8 * lv)
		"def":
			return "막을 확률 %d%%" % (3 * lv)
		"hp":
			return "하트 칸 +%d" % lv
		"coin":
			return "코인 +%d%%" % (10 * lv)
		"xp":
			return "경험치 +%d%%" % (8 * lv)
		"start":
			return "시작 카드 %d장" % lv
	return ""


# ---------------------------------------------------------------- 장비

func gear(slot: String) -> Dictionary:
	return (d["gear"] as Dictionary).get(slot, {})


func gear_rar(slot: String) -> int:
	var g := gear(slot)
	return -1 if g.is_empty() else int(g["rar"])


## 지금 뽑기에 걸린 장(0부터). 세 장비가 모두 그 장의 네 등급을 넘어서야 다음 장으로 간다.
func chapter() -> int:
	var low := 1 << 30
	for s: String in SLOT_ORDER:
		low = mini(low, maxi(gear_rar(s), 0))
	return low / CHAPTER


func rarity_name(rar: int) -> String:
	return str(RARITY[rar]) if rar < RARITY.size() else str(Endless.grade(rar + 1)["name"])


func rarity_color(rar: int) -> Color:
	return RARITY_COLOR[rar] if rar < RARITY_COLOR.size() else Color.html(str(Endless.grade(rar + 1)["color"]))


## 등급 rar 의 장비 이름. 전설까지는 "장갑"처럼 부위 이름 그대로, 그 위로는 만들어 낸 이름.
func gear_name(slot: String, rar: int) -> String:
	return str(SLOTS[slot]["name"]) if rar < RARITY.size() else str(Endless.gear(slot, rar + 1)["name"])


## 장비 그림. lv(강화 단계)만큼 별이 붙는다.
func gear_icon(slot: String, rar := -2, lv := -1) -> Texture2D:
	var g := gear(slot)
	if rar == -2:
		rar = gear_rar(slot)
	if rar < 0:
		return null
	if lv < 0:
		lv = int(g.get("lv", 0))
	return Endless.texture(Endless.gear(slot, rar + 1, mini(lv, 25))["art"])


func gear_pull_cost() -> int:
	return roundi(PULL_COST * pow(PULL_GROW, chapter()))


## 등급 rar · 강화 lv 인 장비의 첫 번째 효과(%). 전설까지는 예전 표 그대로다.
func gear_value_of(slot: String, rar: int, lv: int) -> float:
	var s: Dictionary = SLOTS[slot]
	if rar < RARITY.size():
		return float(s["base"][rar]) + float(s["per"]) * lv
	var top := RARITY.size() - 1
	var over := rar - top
	match slot:
		"glove":
			return (float(s["base"][top]) + float(s["per"]) * lv) * pow(GLOVE_GROW, over)
		"coat":
			return minf(float(s["base"][top]) + COAT_STEP * over + float(s["per"]) * lv, COAT_CAP)
		_:
			return minf(float(s["base"][top]) + BOOTS_STEP * over + float(s["per"]) * lv, BOOTS_CAP)


func gear_value(slot: String) -> float:
	var g := gear(slot)
	if g.is_empty():
		return 0.0
	return gear_value_of(slot, int(g["rar"]), int(g["lv"]))


## 새 등급의 외투 · 장화에 붙는 두 번째 효과(%): 외투는 얻는 코인, 장화는 모든 피해. 끝없이 자란다.
func gear_side(slot: String) -> float:
	var g := gear(slot)
	if g.is_empty() or int(g["rar"]) < RARITY.size() or not SIDE.has(slot):
		return 0.0
	return SIDE_START * pow(SIDE_GROW, int(g["rar"]) - RARITY.size()) * (1.0 + SIDE_LV * int(g["lv"]))


func gear_text(slot: String) -> String:
	var s: Dictionary = SLOTS[slot]
	var g := gear(slot)
	if g.is_empty():
		return "%s   —   아직 없음" % s["name"]
	var rar := int(g["rar"])
	if rar < RARITY.size():
		return "%s   [%s] +%d   —   %s +%.1f%%" % [s["name"], RARITY[rar], int(g["lv"]), s["what"], gear_value(slot)]
	var v := gear_value(slot)
	var text := "%s   [%s] %s +%d   —   %s +%s%%" % [s["name"], rarity_name(rar), gear_name(slot, rar), int(g["lv"]), s["what"],
		("%.1f" % v) if v < 1000.0 else Endless.fmt(v)]
	if SIDE.has(slot):
		text += " · %s +%s%%" % [SIDE[slot], Endless.fmt(gear_side(slot))]
	return text


## 합성: +5 를 채우면 한 등급 위 장비로 합쳐진다. 전설 위로도 끝없이 이어지되,
## 다음 장의 첫 등급까지만 올라간다(그 위는 세 장비가 모두 따라와 다음 장이 열려야 한다. 남은 강화는 그대로 쌓인다).
## 올라간 등급 수를 돌려준다.
func _merge(slot: String) -> int:
	var g := gear(slot)
	if g.is_empty():
		return 0
	var n := 0
	while int(g["lv"]) >= MERGE_AT and int(g["rar"]) < CHAPTER * (chapter() + 1):
		g["lv"] = int(g["lv"]) - MERGE_AT
		g["rar"] = int(g["rar"]) + 1
		d["gear"][slot] = g
		dex_add("gear:%s%d" % [slot, int(g["rar"])])
		n += 1
	return n


## 장비 뽑기. 결과를 알리는 글자를 돌려준다(보석이 모자라면 빈 글자).
## 지금 장의 네 등급 가운데 하나가 예전과 같은 확률로 나온다. 장이 넘어가면 값이 PULL_GROW 배가 된다.
func pull_gear() -> String:
	var cost := gear_pull_cost()
	if gems() < cost:
		return ""
	add_gems(-cost)
	var ch := chapter()
	var slot: String = SLOT_ORDER[randi() % SLOT_ORDER.size()]
	var r := randf()
	var rel := 0
	var acc := 0.0
	for i in RARITY_ODDS.size():
		acc += float(RARITY_ODDS[i])
		if r < acc:
			rel = i
			break
	var rar := ch * CHAPTER + rel
	dex_add("gear:%s%d" % [slot, rar])
	var g := gear(slot)
	var text := ""
	if g.is_empty() or rar > int(g["rar"]):
		# 더 좋은 것이 나오면 갈아입는다(강화 단계는 이어받는다)
		d["gear"][slot] = {"rar": rar, "lv": int(g.get("lv", 0))}
		text = "[%s] %s 을(를) 얻어 바로 입었습니다!" % [rarity_name(rar), gear_name(slot, rar)]
	else:
		# 같거나 낮은 것이 나오면 녹여서 지금 장비를 강화한다
		g["lv"] = int(g["lv"]) + 1 + rel
		d["gear"][slot] = g
		text = "[%s] %s — 녹여서 지금 장비를 +%d 강화했습니다." % [rarity_name(rar), gear_name(slot, rar), 1 + rel]
	if _merge(slot) > 0:
		var now := gear_rar(slot)
		text = "합성 성공!  %s 이(가) [%s] 등급이 되었습니다." % [SLOTS[slot]["name"], rarity_name(now)]
		if now >= RARITY.size():
			text = "합성 성공!  [%s] %s 이(가) 되었습니다." % [rarity_name(now), gear_name(slot, now)]
	if chapter() > ch:
		# 새 장이 열리면 쌓아 둔 강화로 다른 장비도 마저 합성한다
		for s: String in SLOT_ORDER:
			_merge(s)
		text += "   새 등급이 열렸습니다 — %d장 (뽑기 값 보석 %d)" % [chapter() + 1, gear_pull_cost()]
	save()
	return text


# ---------------------------------------------------------------- 펫

func pet_lv(k: String) -> int:
	return int((d["pets"] as Dictionary).get(k, 0))


func pet() -> String:
	return str(d["pet"])


## g 세대의 펫 네 마리. 0세대는 원래 있던 펫, 1세대부터는 "g1_0" 같은 이름으로 저장된다.
func pet_ids(gen: int) -> Array:
	if gen <= 0:
		return PET_ORDER
	return ["g%d_0" % gen, "g%d_1" % gen, "g%d_2" % gen, "g%d_3" % gen]


## 저장된 펫 이름 → [세대, 순서]. 원래 있던 펫은 [0, 순서], 모르는 이름은 [-1, 0].
static func pet_slot(k: String) -> Array:
	var at := PET_ORDER.find(k)
	if at >= 0:
		return [0, at]
	if k.begins_with("g"):
		var p := k.substr(1).split("_")
		if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int() and int(p[0]) >= 1 and int(p[1]) >= 0 and int(p[1]) < 4:
			return [int(p[0]), int(p[1])]
	return [-1, 0]


## 펫 한 마리의 명세: name · kind(하는 일) · gen · art(그림). 원래 있던 펫은 model · scale · desc 도 있다.
func pet_info(k: String) -> Dictionary:
	if PETS.has(k):
		var p: Dictionary = (PETS[k] as Dictionary).duplicate()
		p["gen"] = 0
		p["kind"] = k
		p["art"] = {"base": "pet_giftfairy" if k == "gift" else "pet_" + k, "raw": true, "pet": true}
		return p
	var at := pet_slot(k)
	return Endless.pet(int(at[0]), int(at[1])) if int(at[0]) >= 1 else {}


func pet_name(k: String) -> String:
	return str(pet_info(k).get("name", "???"))


func pet_icon(k: String) -> Texture2D:
	var p := pet_info(k)
	return null if p.is_empty() else Endless.texture(p["art"])


## 지금 뽑기에 걸린 세대: 앞 세대의 네 마리를 모두 끝까지 키우면 다음 세대가 열린다.
func pet_gen() -> int:
	var g := 0
	while true:
		for k: String in pet_ids(g):
			if pet_lv(k) < PET_MAX:
				return g
		g += 1
	return g


func pet_pull_cost() -> int:
	return roundi(PULL_COST * pow(PET_GROW, pet_gen()))


func pull_pet() -> String:
	var cost := pet_pull_cost()
	if gems() < cost:
		return ""
	add_gems(-cost)
	var gen := pet_gen()
	var k: String = pet_ids(gen)[randi() % 4]
	dex_add("pet:" + k)
	var lv := pet_lv(k)
	var text := ""
	if lv == 0:
		d["pets"][k] = 1
		text = "%s 을(를) 만났습니다!" % pet_name(k)
		if pet() == "":
			d["pet"] = k
	elif lv < PET_MAX:
		d["pets"][k] = lv + 1
		text = "%s 이(가) Lv %d 로 자랐습니다." % [pet_name(k), lv + 1]
	else:
		var back := roundi(cost * PET_REFUND)
		add_gems(back)
		text = "%s 은(는) 다 자랐습니다. 대신 보석 %d개를 돌려받았습니다." % [pet_name(k), back]
	if pet_gen() > gen:
		text += "   %d세대 펫이 뽑기에 나타났습니다 (뽑기 값 보석 %d)" % [pet_gen() + 1, pet_pull_cost()]
	save()
	return text


func set_pet(k: String) -> void:
	if pet_lv(k) > 0:
		d["pet"] = k
		save()


## 펫이 눈덩이를 던지는 [간격(초), 산타 눈덩이 피해에 대한 배수].
func pet_throw(k: String) -> Array:
	var lv := pet_lv(k)
	var at := pet_slot(k)
	var gen := int(at[0])
	if gen <= 0:
		return [1.1, 0.5 + 0.1 * lv] if k == "deer" else [1.7, 0.3 + 0.06 * lv]
	var e := pow(PET_EFF, gen)
	return [1.1, (0.5 + 0.1 * lv) * e] if int(at[1]) == 0 else [1.7, (0.3 + 0.06 * lv) * e]


## 새 세대 펫 한 마리가 주는 [모든 피해에 더해지는 배수, 코인에 더해지는 배수] (0.5 = +50%). 보유 효과는 따로다.
func pet_gain(k: String) -> Array:
	var at := pet_slot(k)
	var lv := pet_lv(k)
	if int(at[0]) < 1 or lv <= 0:
		return [0.0, 0.0]
	var e := pow(PET_EFF, int(at[0]))
	match int(at[1]):
		1:
			return [0.0, (0.15 + 0.05 * lv) * e]     # 코인
		2:
			return [(0.10 + 0.03 * lv) * e, 0.0]     # 피해
		3:
			return [(0.06 + 0.02 * lv) * e, (0.06 + 0.02 * lv) * e]   # 둘 다
	return [0.0, 0.0]                                # 0번은 빠르게 던지는 펫


## 새 세대 펫들이 주는 모든 피해 배수(하는 일 + 보유 효과를 모두 더한 것). 옆에 서 있지 않아도 붙는다.
## 펫끼리는 곱하지 않고 더한다: 세대마다 효과가 PET_EFF 배이므로 가장 새로운 세대가 거의 전부를 차지한다.
func pet_power() -> float:
	var add := 0.0
	for k: String in d["pets"]:
		var at := pet_slot(k)
		if int(at[0]) < 1:
			continue
		add += float(pet_gain(k)[0]) + pet_lv(k) * PET_OWN * pow(PET_OWN_GROW, int(at[0]))
	return 1.0 + add


func pet_coin() -> float:
	var add := 0.0
	for k: String in d["pets"]:
		add += float(pet_gain(k)[1])
	return 1.0 + add


## 만난 펫 수
func pet_count() -> int:
	var n := 0
	for k: String in d["pets"]:
		if pet_lv(k) > 0 and int(pet_slot(k)[0]) >= 0:
			n += 1
	return n


## 산타 옆에 서는 펫: 가장 새로운 세대부터 SQUAD_MAX 마리.
func squad() -> Array[String]:
	var out: Array[String] = []
	for g in range(pet_gen(), -1, -1):
		for k: String in pet_ids(g):
			if pet_lv(k) > 0 and out.size() < SQUAD_MAX:
				out.append(k)
	return out


func pet_text(k: String) -> String:
	var lv := pet_lv(k)
	match k:
		"deer":
			return "눈덩이 피해의 %d%% 로 빠르게 던짐" % (50 + 10 * lv)
		"snowman":
			return "코인 +%d%% · 피해 %d%% 로 던짐" % [15 + 5 * lv, 30 + 6 * lv]
		"gift":
			return "눈사람 걸음 -%d%% · 피해 %d%% 로 던짐" % [3 + lv, 30 + 6 * lv]
		"lantern":
			return "경험치 +%d%% · 피해 %d%% 로 던짐" % [10 + 4 * lv, 30 + 6 * lv]
	var at := pet_slot(k)
	if int(at[0]) < 1:
		return ""
	var t := Endless.fmt(float(pet_throw(k)[1]) * 100.0)
	var gain := pet_gain(k)
	match int(at[1]):
		0:
			return "눈덩이 피해의 %s%% 로 빠르게 던짐" % t
		1:
			return "코인 +%s%% · 피해 %s%% 로 던짐" % [Endless.fmt(float(gain[1]) * 100.0), t]
		2:
			return "모든 피해 +%s%% · 피해 %s%% 로 던짐" % [Endless.fmt(float(gain[0]) * 100.0), t]
	return "모든 피해 · 코인 +%s%% · 피해 %s%% 로 던짐" % [Endless.fmt(float(gain[0]) * 100.0), t]


# ---------------------------------------------------------------- 환생

## 가장 멀리 간 깊이. 방치형의 10단계 뒤로는 여러 단계가 예전 한 단계라서(stages.gd), 환생 별은 단계 번호가 아니라 깊이로 센다.
func best_reach() -> int:
	return maxi(int(d["life_best"]), Stages.depth_int(int(d["idle_stage"])))


## 화면에 적는 가장 멀리 간 단계 번호.
func best_stage() -> int:
	return maxi(int(d["life_best"]), int(d["idle_stage"]))


## 지금 환생하면 얻는 별. 5단계부터 받을 수 있다.
func rebirth_gain() -> int:
	return maxi(best_reach() - 3, 0) if best_reach() >= 5 else 0


func rebirth() -> bool:
	var n := rebirth_gain()
	if n <= 0:
		return false
	d["stars"] = int(d["stars"]) + n
	d["rebirths"] = int(d["rebirths"]) + 1
	d["coins"] = 0.0
	d["up"] = {}
	d["life_best"] = 1
	d["idle_stage"] = 1
	d["idle_cps"] = 0.0   # 환생하면 벌이가 처음으로 돌아가므로 속도 기록도 지운다
	d["idle_pps"] = 0.0
	add_gems(20)
	save()
	return true


# ---------------------------------------------------------------- 시즌 패스

func pass_tier() -> int:
	return PASS_TIERS if FREE_TEST else mini(int(float(d["pass_xp"]) / PASS_STEP), PASS_TIERS)


## i 번째 칸(1부터)의 보상: [코인, 보석]
func pass_reward(i: int, premium: bool) -> Array:
	if premium:
		return [150 * i, 10 + (20 if i % 5 == 0 else 0)]
	return [60 * i, 5 if i % 2 == 0 else 0]


func pass_waiting() -> int:
	var n := pass_tier() - int(d["pass_free"])
	if pass_is_open():
		n += pass_tier() - int(d["pass_prem"])
	return n


## 받을 수 있는 보상을 모두 받는다. [코인, 보석] 합계.
func pass_claim() -> Array:
	var c := 0
	var g := 0
	for i in range(int(d["pass_free"]) + 1, pass_tier() + 1):
		var r := pass_reward(i, false)
		c += int(r[0])
		g += int(r[1])
	d["pass_free"] = pass_tier()
	if pass_is_open():
		for i in range(int(d["pass_prem"]) + 1, pass_tier() + 1):
			var r := pass_reward(i, true)
			c += int(r[0])
			g += int(r[1])
		d["pass_prem"] = pass_tier()
	add_coins(float(c))
	add_gems(g)
	save()
	return [c, g]


func pass_unlock() -> bool:
	if pass_is_open() or gems() < PASS_PREMIUM_COST:
		return false
	add_gems(-PASS_PREMIUM_COST)
	d["pass_open"] = true
	save()
	return true


# ---------------------------------------------------------------- 게임에 미치는 값

func atk() -> float:
	return boost_mult("atk") * (1.0 + 0.08 * up("atk")) * (1.0 + 0.15 * int(d["stars"])) * (1.0 + gear_value("glove") / 100.0) \
		* (1.0 + 0.01 * dex_count()) * (1.2 if skin() == "fire" else (1.1 if skin() == "shadow" else 1.0)) \
		* (1.0 + gear_side("boots") / 100.0) * pet_power()


func block() -> float:
	return minf(0.03 * up("def") + gear_value("coat") / 100.0 + (0.06 if skin() == "ice" else 0.0), 0.5)


func hearts_plus() -> int:
	return up("hp")


func speed() -> float:
	return 1.0 + gear_value("boots") / 100.0 + (0.12 if skin() == "shadow" else 0.0)


func coin_mult() -> float:
	var m := boost_mult("coin") * (1.0 + 0.1 * up("coin")) * (1.0 + 0.1 * int(d["stars"]))
	if pet_lv("snowman") > 0:
		m *= 1.15 + 0.05 * pet_lv("snowman")
	if skin() == "gold":
		m *= 1.25
	return m * (1.0 + gear_side("coat") / 100.0) * pet_coin()


func xp_mult() -> float:
	var m := 1.0 + 0.08 * up("xp")
	if pet_lv("lantern") > 0:
		m *= 1.1 + 0.04 * pet_lv("lantern")
	return m


## 자리를 비운 동안의 보상 = 마지막으로 켜 두었을 때 실제로 벌던 속도 × 이 값.
## 보석 상품 "꺼도 진행"이 있으면 OFFLINE_RATE(1.0 = 켜 둔 것과 같은 속도)로 최대 OFFLINE_MAX_H 시간, 시즌 패스 경험치도 같이.
## 없으면 FREE_OFFLINE_RATE(절반)로 최대 FREE_OFFLINE_MAX_H 시간, 코인만.
const OFFLINE_RATE := 1.0
const OFFLINE_MAX_H := 24.0
const FREE_OFFLINE_RATE := 0.5
const FREE_OFFLINE_MAX_H := 8.0
## "꺼도 진행" 상품의 값(보석). 한 번 사면 계속 쓴다.
const OFFLINE_COST := 200


func offline_owned() -> bool:
	return bool(d.get("offline_owned", false))


func buy_offline() -> bool:
	if offline_owned() or gems() < OFFLINE_COST:
		return false
	add_gems(-OFFLINE_COST)
	d["offline_owned"] = true
	save()
	return true


## 방치형으로 싸우는 동안 1분마다 불린다: 그동안 실제로 번 코인 속도(초당, 코인 배수 포함)와
## 시즌 패스 경험치 속도를 기억해 둔다.
func note_idle_rate(per_sec: float, pass_per_sec := 0.0) -> void:
	var old := float(d.get("idle_cps", 0.0))
	d["idle_cps"] = per_sec if old <= 0.0 else old * 0.7 + per_sec * 0.3
	var old_p := float(d.get("idle_pps", 0.0))
	d["idle_pps"] = pass_per_sec if old_p <= 0.0 else old_p * 0.7 + pass_per_sec * 0.3


## 방치형에서 자리를 비운 동안 번 코인. 받은 뒤 시계를 지금으로 맞춘다.
## "꺼도 진행" 상품이 있으면 기록된 속도 그대로 최대 OFFLINE_MAX_H 시간(시즌 패스 경험치도 같이),
## 없으면 그 절반으로 최대 FREE_OFFLINE_MAX_H 시간(코인만). 속도 기록이 없으면(처음이거나 옛 저장) 예전 공식을 쓴다.
## 이 게임은 싸움을 실시간으로 계산해서 비운 시간을 그대로 다시 돌릴 수는 없다. 그래서 단계는 그대로 두고 벌이만 쳐 준다.
func take_offline() -> int:
	var now := int(Time.get_unix_time_from_system())
	var last := int(d["idle_time"])
	d["idle_time"] = now
	if last <= 0:
		return 0
	var own := offline_owned()
	var rate := OFFLINE_RATE if own else FREE_OFFLINE_RATE
	var mins := minf(float(now - last) / 60.0, (OFFLINE_MAX_H if own else FREE_OFFLINE_MAX_H) * 60.0)
	if mins < 1.0:
		return 0
	var cps := float(d.get("idle_cps", 0.0))
	var gain := int(mins * 60.0 * cps * rate) if cps > 0.0 \
		else int(mins * 12.0 * pow(Stages.depth(int(d["idle_stage"])), 1.4) * coin_mult())
	add_coins(float(gain))
	if own and cps > 0.0:
		add_pass(mins * 60.0 * float(d.get("idle_pps", 0.0)) * rate)
	return gain


# ---------------------------------------------------------------- 스킨

const SKINS := {
	"base": {"name": "빨간 산타", "cost": 0, "tint": Color(1, 1, 1, 0.0), "desc": "기본 옷"},
	"ice": {"name": "얼음 산타", "cost": 40, "tint": Color(0.35, 0.7, 1.0, 0.38), "desc": "막을 확률 +6%"},
	"fire": {"name": "불꽃 산타", "cost": 80, "tint": Color(1.0, 0.3, 0.1, 0.38), "desc": "모든 피해 +20%"},
	"gold": {"name": "황금 산타", "cost": 80, "tint": Color(1.0, 0.8, 0.15, 0.42), "desc": "얻는 코인 +25%"},
	"shadow": {"name": "그림자 산타", "cost": 120, "tint": Color(0.15, 0.1, 0.3, 0.5), "desc": "이동 속도 +12%, 모든 피해 +10%"},
}
const SKIN_ORDER := ["base", "ice", "fire", "gold", "shadow"]


func skin() -> String:
	return str(d.get("skin", "base"))


func has_skin(k: String) -> bool:
	return k == "base" or (d.get("skins", []) as Array).has(k)


## 가진 스킨이면 갈아입고, 없으면 보석으로 산다.
func pick_skin(k: String) -> String:
	if not has_skin(k):
		var cost := int(SKINS[k]["cost"])
		if gems() < cost:
			return ""
		add_gems(-cost)
		var list: Array = d.get("skins", [])
		list.append(k)
		d["skins"] = list
	d["skin"] = k
	save()
	return "%s 옷으로 갈아입었습니다." % SKINS[k]["name"]


# ---------------------------------------------------------------- 랭킹(최고 점수로 오르는 등급)

const RANKS := [
	{"name": "눈송이", "score": 0, "coins": 0, "gems": 0},
	{"name": "브론즈", "score": 3000, "coins": 300, "gems": 10},
	{"name": "실버", "score": 10000, "coins": 800, "gems": 20},
	{"name": "골드", "score": 30000, "coins": 2000, "gems": 30},
	{"name": "플래티넘", "score": 80000, "coins": 5000, "gems": 50},
	{"name": "다이아", "score": 200000, "coins": 12000, "gems": 80},
	{"name": "전설의 산타", "score": 500000, "coins": 30000, "gems": 150},
]


func rank_of(best_score: int) -> int:
	var r := 0
	for i in RANKS.size():
		if best_score >= int(RANKS[i]["score"]):
			r = i
	return r


## 새로 오른 등급의 보상을 준다. [코인, 보석, 새 등급 번호(없으면 -1)]
func rank_claim(best_score: int) -> Array:
	var r := rank_of(best_score)
	var had := int(d.get("rank_paid", 0))
	if r <= had:
		return [0, 0, -1]
	var c := 0
	var g := 0
	for i in range(had + 1, r + 1):
		c += int(RANKS[i]["coins"])
		g += int(RANKS[i]["gems"])
	d["rank_paid"] = r
	add_coins(float(c))
	add_gems(g)
	save()
	return [c, g, r]


# ---------------------------------------------------------------- 도감

const DEX := {
	"foe:plain": "눈사람", "foe:hat": "모자 눈사람", "foe:runt": "꼬마 눈사람", "foe:brute": "덩치 눈사람",
	"boss:0": "대왕 눈사람", "boss:1": "서리 마법사", "boss:2": "눈사태 대장",
}
const DEX_GROUPS := [["눈사람", "foe:"], ["보스", "boss:"], ["진화한 스킬", "evo:"], ["펫", "pet:"], ["장비", "gear:"]]
const DEX_TOTAL := 7 + 13 + 4 + 12   # 끝없는 등급의 장비 · 새 세대 펫은 여기에 들지 않는다(dex_extra 로 따로 센다)


## 도감에 올린다(처음이면 true 와 함께 보석 3개). 올린 항목 하나마다 피해 +1%.
func dex_add(key: String, n := 1) -> bool:
	var book: Dictionary = d.get("dex", {})
	var first := not book.has(key)
	book[key] = int(book.get(key, 0)) + n
	d["dex"] = book
	if first:
		add_gems(3)
	return first


func dex_count() -> int:
	return (d.get("dex", {}) as Dictionary).size() + dex_gen()


## 끝없는 스테이지에서 본 눈사람 무리와 쓰러뜨린 구역 보스의 수. 전체 수가 없어서 찾은 만큼만 센다.
## 하나마다 피해 +1% 는 같지만 보석은 주지 않는다(몇천 개가 나오므로).
func dex_gen() -> int:
	return int(d.get("zone_seen", 0)) + int(d.get("gen_boss", 0))


## z 번째 구역의 무리를 봤다. 처음 본 구역이면 true.
func zone_seen(z: int) -> bool:
	if z + 1 <= int(d.get("zone_seen", 0)):
		return false
	d["zone_seen"] = z + 1
	return true


## z 번째 구역의 보스를 쓰러뜨렸다. 처음이면 true.
func gen_boss(z: int) -> bool:
	if z + 1 <= int(d.get("gen_boss", 0)):
		return false
	d["gen_boss"] = z + 1
	return true


## 도감에 올린 것 가운데 끝없는 등급의 장비(전설 위)와 새 세대 펫의 수.
func dex_extra() -> int:
	var n := 0
	for key: String in d.get("dex", {}):
		if key.begins_with("pet:g"):
			n += 1
		elif key.begins_with("gear:"):
			for s: String in SLOT_ORDER:
				if key.begins_with("gear:" + s) and int(key.substr(5 + s.length())) >= RARITY.size():
					n += 1
	return n


func dex_n(key: String) -> int:
	return int((d.get("dex", {}) as Dictionary).get(key, 0))


# ---------------------------------------------------------------- 빠르기(게임 속도)

const SPEED_COST := [0, 50, 120]   # ×1 은 기본, ×2 · ×3 을 여는 값(보석)


func speed_max() -> int:
	return clampi(int(d.get("speed_max", 1)), 1, 3)


func speed_now() -> int:
	return clampi(int(d.get("speed", 1)), 1, speed_max())


func buy_speed() -> bool:
	if speed_max() >= 3 or gems() < int(SPEED_COST[speed_max()]):
		return false
	add_gems(-int(SPEED_COST[speed_max()]))
	d["speed_max"] = speed_max() + 1
	d["speed"] = speed_max()
	save()
	return true


# ---------------------------------------------------------------- 곱하기 부스트(보석, 환생해도 남는다)

const BOOSTS := {
	"atk": {"name": "공격력 곱하기", "what": "모든 피해"},
	"rate": {"name": "공격 속도 곱하기", "what": "던지는 빠르기와 스킬 빠르기"},
	"coin": {"name": "코인 곱하기", "what": "얻는 코인"},
}
const BOOST_ORDER := ["atk", "rate", "coin"]
const BOOST_COST := [100, 200, 400, 800]   # ×2 · ×3 · ×4 · ×5 를 여는 값
const RATE_MULT := [1.0, 1.5, 2.0, 2.5, 3.0]


func boost(k: String) -> int:
	return clampi(int((d.get("boost", {}) as Dictionary).get(k, 0)), 0, BOOST_COST.size())


func boost_mult(k: String) -> float:
	return float(RATE_MULT[boost(k)]) if k == "rate" else 1.0 + boost(k)


func boost_next(k: String) -> float:
	return float(RATE_MULT[boost(k) + 1]) if k == "rate" else 2.0 + boost(k)


func buy_boost(k: String) -> bool:
	if boost(k) >= BOOST_COST.size() or gems() < int(BOOST_COST[boost(k)]):
		return false
	add_gems(-int(BOOST_COST[boost(k)]))
	var b: Dictionary = d.get("boost", {})
	b[k] = boost(k) + 1
	d["boost"] = b
	save()
	return true


# ---------------------------------------------------------------- 자동 강화(보석으로 여는 편의 기능)

const AUTO_COST := 150


func auto_owned() -> bool:
	return bool(d.get("auto_owned", false))


func auto_on() -> bool:
	return auto_owned() and bool(d.get("auto_on", true))


func buy_auto() -> bool:
	if auto_owned() or gems() < AUTO_COST:
		return false
	add_gems(-AUTO_COST)
	d["auto_owned"] = true
	d["auto_on"] = true
	save()
	return true


func toggle_auto() -> void:
	d["auto_on"] = not auto_on()
	save()


## 코인이 모이는 대로 가장 싼 강화부터 하나 찍는다. 찍은 강화의 이름을 돌려준다(없으면 빈 글자).
## 시험 중 무료 모드에서도 여기서는 실제로 번 코인만 쓴다(안 그러면 끝없이 찍힌다).
func auto_step() -> String:
	if not auto_on():
		return ""
	var pick := ""
	for k: String in UP_ORDER:
		if not up_maxed(k) and (pick == "" or up_cost(k) < up_cost(pick)):
			pick = k
	if pick == "" or float(d["coins"]) < float(up_cost(pick)):
		return ""
	d["coins"] = float(d["coins"]) - float(up_cost(pick))
	d["up"][pick] = up(pick) + 1
	return str(UPS[pick]["name"])


# ---------------------------------------------------------------- 보석 상점
# 실제 결제는 연결되어 있지 않다. 값은 화면에 보여 주기 위한 것이고,
# FREE_TEST 인 동안에는 누르면 바로 보석이 들어온다. FREE_TEST 를 끄면 살 수 없다.

const GEM_PACKS := [
	{"name": "보석 한 줌", "gems": 100, "price": "1,200원"},
	{"name": "보석 주머니", "gems": 550, "price": "5,900원"},
	{"name": "보석 상자", "gems": 1200, "price": "12,000원"},
	{"name": "보석 수레", "gems": 6500, "price": "59,000원"},
	{"name": "보석 창고", "gems": 14000, "price": "119,000원"},
]


func buy_gems(i: int) -> bool:
	if not FREE_TEST or i < 0 or i >= GEM_PACKS.size():
		return false
	add_gems(int(GEM_PACKS[i]["gems"]))
	d["gems_bought"] = int(d.get("gems_bought", 0)) + int(GEM_PACKS[i]["gems"])
	save()
	return true
