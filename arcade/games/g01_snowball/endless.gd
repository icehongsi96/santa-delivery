extends RefCounted
## 끝없는 등급 사다리: 장비 등급과 펫 세대에 끝이 없게 만드는 생성기.
## 등급 번호(1, 2, 3 …)만 주면 이름 · 색 · 그림이 정해진 규칙으로 나온다. 난수를 쓰지 않아서 언제 불러도 같은 결과가 나오고,
## 저장에는 "몇 등급인가"만 들어간다. 그림은 에셋 묶음의 원본 그림(endless_art_data.gd)의 색을 돌리고
## 뒤에 오라, 앞에 장식과 별을 얹어 SVG 글자로 만든 뒤 Image.load_svg_from_string 으로 읽는다.
## (웹 게임 쪽의 endless.js 와 같은 규칙이다. 한쪽을 바꾸면 다른 쪽도 같이 바꾼다.)

const ART := preload("res://games/g01_snowball/endless_art_data.gd")

const PER := 4   # 뽑기 한 "장"에 들어가는 등급 수(일반 · 희귀 · 영웅 · 전설처럼 4개씩)

# ---------------------------------------------------------------- 등급 이름과 색

const GRADES := ["일반", "희귀", "영웅", "전설", "신화", "고대", "초월", "불멸", "천상", "태초",
	"심연", "창세", "영겁", "무한", "성좌", "은하", "차원", "절대", "근원", "종극"]
const GRADE_FIX := ["#b9b3a4", "#58c8ff", "#c58aff", "#ffb13a", "#ff5a7a"]   # 에셋 묶음의 등급 색
const ROMAN := [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"],
	[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]


static func roman(n: int) -> String:
	var s := ""
	for p: Array in ROMAN:
		while n >= int(p[0]):
			s += str(p[1])
			n -= int(p[0])
	return s


## "#rrggbb" → [색상(0~360), 채도, 밝기]
static func hex_to_hsl(hex: String) -> Array:
	if hex.length() == 4:
		hex = "#" + hex[1] + hex[1] + hex[2] + hex[2] + hex[3] + hex[3]
	var r := hex.substr(1, 2).hex_to_int() / 255.0
	var g := hex.substr(3, 2).hex_to_int() / 255.0
	var b := hex.substr(5, 2).hex_to_int() / 255.0
	var mx := maxf(r, maxf(g, b))
	var mn := minf(r, minf(g, b))
	var l := (mx + mn) / 2.0
	var d := mx - mn
	if d == 0.0:
		return [0.0, 0.0, l]
	var s := d / (1.0 - absf(2.0 * l - 1.0))
	var h := 0.0
	if mx == r:
		h = fmod((g - b) / d, 6.0)
	elif mx == g:
		h = (b - r) / d + 2.0
	else:
		h = (r - g) / d + 4.0
	return [fmod(h * 60.0 + 360.0, 360.0), s, l]


static func hsl_to_hex(h: float, s: float, l: float) -> String:
	h = fmod(fmod(h, 360.0) + 360.0, 360.0)
	s = clampf(s, 0.0, 1.0)
	l = clampf(l, 0.0, 1.0)
	var c := (1.0 - absf(2.0 * l - 1.0)) * s
	var x := c * (1.0 - absf(fmod(h / 60.0, 2.0) - 1.0))
	var m := l - c / 2.0
	var rgb := [c, x, 0.0]
	if h >= 300.0:
		rgb = [c, 0.0, x]
	elif h >= 240.0:
		rgb = [x, 0.0, c]
	elif h >= 180.0:
		rgb = [0.0, x, c]
	elif h >= 120.0:
		rgb = [0.0, c, x]
	elif h >= 60.0:
		rgb = [x, c, 0.0]
	return "#%02x%02x%02x" % [int(floor((float(rgb[0]) + m) * 255.0 + 0.5)), int(floor((float(rgb[1]) + m) * 255.0 + 0.5)),
		int(floor((float(rgb[2]) + m) * 255.0 + 0.5))]


## tier: 1 부터 끝없이. 20개 이름을 다 쓰면 "일반 II", "희귀 II" … 로 이어진다.
static func grade(tier: int) -> Dictionary:
	var i := (tier - 1) % GRADES.size()
	var cyc := (tier - 1) / GRADES.size()
	var fix := cyc == 0 and i < GRADE_FIX.size()
	var hue := int(floor(float(hex_to_hsl(str(GRADE_FIX[i]))[0]) + 0.5)) if fix else (i * 47 + 200 + cyc * 23) % 360
	var hex := str(GRADE_FIX[i]) if fix else hsl_to_hex(float(hue), 0.85, 0.66)
	return {"tier": tier, "i": i, "cyc": cyc, "name": str(GRADES[i]) + ((" " + roman(cyc + 1)) if cyc > 0 else ""),
		"hue": hue, "color": hex}


# ---------------------------------------------------------------- 장비 이름
# 꾸밈말 29 × 재료 23 × 모양 7 = 4,669개가 겹치지 않게 돈다(서로소인 걸음으로 고른다).

const PRE := ["새벽의", "황혼의", "폭풍의", "서리의", "불꽃의", "심연의", "별빛의", "달빛의", "태양의", "천둥의",
	"망각의", "영원의", "파멸의", "수호의", "맹세의", "침묵의", "진홍의", "칠흑의", "백은의", "황금의",
	"비취의", "창공의", "대지의", "해일의", "환영의", "운명의", "용맹의", "성스러운", "잊혀진"]
const MAT := ["흑요석", "미스릴", "오리하르콘", "아다만트", "용골", "수정", "월광석", "성운석", "혈석", "청옥",
	"홍옥", "황옥", "자수정", "흑철", "백금", "운철", "용린", "뇌정석", "빙정", "화염석", "세계수", "성흔", "공허석"]
# 부위마다 [모양 이름, 바탕 그림] 7개
const FORMS := {
	"glove": [["장갑", "glove_2"], ["벙어리장갑", "glove_1"], ["별 장갑", "glove_3"], ["산타 장갑", "glove_4"],
		["털장갑", "glove_1"], ["눈꽃 장갑", "glove_2"], ["마법 장갑", "glove_3"]],
	"coat": [["외투", "coat_2"], ["코트", "coat_1"], ["별빛 외투", "coat_3"], ["산타 외투", "coat_4"],
		["목도리", "scarf"], ["망토", "cape"], ["털모자", "hat_santa"]],
	"boots": [["장화", "boots_2"], ["가죽 장화", "boots_1"], ["별 장화", "boots_3"], ["날개 장화", "boots_4"],
		["털장화", "boots_1"], ["눈꽃 장화", "boots_2"], ["마법 장화", "boots_3"]],
}
const LEGACY_ART := {
	"glove": ["glove_1", "glove_2", "glove_3", "glove_4"],
	"coat": ["coat_1", "coat_2", "coat_3", "coat_4"],
	"boots": ["boots_1", "boots_2", "boots_3", "boots_4"],
}
const AURAS := ["glow", "flame", "shard", "bolt", "ring"]
const ORNS := ["sparkle", "orb", "rune", "crest"]


static func name_period() -> int:
	return PRE.size() * MAT.size() * 7


## 장비 한 점의 명세. tier 1~4 는 원래 있던 네 등급(그림도 원래 것), 5 부터는 만들어 낸 것.
## stars: 그림 아래에 붙는 별 수(이 게임에서는 +강화 단계).
static func gear(slot: String, tier: int, stars := 0) -> Dictionary:
	var g := grade(tier)
	var f: Array = FORMS[slot]
	if tier <= PER:
		return {"slot": slot, "tier": tier, "grade": g, "name": str(GRADES[tier - 1]) + " " + str(f[0][0]), "form": -1,
			"art": {"base": str(LEGACY_ART[slot][tier - 1]), "raw": true, "color": g["color"], "stars": stars}}
	var n := tier - PER - 1
	var form := (n * 3) % 7
	var lap := n / name_period()
	var nm := str(PRE[(n * 7 + 3) % PRE.size()]) + " " + str(MAT[(n * 5 + 1) % MAT.size()]) + " " + str(f[form][0])
	if lap > 0:
		nm += " %d세" % (lap + 1)
	return {"slot": slot, "tier": tier, "grade": g, "name": nm, "form": form,
		"art": {"base": str(f[form][1]), "hue": int(g["hue"]), "color": g["color"], "aura": str(AURAS[n % 5]),
			"orn": str(ORNS[(n * 3 + 1) % 4]), "rich": mini(3, int(g["cyc"])), "stars": stars}}


# ---------------------------------------------------------------- 펫
# 세대마다 4마리. 1세대부터는 종 16 × 속성 13 = 208마리가 겹치지 않게 돈다.

const SPECIES := [["ember", "불씨 정령"], ["fairy", "요정"], ["toad", "두꺼비"], ["wolf", "늑대"], ["deer", "사슴"],
	["snowman", "눈사람"], ["giftfairy", "선물 요정"], ["lantern", "등불"], ["cat", "고양이"], ["dog", "강아지"],
	["bunny", "토끼"], ["bear", "곰"], ["fox", "여우"], ["penguin", "펭귄"], ["dragon", "아기 용"], ["unicorn", "유니콘"]]
const ELEMS := [["불꽃", 14], ["서리", 195], ["번개", 52], ["숲", 130], ["달빛", 262], ["태양", 36], ["그림자", 285],
	["무지개", 322], ["별빛", 228], ["용암", 0], ["폭풍", 172], ["수정", 302], ["심해", 212]]
const PET_LAP := ["", "고대 ", "태초의 ", "영겁의 ", "무한의 "]
const KINDS := ["strike", "gold", "power", "twin"]
const ACCS := ["wing", "halo", "circle", "orb"]
const PET_N := 4


## gen: 1 이상, i: 0~3
static func pet(gen: int, i: int) -> Dictionary:
	var n := (gen - 1) * PET_N + i
	var sp: Array = SPECIES[(n * 5 + 2) % SPECIES.size()]
	var el: Array = ELEMS[(n * 4 + 1) % ELEMS.size()]
	var lap := n / (SPECIES.size() * ELEMS.size())
	var hex := hsl_to_hex(float(el[1]), 0.9, 0.66)
	var head := str(PET_LAP[lap]) if lap < PET_LAP.size() else "%d대 " % (lap + 1)
	return {"id": "g%d_%d" % [gen, i], "gen": gen, "i": i, "kind": str(KINDS[i]), "name": head + str(el[0]) + " " + str(sp[1]),
		"color": hex, "species": str(sp[0]), "elem": str(el[0]),
		"art": {"base": "pet_" + str(sp[0]), "hue": int(el[1]), "color": hex, "aura": str(AURAS[(gen + i) % 5]),
			"acc": str(ACCS[(n * 3 + gen) % 4]), "rich": mini(3, gen / 5), "pet": true, "stars": 0}}


# ---------------------------------------------------------------- 큰 수 표기

## 1.23K, 1.23M, 1.23B, 1.23T, 그다음은 aa, ab, … zz
static func fmt(n: float) -> String:
	if is_nan(n) or is_inf(n):
		return "∞"
	if n < 0.0:
		return "-" + fmt(-n)
	n = floor(n)
	if n < 1e4:
		return str(int(n))
	if n < 1e6:
		return "%.1fK" % (n / 1e3)
	var e := int(floor(log(n) / log(10.0) / 3.0 + 1e-9))
	var u := e - 2   # 0=M 1=B 2=T 3=aa …
	var v := n / pow(10.0, e * 3)
	var unit := "MBT"[u] if u < 3 else char(97 + ((u - 3) / 26) % 26) + char(97 + (u - 3) % 26)
	return "%.2f%s" % [999.99 if v >= 999.995 else v, unit]


# ---------------------------------------------------------------- 그림(SVG)

const OUT := "#1b1430"
const STAR_COL := ["#ffd24a", "#ff8fb8", "#7fd8ff", "#b6ff7a", "#ffffff"]
const RUNES := ["M-3,-10 V10 M-3,-8 L6,-3 M-3,-1 L6,4", "M-4,-10 V10 M-4,-10 L5,-3 L-4,4",
	"M0,-10 V10 M-6,-5 L6,5 M6,-5 L-6,5", "M-5,10 V-10 L5,-2 V10", "M0,-10 L6,0 L0,10 L-6,0Z"]

static var _re: RegEx
static var _tex := {}


## 소수 첫째 자리까지만 남긴 수를 글자로(128 → "128", 12.34 → "12.3").
static func _n(v: float) -> String:
	v = floor(v * 10.0 + 0.5) / 10.0
	if v == 0.0:
		return "0"
	return str(int(v)) if v == floor(v) else "%.1f" % v


static func _map_color(c: String, hue: float, dom: float, is_pet: bool) -> String:
	var lc := c.to_lower()
	if lc == OUT or lc == "#000" or lc == "#000000":
		return c
	var hsl := hex_to_hsl(lc)
	var h := float(hsl[0])
	var s := float(hsl[1])
	var l := float(hsl[2])
	if l > 0.985:
		return hsl_to_hex(hue, 0.6, 0.95) if is_pet else c          # 흰색: 펫은 속성 색이 살짝 돌게
	if s < 0.2:
		return hsl_to_hex(hue, 0.3 if is_pet else 0.26, l)          # 쇠 · 천 같은 무채색: 등급 색을 옅게 입힌다
	return hsl_to_hex(hue + (h - dom), minf(1.0, s * 1.05), l)      # 유채색: 주된 색이 등급 색이 되도록 통째로 돌린다


## 바탕 그림 안의 색을 모두 등급 색 쪽으로 돌린다. dom: 바탕 그림의 주된 색상.
static func recolor(text: String, hue: float, dom: float, is_pet: bool) -> String:
	if text == "":
		return ""
	if _re == null:
		_re = RegEx.new()
		_re.compile("#[0-9a-fA-F]{6}\\b|#[0-9a-fA-F]{3}\\b")
	var out := PackedStringArray()
	var pos := 0
	for mt in _re.search_all(text):
		out.append(text.substr(pos, mt.get_start() - pos))
		out.append(_map_color(mt.get_string(), hue, dom, is_pet))
		pos = mt.get_end()
	out.append(text.substr(pos))
	return "".join(out)


static func _star4(x: float, y: float, r: float, fill: String, sw: int) -> String:
	var d := "M%s,%s L%s,%s L%s,%s L%s,%s L%s,%s L%s,%s L%s,%s L%s,%sZ" % [_n(x), _n(y - r), _n(x + r * 0.28), _n(y - r * 0.28),
		_n(x + r), _n(y), _n(x + r * 0.28), _n(y + r * 0.28), _n(x), _n(y + r), _n(x - r * 0.28), _n(y + r * 0.28),
		_n(x - r), _n(y), _n(x - r * 0.28), _n(y - r * 0.28)]
	if sw <= 0:
		return "<path d=\"" + d + "\" fill=\"" + fill + "\"/>"
	return "<path d=\"" + d + "\" fill=\"" + fill + "\" stroke=\"" + OUT + "\" stroke-width=\"" + str(sw) + "\" stroke-linejoin=\"round\"/>"


static func _star5(x: float, y: float, r: float, fill: String) -> String:
	var d := ""
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var q := r * 0.45 if i % 2 == 1 else r
		d += ("L" if i > 0 else "M") + _n(x + cos(a) * q) + "," + _n(y + sin(a) * q)
	return "<path d=\"" + d + "Z\" fill=\"" + fill + "\" stroke=\"" + OUT + "\" stroke-width=\"4\" stroke-linejoin=\"round\"/>"


static func _around(n: int, off: float, parts: Array) -> String:
	var t := ""
	for i in n:
		t += "<g transform=\"rotate(" + _n(off + i * 360.0 / n) + " 128 128)\">" + str(parts[i % parts.size()]) + "</g>"
	return t


## 뒤에 깔리는 오라
static func _aura(a: Dictionary, id: String) -> String:
	var h := float(a["hue"])
	var c := str(a["color"])
	var lite := hsl_to_hex(h, 0.95, 0.82)
	var deep := hsl_to_hex(h, 0.8, 0.45)
	var rich := int(a.get("rich", 0))
	var s := "<circle cx=\"128\" cy=\"128\" r=\"124\" fill=\"url(#" + id + "g)\"/>"
	match str(a.get("aura", "glow")):
		"flame":
			var p0 := "<path d=\"M128,12 C146,44 150,66 128,84 C106,66 110,44 128,12Z\" fill=\"" + c + "\" opacity=\".8\"/>"
			var p1 := "<path d=\"M128,30 C146,44 150,66 128,84 C106,66 110,44 128,30Z\" fill=\"" + lite + "\" opacity=\".8\"/>"
			s += _around(7 + rich * 2, 12.0, [p0, p1])
		"shard":
			var tail := "\" stroke=\"" + deep + "\" stroke-width=\"3\" stroke-linejoin=\"round\" opacity=\".9\"/>"
			s += _around(6 + rich * 2, 30.0, ["<path d=\"M128,8 L140,62 L128,80 L116,62Z\" fill=\"" + lite + tail,
				"<path d=\"M128,26 L140,62 L128,80 L116,62Z\" fill=\"" + c + tail])
		"bolt":
			var z := "<path d=\"M128,10 L118,44 L134,48 L122,82\" fill=\"none\" stroke=\""
			s += _around(4 + rich, 45.0, [z + c + "\" stroke-width=\"9\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>"
				+ z + "#ffffff\" stroke-width=\"3\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>"])
		"ring":
			var rot := [-28, 28, 90]
			for i in 2 + (1 if rich > 1 else 0):
				s += "<ellipse cx=\"128\" cy=\"128\" rx=\"118\" ry=\"" + str(44 - i * 4) + "\" transform=\"rotate(" + str(rot[i]) \
					+ " 128 128)\" fill=\"none\" stroke=\"" + (lite if i % 2 == 1 else c) + "\" stroke-width=\"6\" opacity=\".85\"/>"
		_:
			s += _around(12 + rich * 4, 0.0, ["<path d=\"M124,14 L128,6 L132,14Z\" fill=\"" + lite + "\" opacity=\".7\"/>",
				"<path d=\"M124,34 L128,6 L132,34Z\" fill=\"" + lite + "\" opacity=\".7\"/>"])
	return s


## 앞에 얹는 장식
static func _orn(orn: String, h: float, c: String, rich: int) -> String:
	var lite := hsl_to_hex(h, 1.0, 0.9)
	var s := ""
	match orn:
		"orb":
			var p := [[34, 60], [224, 84], [206, 214], [48, 200]]
			for i in 3 + (1 if rich > 0 else 0):
				var x := int(p[i][0])
				var y := int(p[i][1])
				s += "<circle cx=\"%d\" cy=\"%d\" r=\"%d\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5\"/>" % [x, y, 12 - i, lite if i % 2 == 1 else c, OUT]
				s += "<circle cx=\"%d\" cy=\"%d\" r=\"3\" fill=\"#ffffff\"/>" % [x - 3, y - 4]
		"rune":
			for i in 5:
				var ang := (200 + i * 35) * PI / 180.0
				s += "<g transform=\"translate(" + _n(128.0 + cos(ang) * 108.0) + " " + _n(128.0 - sin(ang) * 108.0) + ")\">"
				s += "<path d=\"" + str(RUNES[i]) + "\" fill=\"none\" stroke=\"" + OUT + "\" stroke-width=\"9\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"
				s += "<path d=\"" + str(RUNES[i]) + "\" fill=\"none\" stroke=\"" + lite + "\" stroke-width=\"4\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></g>"
		"crest":
			for q: Array in [[36, 40], [220, 40], [128, 238]]:
				var x := int(q[0])
				var y := int(q[1])
				s += "<path d=\"M%d,%d L%d,%d L%d,%d L%d,%dZ\" fill=\"%s\" stroke=\"%s\" stroke-width=\"5\" stroke-linejoin=\"round\"/>" % [
					x, y - 15, x + 12, y, x, y + 15, x - 12, y, c, OUT]
				s += "<path d=\"M%d,%d L%d,%d L%d,%dZ\" fill=\"%s\"/>" % [x, y - 9, x + 6, y, x, y + 4, lite]
		_:
			var p := [[212, 44, 15], [40, 70, 11], [222, 150, 9], [30, 170, 12], [70, 26, 8], [190, 222, 10]]
			for i in 4 + mini(2, rich):
				s += _star4(float(p[i][0]), float(p[i][1]), float(p[i][2]), lite if i % 2 == 1 else "#ffffff", 4)
	return s


## 펫 장식(뒤에 깔리는 것): 날개 · 후광 · 바닥의 원
static func _acc(a: Dictionary) -> String:
	var h := float(a["hue"])
	var c := str(a["color"])
	var lite := hsl_to_hex(h, 1.0, 0.88)
	var deep := hsl_to_hex(h, 0.75, 0.42)
	match str(a.get("acc", "")):
		"wing":
			var s := ""
			for sx in [1, -1]:
				s += "<g transform=\"translate(128 0) scale(" + str(sx) + " 1)\"><path d=\"M40,150 C70,90 110,70 122,76 C118,104 104,132 84,150 C96,150 106,154 110,160 C92,176 66,178 40,150Z\" fill=\"" \
					+ lite + "\" stroke=\"" + OUT + "\" stroke-width=\"7\" stroke-linejoin=\"round\"/><path d=\"M62,140 C80,116 98,100 112,92 M70,156 C82,150 92,150 100,154\" fill=\"none\" stroke=\"" \
					+ c + "\" stroke-width=\"5\" stroke-linecap=\"round\"/></g>"
			return s
		"halo":
			return "<ellipse cx=\"128\" cy=\"26\" rx=\"46\" ry=\"13\" fill=\"none\" stroke=\"" + OUT + "\" stroke-width=\"13\"/><ellipse cx=\"128\" cy=\"26\" rx=\"46\" ry=\"13\" fill=\"none\" stroke=\"" \
				+ lite + "\" stroke-width=\"6\"/>"
		"circle":
			return "<ellipse cx=\"128\" cy=\"226\" rx=\"104\" ry=\"22\" fill=\"" + c + "\" opacity=\".35\"/><ellipse cx=\"128\" cy=\"226\" rx=\"104\" ry=\"22\" fill=\"none\" stroke=\"" \
				+ deep + "\" stroke-width=\"5\"/><ellipse cx=\"128\" cy=\"226\" rx=\"78\" ry=\"14\" fill=\"none\" stroke=\"" + lite + "\" stroke-width=\"3\"/>"
	return ""


## 별 5개가 차면 색이 바뀌어 다시 1개부터(금 → 분홍 → 하늘 → 연두 → 흰색)
static func _stars(n: int) -> String:
	if n <= 0:
		return ""
	var lap := (n - 1) / 5
	var k := (n - 1) % 5 + 1
	var col := str(STAR_COL[mini(lap, STAR_COL.size() - 1)])
	var s := ""
	for i in k:
		s += _star5(128.0 + (i - (k - 1) / 2.0) * 34.0, 232.0, 16.0, col)
	return s


## art: gear() · pet() 이 돌려준 art. 256×256 SVG 글자를 돌려준다(바탕 그림이 없으면 빈 글자).
static func svg(a: Dictionary) -> String:
	var base := str(a.get("base", ""))
	if not ART.BASES.has(base):
		return ""
	var b: Dictionary = ART.BASES[base]
	var id := "e" + base.replace("_", "") + "_"
	var head := "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 256 256\" width=\"256\" height=\"256\">"
	var st := int(a.get("stars", 0))
	if bool(a.get("raw", false)):   # 원래 있던 장비 · 펫: 그림은 그대로, 별만 얹는다
		return head + "<defs>" + str(b["d"]) + "</defs>" + str(b["b"]) + _stars(st) + "</svg>"
	var hue := float(a["hue"])
	var col := str(a["color"])
	var is_pet := bool(a.get("pet", false))
	var grad := "<radialGradient id=\"" + id + "g\" cx=\"50%\" cy=\"50%\" r=\"50%\"><stop offset=\"0\" stop-color=\"" + hsl_to_hex(hue, 1.0, 0.9) \
		+ "\" stop-opacity=\".9\"/><stop offset=\".55\" stop-color=\"" + col + "\" stop-opacity=\".45\"/><stop offset=\"1\" stop-color=\"" + col \
		+ "\" stop-opacity=\"0\"/></radialGradient>"
	var body := recolor(str(b["b"]), hue, float(b["h"]), is_pet)
	var defs := recolor(str(b["d"]), hue, float(b["h"]), is_pet)
	var inner := "<g transform=\"translate(128 128) scale(" + (".86" if is_pet else ".8") + ") translate(-128 -128)\">" + body + "</g>"
	var front := ""
	if is_pet:
		if str(a.get("acc", "")) == "orb":
			front = _orn("orb", hue, col, int(a.get("rich", 0)))
		front += "<circle cx=\"214\" cy=\"212\" r=\"26\" fill=\"" + col + "\" stroke=\"" + OUT + "\" stroke-width=\"7\"/>" + _star4(214.0, 212.0, 15.0, "#ffffff", 0)
	else:
		front = _orn(str(a.get("orn", "sparkle")), hue, col, int(a.get("rich", 0)))
	return head + "<defs>" + defs + grad + "</defs>" + _aura(a, id) + (_acc(a) if is_pet else "") + inner + front + _stars(st) + "</svg>"


## 같은 그림인지 가르는 열쇠
static func art_key(a: Dictionary) -> String:
	if bool(a.get("raw", false)):
		return str(a["base"])
	return "%s/%d/%s/%s/%d" % [a["base"], int(a["hue"]), a.get("aura", ""), a.get("orn", a.get("acc", "")), int(a.get("rich", 0))]


## 그림을 px 크기의 Image 로 만든다(실패하면 null).
static func image(a: Dictionary, px := 96) -> Image:
	var s := svg(a)
	if s == "":
		return null
	var img := Image.new()
	if img.load_svg_from_string(s, px / 256.0) != OK or img.is_empty():
		return null
	return img


## 버튼 · 스프라이트에 바로 쓸 수 있는 그림. 같은 그림은 한 번만 만든다.
static func texture(a: Dictionary, px := 96) -> Texture2D:
	var key := "%s|%d|%d" % [art_key(a), int(a.get("stars", 0)), px]
	if _tex.has(key):
		return _tex[key]
	var img := image(a, px)
	if img == null:
		return null
	if _tex.size() > 300:
		_tex.clear()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## 만들어 둔 그림을 버린다(게임을 닫을 때 부른다 — 안 버리면 끌 때 그림이 남았다고 경고가 뜬다).
static func forget() -> void:
	_tex.clear()
