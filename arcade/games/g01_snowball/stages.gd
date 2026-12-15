extends RefCounted
## 끝없는 스테이지: 방치형의 단계가 몇천까지 이어지고, 열 단계(한 구역)마다 눈사람 무리와 보스가 새로 바뀌게 하는 생성기.
## 단계 번호만 주면 깊이(난이도) · 구역 · 무리의 이름과 색 · 보스 이름이 정해진 규칙으로 나온다. 난수를 쓰지 않아서 언제 불러도
## 같은 결과가 나오고, 저장에는 "몇 단계까지 갔나"만 들어간다.
##
## 1 ~ DEEP_FROM 단계는 예전 그대로다(한 단계 = 22초 + 보스, 눈사람 4종 · 보스 3종).
## 그 뒤로는 한 단계가 WAVE_SECS 초로 짧아지고, ZONE 단계가 한 구역이 되어 구역의 마지막 단계에 보스가 나온다.
## 난이도 공식은 예전 것을 그대로 쓰되, 단계 번호 대신 "깊이"를 넣는다. DEEP_FROM 뒤로는 한 단계에 깊이가 DEEP_RATE 만큼만
## 오르므로(1 / DEEP_RATE 단계 = 예전 한 단계) 같은 장비 · 펫으로 갈 수 있는 단계 번호가 그만큼 멀어진다.
## (웹 게임 쪽 boss-rush 의 stages.js 와 같은 생각이다.)

const DEEP_FROM := 10      # 여기까지는 예전 단계 그대로
const DEEP_RATE := 0.025   # 그 뒤로 한 단계에 오르는 깊이. 0.025 면 40단계 = 예전 한 단계
const ZONE := 10           # 한 구역의 단계 수. 구역마다 눈사람 무리가 바뀌고, 마지막 단계에 보스가 나온다
const WAVE_SECS := 4.4     # DEEP_FROM 뒤의 한 단계 길이(초)
const LORD := 100          # 이 단계마다 보스 대신 군주가 나온다
const LORD_HP := 1.5       # 군주의 체력 배수
const BOSS_PAY := 1.5      # DEEP_FROM 뒤 보스의 코인 · 보석 배수(보스가 예전보다 드물게 나오므로 그만큼 더 준다)
const LORD_PAY := 2.0      # 군주는 거기에 한 번 더

# 무리의 속성: 이름과 몸 색. 13가지
const ELEMENTS := [
	["서리", Color(0.55, 0.85, 1.0)], ["불꽃", Color(1.0, 0.45, 0.15)], ["번개", Color(1.0, 0.9, 0.2)],
	["숲", Color(0.3, 0.75, 0.3)], ["그림자", Color(0.45, 0.3, 0.7)], ["모래", Color(0.85, 0.7, 0.4)],
	["바다", Color(0.15, 0.45, 0.9)], ["장미", Color(1.0, 0.5, 0.7)], ["무쇠", Color(0.45, 0.47, 0.52)],
	["독", Color(0.6, 0.9, 0.2)], ["황금", Color(1.0, 0.8, 0.25)], ["핏빛", Color(0.8, 0.1, 0.15)],
	["달빛", Color(0.8, 0.82, 1.0)],
]
# 무리의 생김새: 몸에 붙는 꾸밈. 7가지(game.gd 의 _deco_form 이 그린다)
const FORMS := ["뿔 달린", "가시 돋친", "왕관 쓴", "고리 두른", "등불 든", "수정 박힌", "날개 단"]
# 무리의 짜임: 이름, 그리고 덩치 · 꼬마 · 모자 눈사람이 나올 확률에 더하는 값. 5가지
const PACKS := [
	["무리", 0.0, 0.0, 0.0], ["꼬마 떼", 0.0, 0.15, 0.0], ["모자 부대", 0.0, 0.0, 0.16],
	["덩치 부대", 0.04, 0.0, 0.0], ["혼성 군단", 0.02, 0.08, 0.08],
]
const BOSS_KINDS := ["대왕 눈사람", "서리 마법사", "눈사태 대장"]
const ROMAN := [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"],
	[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]


static func roman(n: int) -> String:
	var s := ""
	for p: Array in ROMAN:
		while n >= int(p[0]):
			s += str(p[1])
			n -= int(p[0])
	return s


# ---------------------------------------------------------------- 단계 · 깊이 · 구역

## 난이도 공식에 넣는 깊이. DEEP_FROM 까지는 단계 번호 그대로다.
static func depth(s: int) -> float:
	return float(s) if s <= DEEP_FROM else float(DEEP_FROM) + float(s - DEEP_FROM) * DEEP_RATE


## 깊이의 정수 부분. 환생 별 · 보스 번호처럼 예전에 단계 번호를 그대로 쓰던 곳에 넣는다.
static func depth_int(s: int) -> int:
	return int(floor(depth(s) + 0.0001))


static func deep(s: int) -> bool:
	return s > DEEP_FROM


## 몇 번째 구역인가(0부터). 예전 단계(1 ~ DEEP_FROM)는 -1.
static func zone(s: int) -> int:
	@warning_ignore("integer_division")
	return -1 if s <= DEEP_FROM else (s - DEEP_FROM - 1) / ZONE


static func zone_start(z: int) -> int:
	return DEEP_FROM + 1 + z * ZONE


## 화면에 적는 구역 번호. 예전 단계 전체를 1구역으로 친다.
static func zone_no(s: int) -> int:
	return zone(s) + 2


## 그 단계 끝에 보스가 나오는가. 예전 단계는 모두, 그 뒤로는 구역의 마지막 단계만.
static func is_boss(s: int) -> bool:
	return s <= DEEP_FROM or (s - DEEP_FROM) % ZONE == 0


static func is_lord(s: int) -> bool:
	return s > DEEP_FROM and s % LORD == 0


## 한 단계의 길이(초). old 는 예전 단계의 길이.
static func secs(s: int, old: float) -> float:
	return old if s <= DEEP_FROM else WAVE_SECS


## 구역 안에서 얼마나 왔는가(0 ~ 1). 뒤로 갈수록 눈사람이 촘촘히 오는 데 쓴다.
static func zone_frac(s: int, stage_t: float) -> float:
	var i := (s - DEEP_FROM - 1) % ZONE
	return clampf((float(i) + stage_t / WAVE_SECS) / float(ZONE), 0.0, 1.0)


## 쓰러졌을 때 물러나는 단계. 예전에는 한 단계, 이제는 한 구역 앞의 첫 단계.
static func back(s: int) -> int:
	if s <= DEEP_FROM + 1:
		return maxi(1, s - 1)
	var z := zone(s)
	return DEEP_FROM if z == 0 else zone_start(z - 1)


## 다시 켰을 때 이어 하는 단계. 가장 멀리 간 단계에서 한 걸음 물러난 곳.
static func resume(best: int) -> int:
	return back(best)


## 예전 저장의 단계(= 깊이)를 새 단계 번호로 옮긴다.
static func from_old(old: int) -> int:
	return old if old <= DEEP_FROM else DEEP_FROM + roundi(float(old - DEEP_FROM) / DEEP_RATE)


# ---------------------------------------------------------------- 무리와 보스

## 구역의 눈사람 무리. 속성 13 × 생김새 7 × 짜임 5 = 455가지가 겹치지 않고 돈 뒤(4,550단계), 이름 뒤에 II, III … 가 붙는다.
static func theme(z: int) -> Dictionary:
	if z < 0:
		return {}
	var el := (z * 5 + 1) % ELEMENTS.size()
	var form := (z * 3) % FORMS.size()
	var pack := (z * 2) % PACKS.size()
	@warning_ignore("integer_division")
	var lap := z / (ELEMENTS.size() * FORMS.size() * PACKS.size())
	var p: Array = PACKS[pack]
	var name := "%s %s 눈사람 %s" % [ELEMENTS[el][0], FORMS[form], p[0]]
	if lap > 0:
		name += " " + roman(lap + 1)
	return {"z": z, "el": el, "form": form, "pack": pack, "lap": lap, "name": name, "color": ELEMENTS[el][1],
		"brute": float(p[1]), "runt": float(p[2]), "hat": float(p[3])}


## 구역 보스의 종류(0 대왕 눈사람 · 1 서리 마법사 · 2 눈사태 대장). 구역마다 돌아가며 나온다.
static func boss_kind(s: int) -> int:
	return zone(s) % BOSS_KINDS.size()


## 구역 보스의 이름. 속성 13 × 생김새 7 × 종류 3 = 273가지가 겹치지 않고 돈 뒤(2,730단계), 이름 뒤에 II, III … 가 붙는다.
static func boss_name(s: int) -> String:
	var z := zone(s)
	var t := theme(z)
	@warning_ignore("integer_division")
	var lap := z / (ELEMENTS.size() * FORMS.size() * BOSS_KINDS.size())
	var name := "%s %s %s" % [ELEMENTS[int(t["el"])][0], FORMS[int(t["form"])], BOSS_KINDS[boss_kind(s)]]
	if lap > 0:
		name += " " + roman(lap + 1)
	return ("군주 " + name) if is_lord(s) else name
