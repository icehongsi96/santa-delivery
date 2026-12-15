extends "res://common/game.gd"
## 01 눈싸움 대작전
## 끝없이 몰려오는 눈사람 군단을 사탕 울타리 앞에서 막는다.
##  · Space 를 한 번 누르면 눈덩이와 스킬이 자동으로 계속 나간다(시간이 지나도 꺼지지 않는다).
##  · 눈사람을 쓰러뜨려 레벨이 오르면 카드 석 장 가운데 하나를 고른다. 같은 카드를 또 고르면 그 스킬이 세진다.
##  · 단계마다 보스가 온다. 보스는 바닥 표시로 예고한 뒤 공격한다 — 빨간 표시는 옆으로 비키고,
##    노란 표시는 W / ↑ 로 뛰어넘는다. 보스 체력이 절반 아래로 내려가면 더 빠르고 사나워진다.

const FIELD_X := 10.0      # 산타가 움직일 수 있는 좌우 범위
const LINE_Z := 5.5        # 눈사람이 여기 닿으면 하트를 잃는다
const SPAWN_Z := -38.0
const PLAYER_Z := 8.5
const BALL_SPEED := 23.0   # 눈덩이는 낮게 깔려 싸움터 끝까지 날아간다
const BOSS_Z := -12.0      # 보스가 서서 공격하는 자리
const STAGE_SECS := 45.0   # 한 단계에서 보스가 오기까지
const BASE_LIVES := 5
const JUMP_V := 14.7       # 뛰는 힘: 꼭대기 약 3.6, 떠 있는 시간 약 1초
const GRAVITY := 30.0
const SAFE_Y := 1.5        # 이보다 높이 떠 있으면 바닥을 훑는 공격을 넘는다
# ---- 방치형에서 직접 조작. 자동으로 싸우는 것은 그대로 두고 그 위에 얹는다(세기는 여기서 고친다)
const HAND_TAP := 0.4          # 직접 던지기: 쉬지 않고 누르면 자동으로 던지는 눈덩이 피해의 이만큼이 더해진다
const HAND_TAP_CD := 0.3       # 직접 던지기를 다시 쓸 수 있을 때까지(초)
const HAND_FERVOR := 1.5       # 기합: 켜져 있는 동안 모든 피해 배수
const HAND_FERVOR_SECS := 4.0  # 기합이 이어지는 시간
const HAND_FERVOR_CD := 12.0   # 기합을 다시 쓸 수 있을 때까지
const HAND_MOVE_HOLD := 1.5    # A / D 로 움직인 뒤 이만큼은 산타가 제멋대로 움직이지 않는다
const CARD_LOCK := 0.45    # 카드가 뜬 뒤 입력을 받기까지(연타하다 잘못 고르지 않게)
const BAR_W := 620.0       # 보스 체력 막대 너비
const HOT := Color(1.0, 0.25, 0.2)    # 비켜야 하는 공격 표시
const WARM := Color(1.0, 0.72, 0.2)   # 뛰어넘어야 하는 공격 표시
const LANES := [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0]   # 보스가 눈덩이를 굴리는 줄

# 카드로 얻는 스킬. max 는 가장 높은 레벨.
const ORDER := ["rapid", "multi", "big", "pierce", "icicle", "frost", "star", "bomb", "bolt", "deer",
	"cocoa", "shield", "boots"]
const SKILLS := {
	"rapid": {"name": "빠른 손", "max": 5, "color": Color(0.55, 0.85, 1.0),
		"desc": "눈덩이를 더 빨리 던집니다."},
	"multi": {"name": "여러 갈래", "max": 4, "color": Color(1.0, 0.84, 0.3),
		"desc": "한 번에 던지는 눈덩이가\n늘어납니다."},
	"big": {"name": "큰 눈덩이", "max": 5, "color": Color(0.92, 0.96, 1.0),
		"desc": "눈덩이가 커지고 더 아프게\n맞습니다. 맞은 눈사람은\n뒤로 밀려납니다."},
	"pierce": {"name": "꿰뚫는 눈덩이", "max": 3, "color": Color(0.65, 1.0, 0.88),
		"desc": "눈덩이가 눈사람을 뚫고\n뒤의 눈사람까지 맞힙니다."},
	"icicle": {"name": "고드름 비", "max": 5, "color": Color(0.5, 0.8, 1.0),
		"desc": "울타리에 가까이 온 눈사람\n머리 위로 고드름이\n떨어집니다."},
	"frost": {"name": "눈보라", "max": 5, "color": Color(0.75, 0.92, 1.0),
		"desc": "찬바람이 불어 눈사람을\n모두 얼립니다. 보스는\n얼지 않고 굼떠집니다."},
	"star": {"name": "길잡이 별", "max": 5, "color": Color(1.0, 0.9, 0.4),
		"desc": "스스로 눈사람을 찾아가는\n별을 쏩니다.\n보스를 먼저 노립니다."},
	"bomb": {"name": "선물 폭탄", "max": 5, "color": Color(1.0, 0.5, 0.42),
		"desc": "눈사람이 가장 많이 몰린\n곳에 터지는 선물을\n던집니다."},
	"bolt": {"name": "종소리 번개", "max": 5, "color": Color(1.0, 1.0, 0.6),
		"desc": "번개가 눈사람에서\n눈사람으로 옮겨 붙습니다."},
	"deer": {"name": "루돌프 돌진", "max": 5, "color": Color(1.0, 0.6, 0.35),
		"desc": "루돌프가 눈사람이 많은\n줄을 끝까지 달리며\n들이받습니다."},
	"cocoa": {"name": "따뜻한 코코아", "max": 3, "color": Color(1.0, 0.6, 0.7),
		"desc": "따뜻한 김에 눈사람이\n녹아 걸음이 느려집니다."},
	"shield": {"name": "얼음 방패", "max": 3, "color": Color(0.6, 0.85, 1.0),
		"desc": "방어선에 닿은 눈사람을\n한 번 막아 줍니다. 깨지면\n잠시 뒤 다시 생깁니다."},
	"boots": {"name": "날쌘 장화", "max": 3, "color": Color(0.6, 1.0, 0.62),
		"desc": "산타가 더 빨리 움직입니다."},
}
const MODS := ["rapid", "multi", "big", "pierce"]                      # 처음부터 가진 눈덩이를 고치는 카드
const TIMED := ["icicle", "frost", "star", "bomb", "bolt", "deer"]     # 스스로 때맞춰 나가는 스킬
# 스킬을 모두 끝까지 키운 뒤에 나오는 카드
const FILLERS := {
	"power": {"name": "단련", "color": Color(1.0, 0.84, 0.3), "desc": "모든 공격이 10% 세집니다.\n몇 번이든 고를 수 있어요."},
	"sip": {"name": "코코아 한 모금", "color": Color(1.0, 0.6, 0.7), "desc": "하트를 2칸 채웁니다."},
	"bonus": {"name": "선물 보따리", "color": Color(0.6, 1.0, 0.62), "desc": "점수를 얻습니다."},
}
# 보스 공격을 처음 볼 때 왼쪽 아래에 뜨는 귀띔
const TIPS := {
	"lob": "빨간 원에 눈덩이가 떨어집니다. 원 밖으로 비키세요!",
	"strike": "고드름이 산타를 따라 떨어집니다. 멈추지 말고 움직이세요!",
	"boulder": "눈덩이가 굴러옵니다. 빈 줄로 비키거나 W / ↑ 로 뛰어넘으세요!",
	"wave": "바닥을 훑는 노란 충격파! W / ↑ 로 뛰어넘으세요.",
	"sweep": "옆에서 노란 빛기둥이 다가옵니다. W / ↑ 로 뛰어넘으세요!",
	"charge": "돌진합니다! 빨간 길에서 비키세요. 멈춰 선 보스는 더 아프게 맞습니다.",
}
# 끝까지 키운 스킬이 진화한 모습: [이름, 설명, 카드에 적는 효과]
const EVO := {
	"rapid": ["번개 손", "눈덩이가 쉴 새 없이\n쏟아져 나갑니다.", "던지는 간격 -25%"],
	"multi": ["눈보라 탄막", "부채꼴로 퍼지는 눈덩이가\n두 개 더 늘어납니다.", "눈덩이 +2개"],
	"big": ["거대 눈덩이", "눈덩이가 바위만 해지고\n훨씬 아프게 맞습니다.", "눈덩이 피해 +50%"],
	"pierce": ["끝없는 관통", "눈덩이가 멈추지 않고\n줄 끝까지 뚫고 갑니다.", "모두 관통"],
	"icicle": ["고드름 폭풍", "고드름이 두 배로\n쏟아집니다.", "고드름 2배 · 피해 +50%"],
	"frost": ["절대 영도", "더 오래 얼리고,\n얼리면서 크게 다치게 합니다.", "얼림 +1초 · 피해 3배"],
	"star": ["혜성 무리", "별이 두 개 더 날아가고\n더 세게 부딪칩니다.", "별 +2개 · 피해 +50%"],
	"bomb": ["선물 대폭발", "더 크게, 더 세게\n터집니다.", "범위 +35% · 피해 +50%"],
	"bolt": ["천둥 종", "번개가 네 명 더\n옮겨 붙습니다.", "감전 +4명 · 피해 +50%"],
	"deer": ["썰매 돌격", "루돌프가 더 자주,\n더 세게 달립니다.", "간격 -30% · 피해 +50%"],
	"cocoa": ["끓는 코코아", "눈사람이 흐물흐물해져\n훨씬 더 느려집니다.", "눈사람 걸음 -5% 더"],
	"shield": ["수정 방패", "깨진 방패가 훨씬 빨리\n다시 생깁니다.", "다시 생기는 시간 -40%"],
	"boots": ["바람 장화", "바람처럼 빠르게\n움직입니다.", "이동 속도 +25%"],
}
const Meta := preload("res://games/g01_snowball/meta.gd")
const Shop := preload("res://games/g01_snowball/shop.gd")
const Stages := preload("res://games/g01_snowball/stages.gd")
const HUB_START_Z := -5.0   # 대기 마을에서 산타가 처음 서는 자리(출격 썰매 바로 앞)
const BOSS_WALK := 0.4      # 보스가 방어선으로 걸어오는 빠르기(멈춘 자리에서 약 45초)
const WALL_GROWTH := 1.35   # 4단계부터 단계마다 체력이 이만큼씩 더 곱해진다(1.0 이면 벽 없음)
const IDLE_STAGE_SECS := 22.0   # 방치형에서는 보스가 더 빨리 온다
const BOSS_NAMES := ["대왕 눈사람", "서리 마법사", "눈사태 대장"]
const BOSS_MOVES := [["aim", "roll", "summon"], ["ice", "slam", "aim"], ["charge", "sweep", "roll", "slam"]]
const ALL_MOVES := ["aim", "roll", "summon", "ice", "slam", "charge", "sweep"]
const ROMAN := ["", " II", " III", " IV", " V", " VI", " VII"]
# 자동 플레이가 카드를 고르는 순서(앞에 있을수록 먼저)
const BOT_WANT := ["multi", "rapid", "big", "icicle", "star", "pierce", "bomb", "bolt", "deer", "frost",
	"shield", "cocoa", "boots", "power", "sip", "bonus"]


class Foe:
	var node: Node3D
	var crest: Node3D        # 머리 위 꾸밈(모자가 날아가면 같이 내려앉는다)
	var body: Node3D
	var kind := "plain"      # plain · hat · runt · brute · boss
	var hp := 10.0
	var hp_max := 10.0
	var speed := 3.5
	var pts := 10
	var xp := 1
	var r := 1.6             # 맞는 범위(반지름)
	var size := 3.0          # 모델 배율
	var wob := 0.0
	var frozen := 0.0        # 얼어서 멈춘 시간
	var slow := 0.0          # 굼뜬 시간
	var kb := 0.0            # 뒤로 밀리는 빠르기
	var dead := false
	var hatted := false
	var iced := false
	var tint: Material       # 평소에 덧씌우는 색(없으면 null)
	var meshes: Array[MeshInstance3D] = []


class Ball:
	var node: MeshInstance3D
	var vel := Vector3.ZERO
	var dmg := 10.0
	var r := 0.42
	var knock := 6.0
	var pierce := 0
	var hand := false            # 직접 던진 눈덩이
	var seen: Array[Foe] = []    # 뚫고 지나간 눈사람(두 번 맞지 않게)


class Star:
	var node: MeshInstance3D
	var vel := Vector3.ZERO
	var target: Foe
	var dmg := 15.0
	var life := 3.0


## 산타의 스킬이 만든, 잠시 뒤에 닿는 것들(고드름 · 선물 폭탄 · 루돌프 · 눈보라).
class Shot:
	var kind := ""
	var node: Node3D
	var t := 0.0
	var dur := 0.5
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var dmg := 0.0
	var radius := 0.0
	var seen: Array[Foe] = []


## 보스의 공격. 예고(warn) 시간 동안 바닥에 표시를 보여 준 뒤 닥친다.
class Hazard:
	var kind := ""           # lob · strike · boulder · wave · sweep · charge
	var node: Node3D         # 날아오거나 굴러오는 것
	var mark: Node3D         # 바닥 표시
	var fill: Node3D         # 예고 시간에 맞춰 차오르는 표시
	var from := Vector3.ZERO
	var x := 0.0
	var z := 0.0
	var r := 1.8
	var t := 0.0
	var warn := 0.9
	var dir := 1.0
	var speed := 0.0
	var hit := false         # 산타를 이미 맞혔는지
	var done := false
	var seen := true         # 자동 플레이가 알아챘는지


# ---- 산타
var player: Node3D
var dome: MeshInstance3D
var px := 0.0
var py := 0.0
var pvx := 0.0
var pvy := 0.0
var on_ground := true
var moving := false
var jump_buf := 0.0
var hurt_t := 0.0
var lives := BASE_LIVES
var max_lives := BASE_LIVES
var shield_up := false
var shield_t := 0.0
var throw_tw: Tween
# ---- 공격과 성장
var fire_on := false       # Space 를 누른 뒤로는 계속 켜져 있다
var cool := 0.0
var power := 1.0           # 모든 공격에 곱하는 값("단련" 카드)
var skill := {}            # 스킬 이름 → 레벨
var evo := {}              # 스킬 이름 → 진화 단계(0 이면 아직)
var card_power := 0.0      # "단련" 카드로 얻은 몫
var xp_frac := 0.0
# ---- 판이 끝나도 남는 것(코인 · 보석 · 강화 · 펫 · 장비 …)과 방치형 모드
var meta: Meta
var shop: Control
var shop_layer: CanvasLayer
var wallet: Label
var idle := false          # 방치형 RPG 버전: 산타가 알아서 싸우고, 쓰러져도 끝나지 않는다
var cards_bought := 0
var squad: Array[Node3D] = []
var pet_t := 0.0
var regen_t := 0.0
var save_t := 0.0
var skin_mat: StandardMaterial3D
var retreats := 0
var retreat_due := false
var auto_up_t := 0.5
var idle_earn := 0.0       # 방치형: 지난 1분 동안 번 코인(자리 비움 보상 속도를 재는 데 쓴다)
var idle_pass := 0.0       # 방치형: 지난 1분 동안 번 시즌 패스 경험치
var idle_rate_t := 0.0
var hub_root: Node3D          # 대기 마을(제목 화면에서 걸어 다니는 곳)
var hub_spots: Array[Dictionary] = []   # {pos, name, tab, label}
var hub_z := HUB_START_Z
var hub_near := -1
var hub_boxed := true
var hub_walk := false
var run_coins := 0.0
var gift_pet_t := 0.0
var timers := {}           # 스킬 이름 → 다시 나가기까지 남은 시간
var level := 1
var xp := 0
var stage := 1
var stage_t := 0.0
var play_t := 0.0          # 실제로 싸운 시간(카드 고르는 동안은 멈춘다)
var warned := false
var kills := 0
var bosses_down := 0
var lost := {"breach": 0, "hit": 0}   # 하트를 잃은 까닭
# ---- 끝없는 스테이지(방치형)
var theme := {}            # 지금 구역의 눈사람 무리(예전 단계에서는 비어 있다)
var theme_mats := {}       # 속성마다 한 번만 만드는 재질
var m_spike: CylinderMesh
# ---- 직접 조작(방치형)
var hand_cd := 0.0         # 직접 던지기를 다시 쓸 때까지
var fervor_t := 0.0        # 기합이 남은 시간
var fervor_cd := 0.0       # 기합을 다시 쓸 때까지
var hand_hold := 0.0       # 손으로 움직이는 중(남은 시간)
var hand_axis := 0.0       # 검증용: 키 대신 좌우 입력을 넣는다
var hand_taps := 0
var hand_mat: StandardMaterial3D
var hand_pill: PanelContainer
var hand_text: Label
var dmg_sum := 0.0         # 준 피해의 합(자동과 직접 조작을 견줄 때 쓴다)
var dmg_hand := 0.0        # 그 가운데 직접 조작으로 더해진 몫(직접 던진 눈덩이 + 기합이 얹은 만큼)
var hit_by_hand := false   # 지금 들어가는 피해가 직접 던진 눈덩이의 것인지
var spawn_t := 1.0
var rush_t := 8.0
var gift_t := 24.0
var pop_last := 0.0
var foes: Array[Foe] = []
var balls: Array[Ball] = []
var stars: Array[Star] = []
var shots: Array[Shot] = []
var hazards: Array[Hazard] = []
var gifts: Array[Dictionary] = []   # {node, vx}
# ---- 카드
var choosing := false
var pending: Array[String] = []     # 아직 고르지 않은 카드("level" · "boss")
var card_keys: Array[String] = []
var card_why := ""
var card_wait := 0.0
var card_delay := 0.0
var sel := 1
# ---- 보스
var boss: Foe
var boss_no := 0
var boss_kind := 0
var boss_cycle := 0
var boss_title := ""
var boss_state := ""       # enter · idle · act · leap · charge · groggy · back
var boss_t := 0.0
var boss_rage := false
var boss_acts: Array = []  # 예약한 동작 [[남은 시간, 이름], ...]
var boss_bag: Array = []   # 아직 쓰지 않은 공격(다 쓰면 다시 섞어 채운다)
var boss_last := ""
var boss_goal := 0.0
var boss_goal_t := 0.0
var boss_flash := 0.0
var boss_tint: StandardMaterial3D
var boss_base_tint := Color(1, 1, 1, 0)
var boss_trail_k := 1.0
var leaps_left := 0
var leap_hit := false
var charge_warn := 1.1
var charge_haz: Hazard
var sweep_dir := 1.0
var tipped := {}
# ---- 화면 글자
var xp_bar: Control
var xp_fill: ColorRect
var chips: VBoxContainer
var prompt: PanelContainer
var boss_ui: Panel
var boss_name: Label
var boss_fill: ColorRect
var boss_trail: ColorRect
var card_layer: CanvasLayer
var card_col: VBoxContainer
var card_title: Label
var card_foot: Label
var card_panels: Array[PanelContainer] = []
var card_tags: Array[Label] = []
var card_nums: Array[Label] = []
var card_names: Array[Label] = []
var card_pips: Array[Label] = []
var card_descs: Array[Label] = []
var card_nows: Array[Label] = []
var card_nexts: Array[Label] = []
var card_colors: Array[Color] = [Color(1, 1, 1), Color(1, 1, 1), Color(1, 1, 1)]
# ---- 여러 번 쓰는 모양과 재질
var m_ball: SphereMesh
var m_halo: QuadMesh
var m_star: SphereMesh
var m_icicle: CylinderMesh
var m_bolt: BoxMesh
var m_disc: CylinderMesh
var m_edge: TorusMesh
var m_box: BoxMesh
var m_lump: SphereMesh
var ball_mat: StandardMaterial3D
var halo_mat: StandardMaterial3D
var red_halo_mat: StandardMaterial3D
var gold_halo_mat: StandardMaterial3D
var star_mat: StandardMaterial3D
var icicle_mat: StandardMaterial3D
var bolt_mat: StandardMaterial3D
var danger_mat: StandardMaterial3D
var edge_mat: StandardMaterial3D
var jump_mat: StandardMaterial3D
var wave_mat: StandardMaterial3D
var lump_mat: StandardMaterial3D
var ice_mat: StandardMaterial3D
var brute_mat: StandardMaterial3D
var dome_mat: StandardMaterial3D
var frost_mat: StandardMaterial3D
var bits := {}
var snd_last := {}
# ---- 자동 플레이가 대신 누르는 입력
var bot_x := 0.0
var bot_jump := false
var bot_wait := 0.0
var bot_skill := 0.75      # 보스의 공격을 알아챌 확률(1 이면 빠짐없이 피한다)


## 게임을 닫을 때 만들어 둔 장비 · 펫 그림을 버린다.
func _exit_tree() -> void:
	super._exit_tree()
	if meta != null:
		meta.Endless.forget()


func _setup() -> void:
	how = "A / D   좌우 이동          W / ↑   점프\nSpace   한 번 누르면 눈덩이가 자동으로 계속 나갑니다\n\n눈사람을 쓰러뜨려 레벨이 오르면 카드를 고릅니다.\n같은 카드를 또 고르면 그 스킬이 점점 세져요.\n단계마다 보스가 옵니다. 빨간 표시는 비키고, 노란 표시는 뛰어넘으세요!"
	make_world("night")
	make_ground()
	make_snow(1100, Vector3(30.0, 1.0, 40.0), Vector3(0.0, 18.0, -14.0))
	make_cam(Vector3(0.0, 9.5, 21.0), Vector3(0.0, 1.0, -8.0), 52.0)
	_make_shared()

	# 지켜야 할 울타리: 사탕 지팡이 줄과 양 끝 등불
	for i in 9:
		model(self, "candy-cane-red", Vector3(-10.0 + i * 2.5, 0.0, LINE_Z), 0.0, 4.6)
	for sgn: float in [-1.0, 1.0]:
		model(self, "lantern", Vector3(sgn * 11.6, 0.0, LINE_Z), 0.0, 2.0)
		glow(self, Vector3(sgn * 11.6, 2.9, LINE_Z), 2.6, Color(1.0, 0.7, 0.35, 0.6))
		omni(self, Vector3(sgn * 11.6, 3.2, LINE_Z), Color(1.0, 0.72, 0.4), 2.5, 9.0)
	# 양옆 오두막과 숲
	for sgn: float in [-1.0, 1.0]:
		for z: float in [-3.0, -21.0]:
			var h := house(self, Vector3(sgn * (17.5 + absf(z) * 0.12), 0.0, z))
			h.rotation.y = -sgn * PI * 0.5
	for i in 80:
		var sgn := -1.0 if i % 2 == 0 else 1.0
		tree(self, Vector3(sgn * randf_range(25.0, 80.0), 0.0, randf_range(-95.0, 22.0)), randf_range(1.0, 1.8))
	for i in 40:
		tree(self, Vector3(randf_range(-26.0, 26.0), 0.0, randf_range(-100.0, -54.0)), randf_range(1.1, 1.9))
	for i in 6:
		model(self, "snow-pile", Vector3(randf_range(-9.0, 9.0), 0.0, randf_range(-40.0, 0.0)), randf() * 360.0, 2.2)

	for k: String in ORDER:
		skill[k] = 0
		timers[k] = 0.0
	# 제목 화면에서는 안내 상자에 가리지 않게 왼쪽에 서 있다가, 시작하면 가운데로 온다
	px = 0.0
	player = santa(self, Vector3(px, 0.0, HUB_START_Z), 180.0, 1.25)
	dome = _mi(m_lump, dome_mat, Vector3.ZERO)
	dome.scale = Vector3(2.3, 2.3, 2.3)
	dome.visible = false
	meta = Meta.new(null if backdrop else shell, id)
	idle = str(meta.d["mode"]) == "idle" and not backdrop
	how = _how_text()
	_apply_skin()
	_apply_pet()
	if not backdrop:
		_build_ui()
		_build_hub()


func _begin() -> void:
	create_tween().tween_property(self, "px", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	lbl_center.add_theme_color_override("font_color", RED)
	max_lives = 1
	lives = 1
	if shop.visible:
		shop.close()
	if hub_root != null:
		hub_root.visible = false
	py = 0.0
	pvy = 0.0
	on_ground = true
	player.rotation.y = PI
	_repower()
	_apply_speed()
	if idle:
		_begin_idle()
	else:
		for i in meta.up("start"):
			pending.append("start")
		banner("1단계", ICE, 1.8)
		_start_fire()
	_refresh_chips()
	_update_hud()


func _tick(delta: float) -> void:
	if choosing:
		# 카드를 고르는 동안은 싸움이 멈춘다
		card_wait = maxf(card_wait - delta, 0.0)
		card_foot.modulate.a = 0.35 if card_wait > 0.0 else 1.0
		return
	if shop.visible and not idle and not auto:
		return   # 작업실을 여는 동안에도 싸움이 멈춘다(방치형은 계속 싸운다)
	if retreat_due:
		_idle_retreat()
	if idle and not auto:
		_auto_play(delta)
	play_t += delta
	hand_cd = maxf(hand_cd - delta, 0.0)
	fervor_t = maxf(fervor_t - delta, 0.0)
	fervor_cd = maxf(fervor_cd - delta, 0.0)
	_tick_meta(delta)
	_move_player(delta)
	_tick_skills(delta)
	_tick_spawns(delta)
	_move_balls(delta)
	_move_stars(delta)
	_move_shots(delta)
	_move_foes(delta)
	if phase != Phase.PLAYING:
		return
	if boss != null:
		_boss_tick(delta)
	_move_hazards(delta)
	if phase != Phase.PLAYING:
		return
	_move_gifts(delta)
	for i in range(foes.size() - 1, -1, -1):
		if foes[i].dead:
			foes.remove_at(i)
	# 레벨이 올랐거나 보스를 잡았으면 잠깐 숨을 돌린 뒤 카드를 띄운다
	card_delay = maxf(card_delay - delta, 0.0)
	if not pending.is_empty() and card_delay <= 0.0:
		if idle:
			pending.pop_front()
			_auto_card()
			_refresh_chips()
		else:
			_open_cards(str(pending.pop_front()))
	_update_hud()


func _idle(delta: float) -> void:
	if backdrop:
		return
	var playing := phase == Phase.PLAYING
	xp_bar.visible = playing
	chips.visible = playing
	prompt.visible = playing and not fire_on and not choosing
	prompt.modulate.a = 0.86 + 0.14 * sin(clock * 5.0)
	hand_pill.visible = playing and idle and not choosing
	boss_ui.visible = playing and boss != null
	if card_layer.visible and not playing:
		card_layer.visible = false
	# 예고 표시는 다 같이 깜빡인다
	danger_mat.albedo_color.a = 0.32 + 0.12 * sin(clock * 12.0)
	jump_mat.albedo_color.a = 0.26 + 0.1 * sin(clock * 12.0)
	dome.visible = shield_up and playing
	dome.position = Vector3(px, py + 1.8, PLAYER_Z)
	var in_hub := phase == Phase.TITLE and hub_root != null
	if in_hub:
		_hub_tick(delta)
	var pz := hub_z if in_hub else PLAYER_Z
	for i in squad.size():
		# 왼쪽 · 오른쪽 번갈아, 바깥으로 한 칸씩
		var off := (2.1 + 1.7 * (i / 2)) * (-1.0 if i % 2 == 0 else 1.0)
		var to := Vector3(clampf(px + off, -FIELD_X - 3.0, FIELD_X + 3.0), py * 0.6 + absf(sin(clock * 4.0 + i)) * 0.25, pz + 0.5 + 0.4 * (i / 2))
		squad[i].position = squad[i].position.lerp(to, minf(delta * 6.0, 1.0))
	wallet.text = "%s      %sB 작업실%s" % [("코인 무료   ·   보석 %d" % meta.gems()) if meta.FREE_TEST else "코인 %d   ·   보석 %d" % [meta.coins(), meta.gems()],
		("F 빠르기 ×%d      " % meta.speed_now()) if (meta.speed_max() > 1 and phase == Phase.PLAYING) else "", "  ●" if meta.pass_waiting() > 0 else ""]
	wallet.visible = not choosing
	if boss != null:
		var ratio := clampf(boss.hp / boss.hp_max, 0.0, 1.0)
		boss_trail_k = maxf(move_toward(boss_trail_k, ratio, delta * 0.35), ratio)
		boss_fill.size.x = BAR_W * ratio
		boss_trail.size.x = BAR_W * boss_trail_k
		boss_fill.color = Color(1.0, 0.2, 0.25) if boss_rage else Color(0.95, 0.4, 0.35)
		# 맞으면 하얗게 번쩍, 화나면 붉게 달아오른다
		var tint := boss_base_tint
		if boss_rage:
			tint = tint.lerp(Color(1.0, 0.15, 0.1, 0.42), 0.55 + 0.25 * sin(clock * 8.0))
		if boss_state == "groggy":
			tint = tint.lerp(Color(1.0, 0.85, 0.3, 0.45), 0.6)
		boss_tint.albedo_color = tint.lerp(Color(1, 1, 1, 0.8), clampf(boss_flash * 8.0, 0.0, 1.0))


func _input_game(event: InputEvent) -> void:
	if idle:
		_input_hand(event)   # 방치형에서는 산타가 알아서 싸우고, 직접 누르면 거들 수 있다
		return
	if event is InputEventMouseButton:
		# 카드는 카드가 직접 클릭을 받는다. 그 밖의 클릭은 Space 와 같다.
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode
	if choosing:
		match key:
			KEY_1, KEY_KP_1:
				_pick(0)
			KEY_2, KEY_KP_2:
				_pick(1)
			KEY_3, KEY_KP_3:
				_pick(2)
			KEY_LEFT, KEY_A:
				sel = maxi(sel - 1, 0)
				_paint_cards()
				sfx("click")
			KEY_RIGHT, KEY_D:
				sel = mini(sel + 1, card_keys.size() - 1)
				_paint_cards()
				sfx("click")
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				_pick(sel)
		return
	if key == KEY_SPACE:
		jump_buf = 0.15



func set_paused(on: bool) -> void:
	super.set_paused(on)
	if not on:
		_apply_speed()
	if card_layer != null:
		# 일시정지 상자와 겹치지 않게 카드를 잠깐 치운다
		card_layer.visible = choosing and not on
		if not on and choosing:
			card_wait = maxf(card_wait, 0.3)


# ================================================================ 산타

func _move_player(delta: float) -> void:
	var ax := bot_x if (auto or idle) else axis_x()
	if idle:
		# 방치형에서도 A / D 를 누르면 그동안은 손으로 움직인다
		var hx := clampf((0.0 if auto else axis_x()) + hand_axis, -1.0, 1.0)
		if hx != 0.0:
			hand_hold = HAND_MOVE_HOLD
		if hand_hold > 0.0:
			hand_hold -= delta
			ax = hx
	var top := 13.0 * (1.0 + 0.15 * _lv("boots") + (0.0 if _ev("boots") == 0 else 0.2 + 0.05 * mini(_ev("boots"), 6))) * meta.speed()
	pvx = lerpf(pvx, ax * top, minf(delta * 12.0, 1.0))
	px = clampf(px + pvx * delta, -FIELD_X, FIELD_X)
	# 점프
	jump_buf = maxf(jump_buf - delta, 0.0)
	if false:
		bot_jump = false
		jump_buf = 0.1
	if on_ground and jump_buf > 0.0:
		on_ground = false
		jump_buf = 0.0
		pvy = JUMP_V
		_snd("jump", 1.0, -6.0)
		play_anim(player, "Jump", "Idle")
	if not on_ground:
		py += pvy * delta
		pvy -= GRAVITY * delta
		if py <= 0.0:
			py = 0.0
			on_ground = true
			_puff(Vector3(px, 0.2, PLAYER_Z), WHITE, 8, 3.0)
			moving = not (absf(pvx) > 2.0)   # 아래에서 걷기·서기 동작을 다시 고른다
	player.position = Vector3(px, py, PLAYER_Z)
	player.rotation.z = lerpf(player.rotation.z, pvx * 0.012, minf(delta * 10.0, 1.0))
	var now_moving := absf(pvx) > 2.0
	if on_ground and now_moving != moving:
		moving = now_moving
		play_anim(player, "Walk" if moving else "Idle", "", 1.6)
	# 맞은 뒤 잠깐은 깜빡이며 다시 맞지 않는다
	hurt_t = maxf(hurt_t - delta, 0.0)
	player.visible = hurt_t <= 0.0 or fmod(hurt_t, 0.16) < 0.08


func _start_fire() -> void:
	if fire_on:
		return
	fire_on = true
	cool = 0.0
	sfx("power", 1.3, -5.0)
	if not idle:   # 방치형은 산타가 알아서 움직이므로, 방금 띄운 방치형 안내를 덮지 않는다
		hint("A / D 로 움직여 눈사람 앞에 서세요. 눈덩이는 싸움터 끝까지 날아갑니다.", 5.0)


## 보스의 공격에 맞았다.
func _hit_santa() -> void:
	if hurt_t > 0.0:
		return
	hurt_t = 1.3
	_lose_life("hit")


func _lose_life(why: String) -> void:
	if why == "breach" and randf() < meta.block():
		popup(Vector3(px, py + 5.0, PLAYER_Z), "막았다!", GOLD, 72)
		_snd("click", 1.2, -2.0)
		return
	if why == "breach" and shield_up:
		shield_up = false
		shield_t = _shield_secs(_lv("shield"))
		_puff(Vector3(px, py + 2.0, PLAYER_Z), ICE, 26, 8.0)
		_snd("crack", 1.0, 0.0)
		popup(Vector3(px, py + 5.0, PLAYER_Z), "방패가 막았다!", ICE, 72)
		return
	lives = 0   # 하트는 없다. 방어선에 닿으면 그대로 끝난다.
	lost[why] = int(lost[why]) + 1
	shake(0.6)
	flash()
	sfx("bad")
	if lives <= 0 and idle:
		# 방치형에서는 끝나지 않는다. 한 단계 물러나 다시 싸운다(정리는 다음 프레임에).
		lives = 1
		retreat_due = true
		return
	if lives <= 0:
		Engine.time_scale = 1.0
		meta.save()
		var secs := int(play_t)
		@warning_ignore("integer_division")
		var mins := secs / 60
		finish(["버틴 시간  %d분 %02d초" % [mins, secs % 60], "쓰러뜨린 눈사람  %d" % kills,
			"물리친 보스  %d" % bosses_down, "레벨 %d   ·   %d단계" % [level, stage],
			"번 코인  %d      Space 를 누르면 대기 마을로 돌아갑니다" % int(run_coins)],
			"눈사람이 방어선을 넘었어요!")
		# finish() 가 최고 점수를 올린 뒤라, 새 등급에 올랐으면 여기서 보상을 준다
		var up_rank: Array = meta.rank_claim(maxi(best_score(), score))
		if int(up_rank[2]) >= 0:
			hint("등급 상승!  %s  —  코인 %d · 보석 %d 을(를) 받았습니다." % [meta.RANKS[int(up_rank[2])]["name"], up_rank[0], up_rank[1]], 12.0)


# ================================================================ 스킬 수치

func _lv(k: String) -> int:
	return int(skill.get(k, 0))


## 진화 단계와, 진화한 스킬의 피해 배율(첫 진화 +50%, 그 뒤로 한 번에 +12%).
func _ev(k: String) -> int:
	return int(evo.get(k, 0))


func _em(k: String) -> float:
	var e := _ev(k)
	return 1.0 if e == 0 else 1.5 + 0.12 * (e - 1)


func _frost_dmg(lv: int) -> float:
	return 5.0 * lv * power * (1.0 if _ev("frost") == 0 else 2.0 * _em("frost"))


func _ball_gap(lv: int) -> float:
	var gap := 0.4 * pow(0.85, lv)
	if _ev("rapid") > 0:
		gap *= 0.75 * pow(0.97, _ev("rapid") - 1)
	return maxf(gap / meta.boost_mult("rate"), 0.04)


func _ball_dmg(lv: int) -> float:
	return 10.0 * (1.0 + 0.4 * lv) * power * _em("big") * (1.0 + 0.06 * maxi(_ev("pierce") - 1, 0)) \
		* (1.0 + 0.04 * maxi(_ev("multi") - 1, 0))


func _icicle_dmg(lv: int) -> float:
	return (22.0 + 8.0 * lv) * power * _em("icicle")


func _frost_secs(lv: int) -> float:
	return 1.0 + 0.4 * lv + (0.0 if _ev("frost") == 0 else 0.8 + 0.2 * _ev("frost"))


func _star_dmg(lv: int) -> float:
	return (12.0 + 3.0 * lv) * power * _em("star")


func _bomb_dmg(lv: int) -> float:
	return (28.0 + 12.0 * lv) * power * _em("bomb")


func _bomb_gap(lv: int) -> float:
	return 3.2 - 0.2 * lv


func _bolt_dmg(lv: int) -> float:
	return (16.0 + 5.0 * lv) * power * _em("bolt")


func _deer_dmg(lv: int) -> float:
	return (30.0 + 14.0 * lv) * power * _em("deer")


func _deer_gap(lv: int) -> float:
	return (7.0 - 0.5 * lv) * (0.7 if _ev("deer") > 0 else 1.0)


func _shield_secs(lv: int) -> float:
	return (24.0 - 4.0 * lv) * (1.0 if _ev("shield") == 0 else maxf(0.3, 0.65 - 0.05 * _ev("shield")))


## 스킬이 다시 나가기까지 걸리는 시간.
func _gap(k: String) -> float:
	match k:
		"icicle":
			return 3.0
		"frost":
			return 8.0
		"star":
			return 1.5
		"bomb":
			return _bomb_gap(_lv(k))
		"bolt":
			return 2.4
		"deer":
			return _deer_gap(_lv(k))
	return 1.0


## 카드에 적는 한 줄: 그 레벨에서 스킬이 어떤지. 아직 없는 스킬은 빈 글자.
func _stat(k: String, lv: int) -> String:
	match k:
		"rapid":
			return "%.2f초마다 던지기" % _ball_gap(lv)
		"multi":
			return "한 번에 눈덩이 %d개" % (1 + lv)
		"big":
			return "눈덩이 피해 %d" % roundi(_ball_dmg(lv))
		"pierce":
			return "뚫지 못함" if lv == 0 else "눈사람 %d명 관통" % lv
		"cocoa":
			return "눈사람 걸음 -%d%%" % (8 * lv)
		"boots":
			return "이동 속도 +%d%%" % (15 * lv)
	if lv <= 0:
		return ""
	match k:
		"icicle":
			return "고드름 %d개 · 피해 %d" % [1 + lv, roundi(_icicle_dmg(lv))]
		"frost":
			return "%.1f초 얼림 · 피해 %d" % [_frost_secs(lv), roundi(_frost_dmg(lv))]
		"star":
			return "별 %d개 · 피해 %d" % [lv, roundi(_star_dmg(lv))]
		"bomb":
			return "피해 %d · %.1f초마다" % [roundi(_bomb_dmg(lv)), _bomb_gap(lv)]
		"bolt":
			return "%d명 감전 · 피해 %d" % [2 + lv, roundi(_bolt_dmg(lv))]
		"deer":
			return "피해 %d · %.1f초마다" % [roundi(_deer_dmg(lv)), _deer_gap(lv)]
		"shield":
			return "%d초마다 방패 하나" % roundi(_shield_secs(lv))
	return ""


# ================================================================ 던지기와 스킬

func _tick_skills(delta: float) -> void:
	# 얼음 방패는 던지기와 상관없이 스스로 다시 생긴다
	if _lv("shield") > 0 and not shield_up:
		shield_t -= delta
		if shield_t <= 0.0:
			shield_up = true
			_snd("power", 1.6, -9.0)
	if not fire_on:
		# 제목 화면에서부터 Space 를 계속 누르고 있었다면 그대로 켠다
		if not auto and not idle and play_t > 0.4 and Input.is_physical_key_pressed(KEY_SPACE):
			_start_fire()
		return
	cool -= delta
	if cool <= 0.0:
		cool = _ball_gap(_lv("rapid"))
		_throw()
	for k: String in TIMED:
		if _lv(k) <= 0:
			continue
		var left := float(timers[k]) - delta
		if left <= 0.0:
			left = (_gap(k) / meta.boost_mult("rate")) if _cast(k) else 0.0   # 쏠 상대가 없으면 나타날 때까지 기다린다
		timers[k] = left


func _throw(mult := 1.0, by_hand := false) -> void:
	var n := 1 + _lv("multi")
	if _ev("multi") > 0:
		@warning_ignore("integer_division")
		n = mini(n + 2 + (_ev("multi") - 1) / 3, 11)
	var big := _lv("big")
	var r := 0.42 * (1.0 + 0.14 * big) * (1.3 if _ev("big") > 0 else 1.0)
	var from := Vector3(px, py + 2.4, PLAYER_Z - 1.0)
	for i in n:
		var a := (i - (n - 1) * 0.5) * 0.13
		var b := Ball.new()
		b.node = _mi(m_ball, hand_mat if by_hand else ball_mat, from)
		b.node.scale = Vector3.ONE * (r / 0.42)
		b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var halo := _mi(m_halo, halo_mat, Vector3.ZERO, b.node)   # 멀리서도 보이게 은은한 빛
		halo.scale = Vector3.ONE * 1.7
		b.vel = Vector3(sin(a) * BALL_SPEED, 1.2, -cos(a) * BALL_SPEED)
		b.dmg = _ball_dmg(big) * mult
		b.hand = by_hand
		b.r = r
		b.knock = 6.0 + 2.0 * big
		b.pierce = 99 if _ev("pierce") > 0 else _lv("pierce")
		balls.append(b)
	_snd("tap", randf_range(0.9, 1.15), -9.0, 0.09)
	# 던지는 몸짓: 앞으로 살짝 숙였다 돌아온다
	if throw_tw != null and throw_tw.is_valid():
		throw_tw.kill()
	throw_tw = player.create_tween()
	throw_tw.tween_property(player, "rotation:x", 0.22, 0.05)
	throw_tw.tween_property(player, "rotation:x", 0.0, 0.1)


## 스킬 하나를 쓴다. 쏠 상대가 없어서 못 썼으면 false.
func _cast(k: String) -> bool:
	var lv := _lv(k)
	var pool := _targets()
	if pool.is_empty():
		return false
	var boss_ok := boss != null and not boss.dead and boss_state != "enter"
	match k:
		"icicle":
			var n := mini((1 + lv) * (2 if _ev("icicle") > 0 else 1), pool.size())
			var list: Array[Foe] = pool.slice(0, n)
			if boss_ok and not list.has(boss):
				list[n - 1] = boss   # 한 발은 꼭 보스에게
			for j in list.size():
				var f := list[j]
				var lead := 0.0 if (f == boss or f.frozen > 0.0) else f.speed * 0.36
				var s := Shot.new()
				s.kind = "icicle"
				s.dur = 0.34 + j * 0.05
				s.to = Vector3(f.node.position.x, 0.0, minf(f.node.position.z + lead, LINE_Z - 0.8))
				s.from = s.to + Vector3(0.8, 14.0, -1.2)
				s.dmg = _icicle_dmg(lv)
				s.radius = 2.4
				s.node = _mi(m_icicle, icicle_mat, s.from)
				shots.append(s)
		"frost":
			var secs := _frost_secs(lv)
			for f in foes:
				if f.dead:
					continue
				_damage(f, _frost_dmg(lv), f.node.position + Vector3(0.0, f.r, 0.0))
				if f.dead:
					continue
				if f == boss:
					f.slow = maxf(f.slow, secs + 1.0)   # 보스는 얼지 않고 굼떠진다
				else:
					_freeze(f, secs)
			var s := Shot.new()
			s.kind = "frost"
			s.dur = 0.45
			s.node = _mi(m_box, frost_mat, Vector3(0.0, 2.6, LINE_Z))
			s.node.scale = Vector3(2.0 * FIELD_X + 6.0, 5.2, 0.8)
			shots.append(s)
			_snd("whoosh", 0.8, -2.0)
		"star":
			var star_n := lv + (2 if _ev("star") > 0 else 0)
			for j in star_n:
				var st := Star.new()
				st.target = boss if (boss_ok and j % 2 == 0) else pool[j % pool.size()]
				st.dmg = _star_dmg(lv)
				st.vel = Vector3((j - (star_n - 1) * 0.5) * 5.0 + randf_range(-2.0, 2.0), 9.0, -12.0)
				st.node = _mi(m_star, star_mat, Vector3(px, py + 3.4, PLAYER_Z - 0.5))
				var halo := _mi(m_halo, gold_halo_mat, Vector3.ZERO, st.node)
				halo.scale = Vector3.ONE * 1.6
				stars.append(st)
			_snd("flip", 1.4, -9.0)
		"bomb":
			# 눈사람이 가장 많이 몰린 곳을 노린다(보스는 셋으로 친다)
			var best := pool[0]
			var best_n := -1.0
			for a in pool:
				var n := 0.0
				for b in pool:
					if _dist2(a.node.position, b.node.position) < 16.0:
						n += 3.0 if b == boss else 1.0
				if n > best_n:
					best_n = n
					best = a
			var s := Shot.new()
			s.kind = "bomb"
			s.dur = 0.75
			s.from = Vector3(px, py + 3.0, PLAYER_Z - 1.0)
			var lead := 0.0 if (best == boss or best.frozen > 0.0) else best.speed * 0.75
			s.to = Vector3(best.node.position.x, 0.5, minf(best.node.position.z + lead, LINE_Z - 1.5))
			s.dmg = _bomb_dmg(lv)
			s.radius = (3.2 + 0.35 * lv) * (1.35 if _ev("bomb") > 0 else 1.0)
			s.node = gift(self, Vector3(1.1, 1.1, 1.1), s.from, GIFT_COLORS[randi() % GIFT_COLORS.size()])
			shots.append(s)
			_snd("whoosh", 1.1, -8.0)
		"bolt":
			var cur := pool[randi() % mini(pool.size(), 4)]   # 앞쪽 넷 가운데 하나에서 시작
			var from := cur.node.position + Vector3(randf_range(-2.0, 2.0), 16.0, -2.0)
			var struck: Array[Foe] = []
			for j in 2 + lv + (4 if _ev("bolt") > 0 else 0):
				var at := cur.node.position + Vector3(0.0, minf(cur.r * 1.2, 4.0), 0.0)
				_zap(from, at)
				struck.append(cur)
				_damage(cur, _bolt_dmg(lv), at, 2.0)
				from = at
				# 다음은 아직 안 맞은 가장 가까운 눈사람(8칸 안)
				var nxt: Foe = null
				var near := 64.0
				for f in pool:
					if f.dead or struck.has(f):
						continue
					var d := _dist2(f.node.position, cur.node.position)
					if d < near:
						near = d
						nxt = f
				if nxt == null:
					break
				cur = nxt
			_snd("crack", 1.6, -7.0)
		"deer":
			# 눈사람이 가장 많은 줄을 골라 달린다
			var half := 1.2 + 0.12 * lv
			var lane := pool[0].node.position.x
			var best_n := -1.0
			for a in pool:
				var n := 0.0
				for b in pool:
					if absf(a.node.position.x - b.node.position.x) < half + 1.0:
						n += 3.0 if b == boss else 1.0
				if n > best_n:
					best_n = n
					lane = a.node.position.x
			var s := Shot.new()
			s.kind = "deer"
			s.from = Vector3(lane, 0.0, LINE_Z - 1.0)
			s.to = Vector3(lane, 0.0, SPAWN_Z + 4.0)
			s.dur = absf(s.to.z - s.from.z) / 36.0
			s.dmg = _deer_dmg(lv)
			s.radius = half
			s.node = Node3D.new()
			s.node.position = s.from
			add_child(s.node)
			model(s.node, "reindeer", Vector3.ZERO, 180.0, 2.6)
			_mi(m_star, star_mat, Vector3(0.0, 1.8, -1.2), s.node).scale = Vector3(0.6, 0.6, 0.6)   # 빨간 코 대신 반짝이는 코
			_mi(m_halo, red_halo_mat, Vector3(0.0, 1.8, -1.3), s.node).scale = Vector3.ONE * 2.4
			shots.append(s)
			_snd("whoosh", 1.3, -3.0)
	return true


## 화면에 들어온 눈사람들. 울타리에 가까운 순서.
func _targets() -> Array[Foe]:
	var list: Array[Foe] = []
	for f in foes:
		if not f.dead and f.node.position.z > -33.0:
			list.append(f)
	list.sort_custom(func(a: Foe, b: Foe) -> bool: return a.node.position.z > b.node.position.z)
	return list


func _dist2(a: Vector3, b: Vector3) -> float:
	return (a.x - b.x) * (a.x - b.x) + (a.z - b.z) * (a.z - b.z)


func _move_balls(delta: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b := balls[i]
		b.vel.y -= 1.6 * delta   # 아주 조금만 가라앉아 끝까지 간다
		var p := b.node.position + b.vel * delta
		b.node.position = p
		var gone := false
		for f in foes:
			if f.dead or b.seen.has(f):
				continue
			var fp := f.node.position
			var reach := f.r + b.r - 0.42
			if absf(p.x - fp.x) < reach and absf(p.z - fp.z) < reach and p.y < f.r * 2.4 + 0.5:
				hit_by_hand = b.hand
				_damage(f, b.dmg, p, b.knock)
				hit_by_hand = false
				if b.pierce > 0:
					b.pierce -= 1
					b.seen.append(f)
				else:
					gone = true
				break
		if not gone:
			for k in range(gifts.size() - 1, -1, -1):
				var gn: Node3D = gifts[k]["node"]
				if p.distance_to(gn.position) < 2.0:
					_open_gift(gn.position)
					gn.queue_free()
					gifts.remove_at(k)
					gone = true
					break
		if gone or p.y < 0.15 or p.z < SPAWN_Z - 6.0:
			if not gone and p.y < 0.15 and randf() < 0.35:
				_puff(Vector3(p.x, 0.2, p.z), WHITE, 5, 3.0)
			b.node.queue_free()
			balls.remove_at(i)


func _move_stars(delta: float) -> void:
	for i in range(stars.size() - 1, -1, -1):
		var s := stars[i]
		s.life -= delta
		if s.target == null or s.target.dead:
			s.target = _nearest(s.node.position)
		var p := s.node.position
		if s.target != null:
			var f := s.target
			var tp := f.node.position + Vector3(0.0, minf(f.r, 2.6), 0.0)
			s.vel = s.vel.lerp((tp - p).normalized() * 30.0, minf(delta * 7.0, 1.0))
			if absf(p.x - tp.x) < f.r + 0.3 and absf(p.z - tp.z) < f.r + 0.3 and p.y < f.r * 2.4 + 1.0:
				_damage(f, s.dmg, p, 3.0)
				_puff(p, GOLD, 8, 5.0)
				s.life = 0.0
		p += s.vel * delta
		s.node.position = p
		if s.life <= 0.0 or p.z < SPAWN_Z - 4.0:
			s.node.queue_free()
			stars.remove_at(i)


func _nearest(at: Vector3) -> Foe:
	var best: Foe = null
	var near := 1e9
	for f in foes:
		if f.dead or f.node.position.z < -34.0 or (f == boss and boss_state == "enter"):
			continue
		var d := _dist2(f.node.position, at)
		if d < near:
			near = d
			best = f
	return best


func _move_shots(delta: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s := shots[i]
		s.t += delta
		var k := clampf(s.t / s.dur, 0.0, 1.0)
		match s.kind:
			"icicle":
				s.node.position = s.from.lerp(s.to + Vector3(0.0, 1.0, 0.0), k * k)
				if k >= 1.0:
					_blast(s.to, s.radius, s.dmg, 4.0)
					_puff(s.to + Vector3(0.0, 0.5, 0.0), ICE, 12, 6.0)
					_snd("hit", 1.5, -7.0)
			"bomb":
				s.node.position = s.from.lerp(s.to, k) + Vector3(0.0, sin(k * PI) * 6.0, 0.0)
				s.node.rotate_x(delta * 9.0)
				if k >= 1.0:
					_blast(s.to, s.radius, s.dmg, 10.0)
					_puff(s.to + Vector3(0.0, 1.0, 0.0), GOLD, 26, 10.0)
					_puff(s.to + Vector3(0.0, 1.0, 0.0), RED, 14, 7.0)
					_ripple(s.to, s.radius, Color(1.0, 0.75, 0.3))
					shake(0.12)
					_snd("thud", 1.3, -1.0)
			"deer":
				var z := lerpf(s.from.z, s.to.z, k)
				s.node.position = Vector3(s.from.x, absf(sin(s.t * 16.0)) * 0.5, z)
				for f in foes:
					if f.dead or s.seen.has(f):
						continue
					var fp := f.node.position
					# 루돌프가 막 닿은 눈사람만(지나친 뒤 끼어든 눈사람은 맞지 않는다)
					if absf(fp.x - s.from.x) < s.radius + f.r * 0.6 and z < fp.z + 1.2 and z > fp.z - 4.0:
						s.seen.append(f)
						_damage(f, s.dmg, fp + Vector3(0.0, f.r, 0.0), 16.0)
				if randf() < delta * 22.0:
					_puff(Vector3(s.from.x, 0.3, z + 1.0), WHITE, 5, 4.0)
			"frost":
				s.node.position.z = lerpf(LINE_Z, -36.0, k)
				s.node.scale.y = 5.2 * (1.0 - k * 0.7)
		if phase != Phase.PLAYING:
			return
		if k >= 1.0:
			s.node.queue_free()
			shots.remove_at(i)


## 한 점 둘레의 눈사람을 모두 때린다.
func _blast(at: Vector3, radius: float, dmg: float, knock: float) -> void:
	for f in foes:
		if f.dead:
			continue
		var reach := radius + f.r * 0.5
		if _dist2(f.node.position, at) < reach * reach:
			_damage(f, dmg, f.node.position + Vector3(0.0, f.r, 0.0), knock)


func _damage(f: Foe, amount: float, at: Vector3, knock := 0.0) -> void:
	if f.dead or phase != Phase.PLAYING:
		return
	if f == boss:
		if boss_state == "enter":
			return   # 걸어 들어오는 동안은 맞지 않는다
		if boss_state == "groggy":
			amount *= 1.5
		boss_flash = 0.12
	else:
		f.kb = maxf(f.kb, knock * (0.4 if f.kind == "brute" else 1.0))
	var plain := amount
	if fervor_t > 0.0:
		amount *= HAND_FERVOR
	var dealt := minf(amount, f.hp)
	dmg_sum += dealt
	if hit_by_hand:
		dmg_hand += dealt
	elif amount > plain:
		dmg_hand += dealt * (1.0 - plain / amount)
	f.hp -= amount
	_puff(at, WHITE, 5, 4.0)
	if f.hp <= 0.0:
		_kill(f)
		return
	_snd("hit", randf_range(0.95, 1.1), -8.0)
	if f.hatted and f.hp <= f.hp_max * 0.5:
		_drop_hat(f)
	if f == boss and not boss_rage and f.hp <= f.hp_max * 0.5:
		_boss_enrage()


func _kill(f: Foe) -> void:
	f.dead = true
	if f == boss:
		_boss_down(f)
		return
	kills += 1
	var fn := f.node
	var pts := roundi(f.pts * (1.0 + 0.25 * (_d() - 1.0)))
	_earn(pts * 0.1, 2.0 if f.kind == "brute" else 0.5)
	if meta.dex_add("foe:" + f.kind):
		hint("도감에 올렸습니다: %s  (보석 +3)" % meta.DEX["foe:" + f.kind], 3.0)
	if clock - pop_last > 0.06:
		pop_last = clock
		add_score(pts, fn.position + Vector3(0.0, f.r * 2.4 + 0.4, 0.0), WHITE, 72)
	else:
		score += pts   # 한꺼번에 여럿 쓰러지면 글자는 하나만 띄운다
	_snd("pop", randf_range(0.95, 1.2), -3.0)
	_gain_xp(f.xp)
	var tw := fn.create_tween()
	tw.tween_property(fn, "scale", Vector3(1.3, 0.05, 1.3), 0.14)
	tw.tween_callback(fn.queue_free)


## 다음 레벨까지 필요한 경험치.
func _need(lv: int) -> int:
	return 3 + lv + int(lv * lv / 3.0)


func _gain_xp(n: int) -> void:
	xp_frac += n * meta.xp_mult()
	var whole := int(xp_frac)
	xp_frac -= whole
	xp += whole
	while xp >= _need(level):
		xp -= _need(level)
		level += 1
		pending.append("level")
		card_delay = maxf(card_delay, 0.25)


func _freeze(f: Foe, secs: float) -> void:
	f.frozen = maxf(f.frozen, secs)
	if not f.iced:
		f.iced = true
		_overlay(f)


func _overlay(f: Foe) -> void:
	var m: Material = ice_mat if f.iced else f.tint
	for mi in f.meshes:
		mi.material_overlay = m


func _cache_meshes(f: Foe) -> void:
	f.meshes.clear()
	if f.body is MeshInstance3D:
		f.meshes.append(f.body as MeshInstance3D)
	for m in f.body.find_children("*", "MeshInstance3D", true, false):
		f.meshes.append(m as MeshInstance3D)


## 모자가 날아가고 맨 눈사람이 된다.
func _drop_hat(f: Foe) -> void:
	f.hatted = false
	if f.crest != null:
		f.crest.position.y -= 0.2
	f.body.queue_free()
	f.body = model(f.node, "snowman", Vector3.ZERO, 0.0, f.size)
	_cache_meshes(f)
	_overlay(f)
	_puff(f.node.position + Vector3(0.0, f.size * 1.2, 0.0), Color(0.25, 0.25, 0.32), 8, 6.0)


# ================================================================ 눈사람

func _tick_spawns(delta: float) -> void:
	if boss == null:
		stage_t += delta
		if idle and not Stages.is_boss(stage):
			# 구역 안의 단계: 시간이 차면 보스 없이 다음 단계로 넘어간다
			if stage_t >= _stage_secs():
				_next_stage()
		else:
			if not warned and stage_t >= _stage_secs() - 4.0:
				warned = true
				hint("곧 보스가 나타납니다!", 3.5)
			if stage_t >= _stage_secs():
				_spawn_boss()
	spawn_t -= delta * (0.6 if boss != null else 1.0)   # 보스와 싸우는 동안은 덜 온다
	# 빨리 쓰러뜨려 싸움터가 비면 기다리지 않고 곧바로 다음 눈사람이 나온다
	var alive := 0
	for f in foes:
		if not f.dead and f != boss:
			alive += 1
	if alive < 3 + _di():
		spawn_t = minf(spawn_t, 0.12)
	if spawn_t <= 0.0:
		# 단계가 오를수록, 한 단계 안에서도 뒤로 갈수록 촘촘히 온다
		var gap := maxf(0.2, pow(0.8, _d() - 1.0)) * lerpf(1.0, 0.7, _stage_frac())
		spawn_t = gap * randf_range(0.8, 1.2)
		_spawn_foe(_roll_kind(), Vector3(randf_range(-FIELD_X + 1.0, FIELD_X - 1.0), 0.0, SPAWN_Z))
	# 2단계부터는 가끔 대열을 지어 한꺼번에 몰려온다
	if stage >= 2 and boss == null:
		rush_t -= delta
		if rush_t <= 0.0:
			rush_t = randf_range(14.0, 20.0)
			_spawn_rush()
	gift_t -= delta
	if gift_t <= 0.0:
		gift_t = randf_range(26.0, 36.0)
		_spawn_gift()


## 대열을 지어 몰려오는 눈사람들. 같은 빠르기로 흐트러지지 않고 온다.
func _spawn_rush() -> void:
	var n := mini(4 + _di(), 9)
	var group: Array[Foe] = []
	match randi() % 3:
		0:   # 가로 한 줄: 한꺼번에 울타리에 닿는다
			for i in n:
				group.append(_spawn_foe("plain", Vector3(lerpf(-8.5, 8.5, i / float(n - 1)), 0.0, SPAWN_Z)))
		1:   # 세로 한 줄: 꼬마들이 꼬리를 물고 달려온다
			var x := randf_range(-7.0, 7.0)
			for i in n:
				group.append(_spawn_foe("runt", Vector3(x, 0.0, SPAWN_Z - i * 2.2)))
		_:   # 쐐기꼴: 가운데 모자 쓴 눈사람이 앞장선다
			var x := randf_range(-3.0, 3.0)
			for i in n:
				var k := i - (n - 1) * 0.5
				group.append(_spawn_foe("hat" if absf(k) < 0.6 else "plain",
					Vector3(x + k * 2.0, 0.0, SPAWN_Z - absf(k) * 1.8)))
	var pace := group[0].speed
	var sway := group[0].wob
	for f in group:
		f.speed = pace
		f.wob = sway
	if not tipped.has("rush"):
		tipped["rush"] = true
		hint("눈사람들이 대열을 지어 몰려옵니다!", 3.5)


func _roll_kind() -> String:
	var r := randf()
	var brute := clampf(0.04 * (_d() - 2.0), 0.0, 0.14)
	var runt := clampf(0.1 * (_d() - 1.0), 0.0, 0.3)
	var hat := clampf(0.16 + 0.06 * (_d() - 1.0), 0.0, 0.4)
	if not theme.is_empty():
		# 구역의 무리마다 짜임이 조금씩 다르다
		brute += float(theme["brute"])
		runt += float(theme["runt"])
		hat += float(theme["hat"])
	if r < brute:
		return "brute"
	if r < brute + runt:
		return "runt"
	if r < brute + runt + hat:
		return "hat"
	return "plain"


## 단계가 오를수록 눈사람이 단단해진다.
## 코코아 스킬과 선물 요정 펫이 눈사람의 걸음을 늦춘다(1 이면 그대로).
func _foe_slow() -> float:
	var cut := 0.08 * _lv("cocoa") + 0.05 * mini(_ev("cocoa"), 4)
	if meta.pet_lv("gift") > 0:
		cut += 0.03 + 0.01 * meta.pet_lv("gift")
	return 1.0 - minf(cut, 0.6)


func _hp_mult() -> float:
	var s := _d() - 1.0
	return (1.0 + 0.6 * s + 0.18 * s * s) * _wall()


## 4단계부터 눈사람이 가파르게 단단해진다. 카드만으로는 버겁고,
## 작업실의 강화와 보석 부스트(공격력 · 공격 속도 곱하기)가 있어야 시원하게 뚫린다.
func _wall() -> float:
	return pow(WALL_GROWTH, maxf(0.0, _d() - 3.0))


func _spawn_foe(kind: String, at: Vector3) -> Foe:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var f := Foe.new()
	f.node = n
	f.kind = kind
	f.wob = randf() * 10.0
	var mesh_name := "snowman"
	match kind:
		"hat":      # 모자 쓴 눈사람: 체력이 절반 깎이면 모자가 날아간다
			f.size = 3.1
			f.hp = 22.0
			f.speed = randf_range(2.6, 3.2)
			f.pts = 25
			f.xp = 2
			f.r = 1.7
			f.hatted = true
			mesh_name = "snowman-hat"
		"runt":     # 꼬마 눈사람: 약하지만 빠르고 좌우로 크게 흔들린다
			f.size = 2.0
			f.hp = 6.0
			f.speed = randf_range(5.2, 6.2)
			f.pts = 15
			f.r = 1.2
		"brute":    # 덩치 눈사람: 느리지만 아주 단단하고 잘 밀리지 않는다
			f.size = 4.6
			f.hp = 75.0
			f.speed = randf_range(1.8, 2.1)
			f.pts = 60
			f.xp = 4
			f.r = 2.4
			f.hatted = true
			f.tint = brute_mat
			mesh_name = "snowman-hat"
		_:
			f.speed = randf_range(3.2, 4.2)
	f.hp *= _hp_mult()
	f.hp_max = f.hp
	f.speed *= minf(1.0 + 0.06 * (_d() - 1.0), 1.6)
	f.body = model(n, mesh_name, Vector3.ZERO, 0.0, f.size)
	_cache_meshes(f)
	if not theme.is_empty():
		_dress_foe(f)
	if f.tint != null:
		_overlay(f)
	foes.append(f)
	return f


func _move_foes(delta: float) -> void:
	var sway := 0.5 + 0.35 * minf(_d() - 1.0, 5.0)   # 단계가 오를수록 좌우로 더 크게 흔들리며 온다
	for f in foes:
		if f.dead or f == boss:
			continue
		var pos := f.node.position
		if f.kb > 0.05:
			# 밀려나도 나타난 자리보다 뒤로는 가지 않는다(대열 뒷줄은 그보다 뒤에서 시작하니 그대로 둔다)
			if pos.z > SPAWN_Z:
				pos.z = maxf(pos.z - f.kb * delta, SPAWN_Z)
			f.kb = lerpf(f.kb, 0.0, minf(delta * 6.0, 1.0))
		if retreat_due:
			break
		if f.frozen > 0.0:
			f.frozen -= delta
			if f.frozen <= 0.0:
				# 녹은 뒤에도 잠깐은 굼뜨다
				f.iced = false
				f.slow = 1.5
				_overlay(f)
		else:
			var v := f.speed * (0.55 if f.slow > 0.0 else 1.0) * _foe_slow()
			f.slow = maxf(f.slow - delta, 0.0)
			pos.z += v * delta
			var amp := sway * (2.2 if f.kind == "runt" else 1.0)
			pos.x = clampf(pos.x + cos(clock * 1.6 + f.wob) * amp * delta, -FIELD_X + 0.5, FIELD_X - 0.5)
			f.body.position.y = absf(sin(clock * 6.0 + f.wob)) * 0.4
			f.body.rotation.z = sin(clock * 6.0 + f.wob) * 0.1
		f.node.position = pos
		if pos.z >= LINE_Z - 0.6:
			_breach(f)
			if phase != Phase.PLAYING:
				return


## 눈사람이 울타리를 넘었다.
func _breach(f: Foe) -> void:
	f.dead = true
	_puff(f.node.position + Vector3(0.0, 1.5, 0.0), RED, 24, 8.0)
	f.node.queue_free()
	# 한 번 뚫리면 울타리 앞의 눈사람들이 뒤로 밀려난다(하트가 한꺼번에 줄지 않게)
	for o in foes:
		if not o.dead and o != boss and o.node.position.z > LINE_Z - 9.0:
			o.kb = maxf(o.kb, 30.0)
	_lose_life("breach")


## 떠다니는 선물: 눈덩이로 맞히면 하트를 채워 준다(가득 차 있으면 경험치).
func _spawn_gift() -> void:
	var from_left := randf() < 0.5
	var n := Node3D.new()
	n.position = Vector3(-14.0 if from_left else 14.0, 3.2, randf_range(-16.0, -6.0))
	add_child(n)
	model(n, str(PRESENTS[randi() % PRESENTS.size()]), Vector3(0.0, -0.6, 0.0), 0.0, 3.0)
	_mi(m_halo, gold_halo_mat, Vector3.ZERO, n).scale = Vector3.ONE * 5.0
	gifts.append({"node": n, "vx": 4.5 if from_left else -4.5})


func _open_gift(at: Vector3) -> void:
	_puff(at, GOLD, 30, 8.0)
	sfx("power")
	if lives < max_lives:
		lives += 1
		popup(at, "하트 +1", RED, 96)
	else:
		_gain_xp(maxi(2, int(_need(level) / 3.0)))
		popup(at, "경험치!", ICE, 96)


func _move_gifts(delta: float) -> void:
	for i in range(gifts.size() - 1, -1, -1):
		var n: Node3D = gifts[i]["node"]
		n.position.x += float(gifts[i]["vx"]) * delta
		n.position.y = 3.2 + sin(clock * 3.0) * 0.5
		n.rotate_y(delta * 2.0)
		if absf(n.position.x) > 15.0:
			n.queue_free()
			gifts.remove_at(i)


# ================================================================ 카드

func _open_cards(why: String) -> void:
	choosing = true
	card_why = why
	card_wait = CARD_LOCK
	bot_wait = 0.0
	card_keys = _draw_cards()
	sel = 1
	_fill_cards()
	_banner_t = 0.0   # 카드 제목과 겹치지 않게 떠 있던 알림은 지운다
	card_layer.visible = true
	card_col.modulate.a = 0.0
	card_col.create_tween().tween_property(card_col, "modulate:a", 1.0, 0.18)
	sfx("power", 1.0, -3.0)
	pvx = 0.0
	if on_ground:
		moving = false
		play_anim(player, "Idle")


## 고를 카드 석 장. 이미 가진 스킬 한 장은 꼭 끼워서, 같은 스킬을 계속 키울 수 있게 한다.
func _draw_cards() -> Array[String]:
	var pool: Array[String] = []
	var mine: Array[String] = []
	for k: String in ORDER:
		var lv := _lv(k)
		if lv >= int(SKILLS[k]["max"]):
			pool.append("evo:" + k)   # 끝까지 키운 스킬은 진화 카드로 나온다(진화한 뒤에도 계속 키울 수 있다)
			continue
		pool.append(k)
		if lv > 0:
			mine.append(k)
	var out: Array[String] = []
	if not mine.is_empty():
		out.append(mine[randi() % mine.size()])
	pool.shuffle()
	for k in pool:
		if out.size() >= 3:
			break
		if not out.has(k):
			out.append(k)
	for k: String in ["power", "bonus"]:
		if out.size() < 3:
			out.append(k)
	out.shuffle()
	return out


func _pick(i: int) -> void:
	if not choosing or card_wait > 0.0 or i < 0 or i >= card_keys.size():
		return
	var k := card_keys[i]
	choosing = false
	card_layer.visible = false
	card_delay = 0.4
	_apply(k)
	_refresh_chips()
	sfx("coin")
	if card_why == "boss":
		hint("%d단계 시작! 눈사람이 더 단단하고 빨라집니다." % stage, 3.5)


func _apply(k: String) -> void:
	if k.begins_with("evo:"):
		var s := k.trim_prefix("evo:")
		evo[s] = _ev(s) + 1
		if TIMED.has(s):
			timers[s] = 0.3
		elif s == "shield":
			shield_up = true
		if meta.dex_add("evo:" + s):
			hint("도감에 올렸습니다: %s  (보석 +3)" % EVO[s][0], 3.5)
		banner("진화!   %s%s" % [EVO[s][0], "" if _ev(s) == 1 else "  ★%d" % _ev(s)], GOLD, 1.8)
		flash(Color(1.0, 0.9, 0.5), 0.25)
		return
	match k:
		"power":
			card_power += 0.1
			_repower()
			banner("단련   공격 +%d%%" % roundi(card_power * 100.0), GOLD, 1.4)
		"sip":
			lives = mini(lives + 2, max_lives)
			banner("하트 회복", RED, 1.4)
		"bonus":
			add_score(300 * _di())
			banner("점수 +%d" % (300 * _di()), GOLD, 1.4)
		_:
			var lv := _lv(k) + 1
			skill[k] = lv
			if k == "shield":
				shield_up = true
			elif TIMED.has(k):
				timers[k] = 0.3   # 새로 얻거나 키운 스킬은 곧바로 한 번 보여 준다
			var d: Dictionary = SKILLS[k]
			banner("%s   Lv %d" % [d["name"], lv], d["color"], 1.4)


func _fill_cards() -> void:
	match card_why:
		"boss":
			card_title.text = "보스 격파!   보상 카드를 고르세요"
		"start":
			card_title.text = "시작 카드를 고르세요"
		"shop":
			card_title.text = "작업실에서 산 카드를 고르세요"
		_:
			card_title.text = "레벨 %d!   카드를 고르세요" % level
	for i in card_panels.size():
		card_panels[i].visible = i < card_keys.size()
		if i >= card_keys.size():
			continue
		var k := card_keys[i]
		var tag := "보너스"
		var tag_color := GOLD
		var pips := ""
		var now_text := ""
		var next_text := ""
		var d: Dictionary
		if k.begins_with("evo:"):
			var s := k.trim_prefix("evo:")
			var e := _ev(s)
			d = {"name": EVO[s][0], "color": SKILLS[s]["color"], "desc": EVO[s][1]}
			tag = "진화" if e == 0 else "진화 강화"
			tag_color = Color(1.0, 0.6, 0.9)
			pips = "%s  →  ★%d" % [SKILLS[s]["name"], e + 1]
			next_text = str(EVO[s][2]) if e == 0 else ("더 빠르게" if s == "rapid" or s == "shield" or s == "cocoa" or s == "boots" else "이 스킬 피해 +12%")
			if e > 0 and (s == "multi" or s == "pierce"):
				next_text = "눈덩이 피해 +%d%%" % (4 if s == "multi" else 6)
		elif SKILLS.has(k):
			d = SKILLS[k]
			var lv := _lv(k)
			var top := int(d["max"])
			if lv == 0 and not MODS.has(k):
				tag = "새 스킬"
				tag_color = GREEN
			else:
				tag = "강화"
				tag_color = ICE
			pips = "Lv %d   %s%s" % [lv + 1, "●".repeat(lv + 1), "○".repeat(top - lv - 1)]
			now_text = _stat(k, lv)
			next_text = _stat(k, lv + 1)
		else:
			d = FILLERS[k]
			match k:
				"power":
					now_text = "지금 공격 +%d%%" % roundi(card_power * 100.0)
					next_text = "공격 +%d%%" % roundi((card_power + 0.1) * 100.0)
				"sip":
					next_text = "하트 +2"
				"bonus":
					next_text = "점수 +%d" % (300 * _di())
		card_colors[i] = d["color"]
		card_nums[i].text = str(i + 1)
		card_tags[i].text = tag
		card_tags[i].add_theme_color_override("font_color", tag_color)
		card_names[i].text = str(d["name"])
		card_names[i].add_theme_color_override("font_color", d["color"])
		card_pips[i].text = pips
		card_pips[i].visible = pips != ""
		card_descs[i].text = str(d["desc"])
		card_nows[i].text = now_text
		card_nows[i].visible = now_text != ""
		card_nexts[i].text = ("→  " if now_text != "" else "") + next_text
	_paint_cards()
	# 내용이 바뀌면 다시 가운데에 놓이도록 크기를 초기화한다
	card_col.size = Vector2.ZERO
	card_col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


## 고르려는 카드(sel)를 도드라지게 칠한다.
func _paint_cards() -> void:
	for i in card_panels.size():
		var on := i == sel
		var c := card_colors[i]
		var s := UI.style(Color(0.1, 0.15, 0.36, 0.97) if on else Color(0.04, 0.07, 0.2, 0.94), 24,
			GOLD if on else Color(c.r, c.g, c.b, 0.55), 5 if on else 2, 16)
		s.content_margin_top = 18.0
		s.content_margin_bottom = 20.0
		card_panels[i].add_theme_stylebox_override("panel", s)
		card_panels[i].modulate = Color(1, 1, 1) if on else Color(0.8, 0.82, 0.88)


func _on_card_hover(i: int) -> void:
	if choosing and i < card_keys.size() and sel != i:
		sel = i
		_paint_cards()


func _on_card_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pick(i)


# ================================================================ 보스

func _spawn_boss() -> void:
	var gen := idle and Stages.deep(stage)   # 구역 보스: 이름과 차림이 구역의 무리를 따른다
	var lord := gen and Stages.is_lord(stage)
	if idle:
		boss_no = _di()
	else:
		boss_no += 1
	boss_kind = Stages.boss_kind(stage) if gen else (boss_no - 1) % 3
	@warning_ignore("integer_division")
	boss_cycle = (boss_no - 1) / 3
	boss_title = Stages.boss_name(stage) if gen else str(BOSS_NAMES[boss_kind]) + str(ROMAN[mini(boss_cycle, ROMAN.size() - 1)])
	var n := Node3D.new()
	n.position = Vector3(0.0, 0.0, SPAWN_Z)
	add_child(n)
	var f := Foe.new()
	f.node = n
	f.kind = "boss"
	# 머리 꼭대기(왕관)가 위쪽 체력 막대에 가리지 않는 크기까지만 키운다
	f.size = 7.0 + 0.2 * minf(boss_cycle, 2.0) + (0.5 if lord else 0.0)
	f.body = model(n, "snowman-hat", Vector3.ZERO, 0.0, f.size)
	f.r = 0.54 * f.size
	var k := (_d() - 1.0) if idle else float(boss_no - 1)
	f.hp_max = 1000.0 * (1.0 + 1.3 * k + 0.5 * k * k) * _wall() * (Stages.LORD_HP if lord else 1.0)
	f.hp = f.hp_max
	f.pts = 500 * boss_no
	f.xp = 0
	_cache_meshes(f)
	_dress_boss(f)
	foes.append(f)
	boss = f
	boss_state = "enter"
	boss_t = 0.0
	boss_rage = false
	boss_acts.clear()
	boss_bag.clear()
	boss_last = ""
	boss_goal = 0.0
	boss_goal_t = 2.0
	boss_trail_k = 1.0
	boss_name.text = boss_title
	banner("경고!   %s" % boss_title, RED, 2.4)
	_snd("thud", 0.6, 2.0)
	shake(0.5)


## 보스마다 다른 차림. 꾸밈은 모델 단위(눈사람 키 약 1.36)로 붙인다.
func _dress_boss(f: Foe) -> void:
	var deco := Node3D.new()
	f.body.add_child(deco)
	boss_base_tint = Color(1, 1, 1, 0)
	var aura := Color(1.0, 0.8, 0.3, 0.28)
	match boss_kind:
		0:   # 대왕 눈사람: 금관
			var gold := mat(Color(1.0, 0.78, 0.2), 1.4, 0.3)
			ring(deco, 0.19, Vector3(0.0, 1.37, 0.0), gold, 0.028)
			for i in 6:
				var a := TAU * i / 6.0
				cone(deco, 0.045, 0.17, Vector3(cos(a) * 0.19, 1.47, sin(a) * 0.19), gold)
			sphere(deco, 0.045, Vector3(0.0, 1.4, 0.2), mat(Color(1.0, 0.2, 0.25), 3.0))
		1:   # 서리 마법사: 푸른 몸에 얼음 뿔
			boss_base_tint = Color(0.25, 0.55, 1.0, 0.42)
			aura = Color(0.4, 0.75, 1.0, 0.32)
			var ice := mat(Color(0.62, 0.9, 1.0), 1.8, 0.15)
			for i in 5:
				var a := lerpf(-1.1, 1.1, i / 4.0)
				var spike := cone(deco, 0.07, 0.5, Vector3(sin(a) * 0.5, 0.72 + cos(a) * 0.42, -0.16), ice)
				spike.rotation = Vector3(-0.35, 0.0, -a)
			sphere(deco, 0.07, Vector3(0.0, 1.52, 0.0), ice)
		_:   # 눈사태 대장: 잿빛 몸에 바위 갑옷
			boss_base_tint = Color(0.26, 0.24, 0.32, 0.55)
			aura = Color(1.0, 0.4, 0.3, 0.28)
			for sgn: float in [-1.0, 1.0]:
				model(deco, "rocks-medium", Vector3(sgn * 0.47, 0.48, 0.0), 30.0 * sgn, 0.3)
				model(deco, "rocks-small", Vector3(sgn * 0.3, 0.02, 0.26), 0.0, 0.3)
				sphere(deco, 0.035, Vector3(sgn * 0.1, 0.9, 0.27), mat(Color(1.0, 0.25, 0.15), 5.0))
	if idle and not theme.is_empty():
		# 구역 보스: 무리의 속성 색을 입고, 무리와 같은 꾸밈을 크게 단다
		var c: Color = theme["color"]
		boss_base_tint = Color(c.r, c.g, c.b, 0.5).lerp(boss_base_tint, 0.3 if boss_base_tint.a > 0.0 else 0.0)
		aura = Color(c.r, c.g, c.b, 0.36)
		var crest := _deco_form(deco, int(theme["form"]), 1.37 + (0.1 if boss_kind == 0 else 0.0), _theme_mat(int(theme["el"]), "accent"), 1.35)
		if crest != null and boss_kind == 1:
			crest.position.y += 0.2
		if Stages.is_lord(stage):
			glow(deco, Vector3(0.0, 1.1, -0.6), 3.6, Color(1.0, 0.85, 0.3, 0.3))
	glow(deco, Vector3(0.0, 0.7, -0.5), 2.6, aura)
	boss_tint = StandardMaterial3D.new()
	boss_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	boss_tint.albedo_color = boss_base_tint
	boss_tint.roughness = 0.6
	f.tint = boss_tint
	_overlay(f)


## 뒤로 갈수록, 화가 나면 더 빨라진다.
func _tempo() -> float:
	return 1.0 + 0.1 * minf(boss_cycle, 4.0) + (0.22 if boss_rage else 0.0)


## 예고 시간. 빨라져도 피할 틈은 남긴다.
func _warn(base: float) -> float:
	return maxf(base / (1.0 + 0.5 * (_tempo() - 1.0)), 0.55)


func _boss_tick(delta: float) -> void:
	var b := boss
	var bn := b.node
	var dt := delta * (0.6 if b.slow > 0.0 else 1.0)   # 눈보라를 맞으면 굼떠진다
	b.slow = maxf(b.slow - delta, 0.0)
	boss_flash = maxf(boss_flash - delta, 0.0)
	var tp := _tempo()
	match boss_state:
		"enter":
			bn.position.z = move_toward(bn.position.z, BOSS_Z, 12.0 * delta)
			if bn.position.z >= BOSS_Z:
				boss_state = "march"
				boss_t = 5.0
				shake(0.4)
				_snd("thud", 0.7, 0.0)
				hint("보스가 방어선으로 걸어옵니다. 닿기 전에 쓰러뜨리세요!", 4.0)
		"march":
			# 공격하지 않는다. 부하를 부르며 방어선까지 걸어올 뿐이다.
			bn.position.z += BOSS_WALK * tp * dt * _foe_slow()
			b.body.position.y = absf(sin(clock * 3.0)) * 0.25
			boss_t -= dt
			if boss_t <= 0.0:
				boss_t = 7.0 / tp
				_boss_summon()
			if bn.position.z >= LINE_Z - 1.5:
				_lose_life("hit")   # 보스는 막을 수 없다
				return
		"idle":
			_boss_drift(dt, 1.0)
			boss_t -= dt
			if boss_t <= 0.0:
				_boss_pick()
		"act":
			_boss_drift(dt, 0.45)
			var i := 0
			while i < boss_acts.size():
				var a: Array = boss_acts[i]
				a[0] = float(a[0]) - dt
				if float(a[0]) <= 0.0:
					boss_acts.remove_at(i)
					_boss_do(str(a[1]))
				else:
					i += 1
			boss_t -= dt
			if boss_t <= 0.0 and boss_acts.is_empty():
				_boss_rest()
		"leap":
			# 움츠렸다 뛰어올라 내려찍는다. 떨어지는 순간 충격파가 퍼진다.
			boss_t += dt * tp
			var y := 0.0
			if boss_t < 0.25:
				b.body.scale = Vector3.ONE * b.size * Vector3(1.08, 1.0 - boss_t * 0.8, 1.08)
			elif boss_t < 0.7:
				b.body.scale = Vector3.ONE * b.size
				var k := (boss_t - 0.25) / 0.45
				y = 9.0 * (1.0 - (1.0 - k) * (1.0 - k))
			elif boss_t < 0.95:
				y = 9.0
			elif boss_t < 1.1:
				var k := (boss_t - 0.95) / 0.15
				y = 9.0 * (1.0 - k * k)
			else:
				if not leap_hit:
					leap_hit = true
					_haz_wave()
					shake(0.55)
					_puff(bn.position + Vector3(0.0, 0.5, 0.0), WHITE, 40, 11.0)
					_snd("thud", 0.6, 3.0)
				if boss_t > 1.5:
					leaps_left -= 1
					if leaps_left > 0:
						boss_t = 0.2
						leap_hit = false
					else:
						_boss_rest()
			bn.position.y = y
		"charge":
			boss_t += dt
			if boss_t < charge_warn:
				# 뒤로 물러나며 부르르 떤다
				bn.rotation.z = sin(clock * 40.0) * 0.05
				bn.position.z = BOSS_Z - 1.8 * (boss_t / charge_warn)
			else:
				var k := clampf((boss_t - charge_warn) / 0.42, 0.0, 1.0)
				bn.rotation.z = 0.0
				bn.rotation.x = 0.22 * k
				bn.position.z = lerpf(BOSS_Z - 1.8, LINE_Z - 2.0, k * k)
				if k >= 1.0:
					shake(0.6)
					_puff(bn.position + Vector3(0.0, 1.0, b.r), WHITE, 40, 12.0)
					_snd("crack", 0.8, 2.0)
					_snd("thud", 0.8, 2.0)
					if charge_haz != null:
						charge_haz.done = true
						charge_haz = null
					boss_state = "groggy"
					boss_t = maxf(2.3 - 0.2 * boss_cycle - (0.5 if boss_rage else 0.0), 1.2)
					popup(bn.position + Vector3(0.0, b.size * 0.9, 0.0), "빈틈!", GOLD, 120)
					if absf(px - bn.position.x) < b.r + 0.3:
						_hit_santa()
		"groggy":
			# 울타리에 부딪혀 어지러워한다. 이때 맞으면 더 아프다.
			boss_t -= delta
			bn.rotation.x = 0.22 + sin(clock * 3.0) * 0.03
			b.body.rotation.z = sin(clock * 5.0) * 0.12
			if boss_t <= 0.0:
				boss_state = "back"
		"back":
			bn.rotation.x = lerpf(bn.rotation.x, 0.0, minf(delta * 8.0, 1.0))
			bn.position.z = move_toward(bn.position.z, BOSS_Z, 16.0 * dt)
			if bn.position.z <= BOSS_Z:
				bn.rotation.x = 0.0
				_boss_rest()
	if boss_state == "idle" or boss_state == "act" or boss_state == "enter":
		b.body.position.y = absf(sin(clock * 3.0)) * 0.3
		b.body.rotation.z = sin(clock * 3.0) * 0.05


## 산타 쪽으로 어슬렁거린다.
func _boss_drift(dt: float, k: float) -> void:
	boss_goal_t -= dt
	if boss_goal_t <= 0.0:
		boss_goal_t = randf_range(2.0, 3.4)
		boss_goal = clampf(px + randf_range(-3.5, 3.5), -7.0, 7.0)
	boss.node.position.x = move_toward(boss.node.position.x, boss_goal, 3.4 * k * dt)


## 공격 사이에 숨을 고른다. 뒤에 나오는 보스일수록, 화가 나면 짧게.
func _boss_rest() -> void:
	boss_state = "idle"
	boss_t = clampf(1.8 - 0.2 * (boss_no - 1), 0.8, 1.8) / (1.3 if boss_rage else 1.0)


## 다음 공격을 고른다. 가진 공격을 섞어서 한 바퀴 다 쓴 뒤에 다시 섞으므로,
## 어느 보스든 제 공격을 골고루 보여 주고 같은 공격을 연달아 쓰지 않는다.
func _boss_pick() -> void:
	if boss_bag.is_empty():
		var pool: Array = ALL_MOVES if boss_cycle >= 1 else BOSS_MOVES[boss_kind]
		boss_bag = pool.duplicate()
		boss_bag.shuffle()
		if boss_bag.size() > 1 and str(boss_bag[-1]) == boss_last:
			boss_bag.push_front(boss_bag.pop_back())
	var move := str(boss_bag.pop_back())
	boss_last = move
	boss_state = "act"
	var tp := _tempo()
	var extra := mini(boss_cycle, 2)
	match move:
		"aim":      # 산타를 겨눠 눈덩이를 잇달아 던진다
			var n := (5 if boss_rage else 3) + extra
			for i in n:
				boss_acts.append([0.4 + i * 0.55 / tp, "lob"])
			boss_t = 0.4 + n * 0.55 / tp + 0.4
		"roll":     # 여러 줄로 눈덩이를 굴린다
			boss_acts.append([0.3, "roll"])
			boss_t = 1.5
			if boss_rage:
				boss_acts.append([0.3 + 1.6 / tp, "roll"])
				boss_t = 0.3 + 1.6 / tp + 1.2
		"summon":   # 부하를 부른다
			boss_acts.append([0.7, "summon"])
			boss_t = 1.4
		"ice":      # 산타를 따라가며 고드름을 떨어뜨린다
			var n := (8 if boss_rage else 5) + extra
			for i in n:
				boss_acts.append([0.3 + i * 0.42 / tp, "strike"])
			boss_t = 0.3 + n * 0.42 / tp + 0.5
		"slam":     # 뛰어올라 내려찍는다
			boss_state = "leap"
			boss_t = 0.0
			leap_hit = false
			leaps_left = 2 if boss_rage else 1
		"charge":   # 울타리까지 돌진한다
			boss_state = "charge"
			boss_t = 0.0
			charge_warn = _warn(1.1)
			var h := _haz("charge")
			h.x = boss.node.position.x
			h.r = boss.r + 0.3
			h.warn = charge_warn + 0.42
			var far := boss.node.position.z
			h.mark = _mi(m_box, danger_mat, Vector3(h.x, 0.05, (far + PLAYER_Z + 2.0) * 0.5))
			h.mark.scale = Vector3(h.r * 2.0, 0.05, PLAYER_Z + 2.0 - far)
			charge_haz = h
			_snd("whoosh", 0.6, 0.0)
		"sweep":    # 옆에서 빛기둥이 훑고 지나간다
			sweep_dir = 1.0 if randf() < 0.5 else -1.0
			boss_acts.append([0.3, "sweep"])
			boss_t = 1.8
			if boss_rage:
				boss_acts.append([0.3 + 1.0 / tp, "sweep_back"])
				boss_t = 2.6


func _boss_do(op: String) -> void:
	match op:
		"lob":
			_haz_lob(clampf(px + pvx * 0.2, -FIELD_X, FIELD_X))
		"strike":
			_haz_strike(px)
		"roll":
			_haz_roll()
		"summon":
			_boss_summon()
		"sweep":
			_haz_sweep(sweep_dir)
		"sweep_back":
			_haz_sweep(-sweep_dir)


func _boss_summon() -> void:
	var n := mini(3 + boss_no, 8)
	var bp := boss.node.position
	for i in n:
		var x := clampf(bp.x + (i - (n - 1) * 0.5) * 2.4, -FIELD_X + 1.0, FIELD_X - 1.0)
		var f := _spawn_foe("runt" if (i % 2 == 0 and boss_no >= 2) else "plain",
			Vector3(x, 0.0, bp.z + 4.0 + randf_range(-1.0, 1.0)))
		f.node.scale = Vector3(0.1, 0.1, 0.1)
		f.node.create_tween().tween_property(f.node, "scale", Vector3.ONE, 0.3)
		_puff(f.node.position + Vector3(0.0, 1.0, 0.0), ICE, 10, 5.0)
	_snd("pop", 0.6, 2.0)


func _boss_enrage() -> void:
	boss_rage = true
	banner("%s   분노!" % boss_title, RED, 2.0)
	shake(0.5)
	flash(Color(1.0, 0.3, 0.2), 0.22)
	_snd("bad", 0.6, 2.0)
	hint("보스가 화났습니다. 더 빨리 걸어옵니다!", 3.5)


func _boss_down(f: Foe) -> void:
	boss = null
	boss_state = ""
	boss_acts.clear()
	charge_haz = null
	bosses_down += 1
	# 구역 보스는 예전보다 드물게 나오므로(1분에 1.8번 → 1.3번쯤) 그만큼 더 준다(군주는 한 번 더)
	var gen := idle and Stages.deep(stage)
	var pay := 1.0
	if gen:
		pay = Stages.BOSS_PAY * (Stages.LORD_PAY if Stages.is_lord(stage) else 1.0)
	var gems := int(3.0 * pay)
	_earn(50.0 * boss_no * pay, 60.0 * pay)
	meta.add_gems(gems)
	if gen:
		meta.gen_boss(Stages.zone(stage))
	else:
		meta.dex_add("boss:%d" % boss_kind)
	var pos := f.node.position
	popup(pos + Vector3(0.0, 6.0, 0.0), "보석 +%d" % gems, ICE, 84)
	add_score(f.pts, pos + Vector3(0.0, 9.0, 0.0), GOLD, 140)
	for j in 3:
		_puff(pos + Vector3(randf_range(-2.0, 2.0), 2.0 + j * 2.0, 0.0), GOLD if j == 1 else ICE, 40, 13.0)
	shake(0.8)
	flash(Color(1, 1, 1), 0.4)
	sfx("jingle")
	sfx("thud", 0.6)
	# 보스가 쓰러지면 날아오던 공격은 사라지고, 부하들은 놀라서 얼어붙는다
	for h in hazards:
		_haz_free(h)
	hazards.clear()
	for o in foes:
		if not o.dead:
			_freeze(o, 1.6)
	stage += 1
	stage_t = 0.0
	warned = false
	if idle:
		meta.d["idle_stage"] = maxi(int(meta.d["idle_stage"]), stage)
		meta.d["idle_time"] = int(Time.get_unix_time_from_system())
		_enter_zone(true)
	else:
		meta.d["life_best"] = maxi(int(meta.d["life_best"]), stage)
	meta.save()
	pending.append("boss")
	card_delay = maxf(card_delay, 0.9)
	banner("%s 격파!" % boss_title, GOLD, 2.2)
	var tw := f.node.create_tween()
	tw.tween_property(f.node, "scale", Vector3(1.4, 0.03, 1.4), 0.35)
	tw.tween_callback(f.node.queue_free)


# ================================================================ 보스의 공격

func _haz(kind: String) -> Hazard:
	var h := Hazard.new()
	h.kind = kind
	h.seen = randf() < bot_skill
	hazards.append(h)
	if not tipped.has(kind):
		tipped[kind] = true
		hint(str(TIPS[kind]), 4.5)
	return h


func _haz_free(h: Hazard) -> void:
	for n: Node3D in [h.node, h.mark, h.fill]:
		if n != null and is_instance_valid(n):
			n.queue_free()


## 바닥의 둥근 예고 표시(테두리 + 차오르는 원).
func _haz_circle(h: Hazard) -> void:
	h.mark = _mi(m_edge, edge_mat, Vector3(h.x, 0.09, h.z))
	h.mark.scale = Vector3(h.r, 0.5, h.r)
	h.fill = _mi(m_disc, danger_mat, Vector3(h.x, 0.07, h.z))
	h.fill.scale = Vector3(0.05, 1.0, 0.05)


## 산타가 있던 자리로 날아오는 큰 눈덩이.
func _haz_lob(tx: float) -> void:
	var h := _haz("lob")
	h.x = tx
	h.z = PLAYER_Z
	h.r = 1.9
	h.warn = _warn(0.95)
	_haz_circle(h)
	h.from = boss.node.position + Vector3(0.0, boss.r * 1.7, boss.r * 0.5)
	h.node = _mi(m_lump, lump_mat, h.from)
	h.node.scale = Vector3.ONE * 0.9
	_mi(m_halo, red_halo_mat, Vector3.ZERO, h.node).scale = Vector3.ONE * 3.6
	_snd("whoosh", 0.8, -6.0)
	# 던지는 몸짓
	var tw := boss.body.create_tween()
	tw.tween_property(boss.body, "rotation:x", -0.2, 0.1)
	tw.tween_property(boss.body, "rotation:x", 0.14, 0.1)
	tw.tween_property(boss.body, "rotation:x", 0.0, 0.14)


## 산타 머리 위로 떨어지는 고드름.
func _haz_strike(tx: float) -> void:
	var h := _haz("strike")
	h.x = tx
	h.z = PLAYER_Z
	h.r = 1.5
	h.warn = _warn(0.8)
	_haz_circle(h)
	h.node = _mi(m_icicle, icicle_mat, Vector3(tx, 13.0, PLAYER_Z))
	h.node.scale = Vector3(1.7, 1.7, 1.7)
	h.node.visible = false
	_mi(m_halo, red_halo_mat, Vector3.ZERO, h.node).scale = Vector3.ONE * 2.4
	_snd("flip", 0.7, -8.0)


## 여러 줄로 눈덩이를 굴린다. 빈 줄을 남겨 두되, 산타가 서 있는 줄은 막는다.
func _haz_roll() -> void:
	var mine := clampi(roundi((px + 9.0) / 3.0), 0, LANES.size() - 1)
	var open: Array[int] = []
	for i in LANES.size():
		if i != mine:
			open.append(i)
	open.shuffle()
	open.resize(1 if boss_rage else 2)
	var fast := 1.0 + 0.5 * (_tempo() - 1.0)
	for i in LANES.size():
		if open.has(i):
			continue
		var h := _haz("boulder")
		h.x = float(LANES[i])
		h.z = -27.0
		h.r = 1.3
		h.warn = _warn(1.0)
		h.speed = 28.0 * fast
		h.mark = _mi(m_box, danger_mat, Vector3(h.x, 0.05, (h.z + PLAYER_Z + 2.0) * 0.5))
		h.mark.scale = Vector3(2.6, 0.05, PLAYER_Z + 2.0 - h.z)
		h.node = _mi(m_lump, lump_mat, Vector3(h.x, h.r, h.z))
		h.node.scale = Vector3.ONE * 0.2
		h.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_snd("slide", 0.7, 0.0)


## 내려찍은 자리에서 울타리 쪽으로 퍼지는 충격파. 뛰어넘어야 한다.
func _haz_wave() -> void:
	var h := _haz("wave")
	h.z = boss.node.position.z + boss.r
	h.warn = 0.0
	h.speed = 21.0 * (1.0 + 0.5 * (_tempo() - 1.0))
	h.node = _mi(m_box, wave_mat, Vector3(0.0, 0.45, h.z))
	h.node.scale = Vector3(2.0 * FIELD_X + 10.0, 0.9, 0.9)
	_mi(m_box, jump_mat, Vector3(0.0, -0.4, -1.6), h.node).scale = Vector3(1.0, 0.06, 4.0)


## 산타가 다니는 길을 옆에서 훑는 빛기둥. 뛰어넘어야 한다.
func _haz_sweep(dir: float) -> void:
	var h := _haz("sweep")
	h.dir = dir
	h.x = -dir * 13.5
	h.z = PLAYER_Z
	h.r = 0.8
	h.warn = _warn(0.9)
	h.speed = 11.0 * (1.0 + 0.5 * (_tempo() - 1.0))
	h.mark = _mi(m_box, jump_mat, Vector3(0.0, 0.05, PLAYER_Z))
	h.mark.scale = Vector3(2.0 * FIELD_X + 5.0, 0.05, 2.8)
	h.node = _mi(m_box, wave_mat, Vector3(h.x, 0.7, PLAYER_Z))
	h.node.scale = Vector3(1.6, 1.4, 3.0)
	_snd("whoosh", 0.7, -2.0)


func _move_hazards(delta: float) -> void:
	for i in range(hazards.size() - 1, -1, -1):
		var h := hazards[i]
		h.t += delta
		var k := clampf(h.t / h.warn, 0.0, 1.0) if h.warn > 0.0 else 1.0
		match h.kind:
			"lob":
				h.fill.scale = Vector3(h.r * k, 1.0, h.r * k)
				h.node.position = h.from.lerp(Vector3(h.x, 0.8, h.z), k) + Vector3(0.0, sin(k * PI) * 7.0, 0.0)
				if k >= 1.0:
					h.done = true
					_puff(Vector3(h.x, 0.5, h.z), WHITE, 18, 7.0)
					_snd("thud", 1.1, -4.0)
					if absf(px - h.x) < h.r:
						_hit_santa()
			"strike":
				h.fill.scale = Vector3(h.r * k, 1.0, h.r * k)
				var drop := clampf((h.t - (h.warn - 0.22)) / 0.22, 0.0, 1.0)
				h.node.visible = drop > 0.0
				h.node.position.y = lerpf(13.0, 1.6, drop)
				if k >= 1.0:
					h.done = true
					_puff(Vector3(h.x, 0.5, h.z), ICE, 16, 7.0)
					_snd("hit", 0.8, -3.0)
					if absf(px - h.x) < h.r:
						_hit_santa()
			"boulder":
				if h.t < h.warn:
					h.node.scale = Vector3.ONE * (0.2 + (h.r - 0.2) * k)   # 굴리기 전에 뭉쳐진다
				else:
					h.z += h.speed * delta
					h.node.position.z = h.z
					h.node.rotate_x(h.speed / h.r * delta)
					if not h.hit and absf(h.z - PLAYER_Z) < h.r + 0.4 and py < SAFE_Y and absf(px - h.x) < h.r + 0.45:
						h.hit = true
						_hit_santa()
					if h.z > PLAYER_Z + 4.0:
						h.done = true
						_puff(Vector3(h.x, 1.0, h.z), WHITE, 16, 7.0)
			"wave":
				h.z += h.speed * delta
				h.node.position.z = h.z
				if not h.hit and absf(h.z - PLAYER_Z) < 0.75 and py < SAFE_Y:
					h.hit = true
					_hit_santa()
				if h.z > PLAYER_Z + 3.5:
					h.done = true
			"sweep":
				if h.t < h.warn:
					h.node.scale.y = 1.4 * (0.4 + 0.6 * k)
				else:
					h.x += h.dir * h.speed * delta
					h.node.position.x = h.x
					if not h.hit and absf(px - h.x) < h.r + 0.45 and py < SAFE_Y:
						h.hit = true
						_hit_santa()
					if h.x * h.dir > 14.0:
						h.done = true
		if phase != Phase.PLAYING:
			return
		if h.done:
			_haz_free(h)
			hazards.remove_at(i)


# ================================================================ 자동 플레이

func _auto_play(delta: float) -> void:
	bot_x = 0.0
	if choosing:
		bot_wait += delta
		if card_wait <= 0.0 and bot_wait > CARD_LOCK + 0.25:
			_pick(_bot_choice())
		return
	if not fire_on and play_t > 0.6:
		_start_fire()
	# 겨눌 곳: 울타리에 가장 가까운 눈사람. 급한 눈사람이 없으면 보스.
	var goal := 0.0
	var front := -999.0
	for f in foes:
		if f.dead or f == boss:
			continue
		if f.node.position.z > front:
			front = f.node.position.z
			goal = f.node.position.x
	if boss != null and front < -12.0:
		goal = clampf(boss.node.position.x, -FIELD_X, FIELD_X)
	# 알아챈 공격은 피한다: 안전한 자리 가운데 겨눌 곳에 가장 가까운 데로
	var pick := goal
	if _bot_risk(px) > 0.0 or _bot_risk(goal) > 0.0:
		var best := 1e9
		for i in 41:
			var x := -FIELD_X + i * 0.5
			var cost := _bot_risk(x) * 100.0 + absf(x - px) * 0.6 + absf(x - goal) * 0.4
			if cost < best:
				best = cost
				pick = x
	bot_x = clampf((pick - px) * 0.8, -1.0, 1.0)
	# 바닥을 훑는 공격은 닿기 직전에 뛰어넘는다
	if on_ground:
		for h in hazards:
			if not h.seen or h.hit:
				continue
			match h.kind:
				"wave":
					if h.z < PLAYER_Z and PLAYER_Z - h.z < h.speed * 0.3:
						bot_jump = true
				"boulder":
					if h.t >= h.warn and absf(px - h.x) < h.r + 0.9 and h.z < PLAYER_Z and PLAYER_Z - h.z < h.speed * 0.3:
						bot_jump = true
				"sweep":
					if h.t >= h.warn and absf(px - h.x) < h.speed * 0.3 + 1.2:
						bot_jump = true


## 그 자리에 서 있으면 곧 맞게 되는 정도(0 이면 안전).
func _bot_risk(x: float) -> float:
	var risk := 0.0
	for h in hazards:
		if not h.seen or h.hit or h.done:
			continue
		match h.kind:
			"lob", "strike":
				if absf(x - h.x) < h.r + 0.8:
					risk += 1.0
			"boulder":
				if absf(x - h.x) < h.r + 1.0 and h.z < PLAYER_Z + 1.5:
					risk += 0.8
			"charge":
				if absf(x - h.x) < h.r + 0.8:
					risk += 2.0
	return risk


func _bot_choice() -> int:
	if randf() < 0.3:
		return randi() % card_keys.size()
	var best := 0
	var best_rank := 999
	for i in card_keys.size():
		var k := card_keys[i]
		var rank := BOT_WANT.find(k.trim_prefix("evo:"))
		if k.begins_with("evo:") and _ev(k.trim_prefix("evo:")) == 0:
			rank -= 100   # 첫 진화는 놓치지 않는다
		if false:
			rank = -200   # 하트가 모자라면 살아남는 카드부터
		if rank < best_rank:
			best_rank = rank
			best = i
	return best


# ================================================================ 화면 글자

func _update_hud() -> void:
	var mid := "방어선을 지켜라!"
	if _lv("shield") > 0:
		mid += "   얼음 방패 ◆" if shield_up else "   얼음 방패 ◇"
	var right := "Lv %d   ·   %d단계" % [level, stage]
	if idle:
		right = "방치형   ·   " + right
		# 아래 가운데: 지금 구역의 눈사람 무리, 그리고 직접 누를 수 있는 것과 기합이 돌아오기까지 남은 시간
		var keys := "Space 직접 던지기   ·   Q 기합 %s   ·   W 점프   ·   A / D 이동" % (
			"켜짐!" if fervor_t > 0.0 else ("준비" if fervor_cd <= 0.0 else "%d초" % ceili(fervor_cd)))
		hand_text.text = keys if theme.is_empty() else "%d구역   ·   %s\n%s" % [Stages.zone_no(stage), theme["name"], keys]
		hand_text.add_theme_color_override("font_color", GOLD if fervor_t > 0.0 else WHITE)
	set_hud("점수 %d" % score, mid, right)
	xp_fill.size.x = xp_bar.size.x * clampf(float(xp) / float(_need(level)), 0.0, 1.0)


## 가진 스킬과 레벨을 왼쪽에 적는다.
func _refresh_chips() -> void:
	for c in chips.get_children():
		c.queue_free()
	for k: String in ORDER:
		var lv := _lv(k)
		if lv <= 0:
			continue
		var d: Dictionary = SKILLS[k]
		var l := UI.label(font, 19, d["color"], 6)
		if _ev(k) > 0:
			l.text = "%s  ★%d" % [EVO[k][0], _ev(k)]
			l.add_theme_color_override("font_color", Color(1.0, 0.7, 0.95))
		else:
			l.text = "%s  %s%s" % [d["name"], "●".repeat(lv), "○".repeat(int(d["max"]) - lv)]
		chips.add_child(l)
	if card_power > 0.001:
		var l := UI.label(font, 19, GOLD, 6)
		l.text = "단련  +%d%%" % roundi(card_power * 100.0)
		chips.add_child(l)


## 기본 화면 글자(제목·결과·일시정지 상자)보다 아래에 깔리도록 맨 앞에 끼운다.
func _under(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(c)
	_layer.move_child(c, 0)


func _build_ui() -> void:
	# 맨 위 가장자리: 경험치 막대
	xp_bar = Control.new()
	xp_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	xp_bar.offset_bottom = 8.0
	var back := ColorRect.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.color = Color(0.02, 0.04, 0.14, 0.75)
	xp_bar.add_child(back)
	xp_fill = ColorRect.new()
	xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_fill.color = Color(0.45, 0.85, 1.0)
	xp_fill.size = Vector2(0.0, 8.0)
	xp_bar.add_child(xp_fill)
	_under(xp_bar)

	# 왼쪽: 가진 스킬
	chips = VBoxContainer.new()
	chips.position = Vector2(22.0, 76.0)
	chips.add_theme_constant_override("separation", 1)
	_under(chips)

	# 오른쪽 위(단계 표시 아래): 가진 코인과 보석
	wallet = UI.label(font, 19, GOLD, 6)
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wallet.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	wallet.offset_left = -520.0
	wallet.offset_right = -24.0
	wallet.offset_top = 78.0
	wallet.offset_bottom = 104.0
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(wallet)

	# 작업실(강화 · 뽑기 · 환생 …): 제목·결과 상자보다 위에 뜬다
	shop_layer = CanvasLayer.new()
	shop_layer.layer = 5
	add_child(shop_layer)
	shop = Shop.new()
	shop_layer.add_child(shop)
	shop.setup(self)

	# 한가운데 조금 아래: 처음에 뜨는 안내
	var pill := UI.pill(font, 28, Color(0.04, 0.07, 0.2, 0.82))
	prompt = pill[0]
	var prompt_text: Label = pill[1]
	prompt_text.text = "Space 를 누르면 눈덩이가 자동으로 계속 나갑니다"
	prompt_text.add_theme_color_override("font_color", GOLD)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.offset_top = 36.0
	prompt.offset_bottom = 36.0
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.grow_vertical = Control.GROW_DIRECTION_BOTH
	_under(prompt)

	# 아래 가운데: 방치형에서 직접 누를 수 있는 것
	var hp := UI.pill(font, 20, Color(0.04, 0.07, 0.2, 0.7))
	hand_pill = hp[0]
	hand_text = hp[1]
	hand_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hand_pill.offset_top = -104.0
	hand_pill.offset_bottom = -64.0
	hand_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hand_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_under(hand_pill)

	# 위 가운데(하트 아래): 보스 이름과 체력. 산타 발밑의 예고 표시를 가리지 않게 위에 둔다.
	boss_ui = Panel.new()
	boss_ui.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss_ui.offset_left = -(BAR_W + 8.0) * 0.5
	boss_ui.offset_right = (BAR_W + 8.0) * 0.5
	boss_ui.offset_top = 88.0
	boss_ui.offset_bottom = 118.0
	boss_ui.add_theme_stylebox_override("panel",
		UI.style(Color(0.03, 0.03, 0.1, 0.85), 8, Color(1.0, 0.8, 0.7, 0.7), 2, 0))
	boss_trail = ColorRect.new()
	boss_trail.color = Color(1.0, 0.95, 0.85, 0.9)
	boss_fill = ColorRect.new()
	boss_fill.color = Color(0.95, 0.4, 0.35)
	for bar: ColorRect in [boss_trail, boss_fill]:
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.position = Vector2(4.0, 4.0)
		bar.size = Vector2(BAR_W, 22.0)
		boss_ui.add_child(bar)
	var half := ColorRect.new()   # 절반 눈금: 여기서부터 화를 낸다
	half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half.color = Color(1, 1, 1, 0.85)
	half.position = Vector2(4.0 + BAR_W * 0.5 - 1.0, 2.0)
	half.size = Vector2(2.0, 26.0)
	boss_ui.add_child(half)
	boss_name = UI.label(font, 20, WHITE, 8)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_ui.add_child(boss_name)
	_under(boss_ui)
	_banner.offset_top = 128.0   # 큰 알림은 보스 체력 막대 아래로 내린다
	for c: Control in [xp_bar, chips, prompt, boss_ui, hand_pill]:
		c.visible = false

	# 카드 고르는 화면(기본 글자보다 위)
	card_layer = CanvasLayer.new()
	card_layer.layer = 2
	card_layer.visible = false
	add_child(card_layer)
	var dim := ColorRect.new()
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.02, 0.1, 0.62)
	card_layer.add_child(dim)
	card_col = VBoxContainer.new()
	card_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_col.add_theme_constant_override("separation", 20)
	card_col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card_col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card_col.grow_vertical = Control.GROW_DIRECTION_BOTH
	card_layer.add_child(card_col)
	card_title = UI.label(font, 44, GOLD, 12)
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_col.add_child(card_title)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	card_col.add_child(row)
	for i in 3:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(340.0, 360.0)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(_on_card_input.bind(i))
		p.mouse_entered.connect(_on_card_hover.bind(i))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 8)
		p.add_child(v)
		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(head)
		var num := UI.label(font, 26, GOLD, 8)
		head.add_child(num)
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(spacer)
		var tag := UI.label(font, 21, ICE, 6)
		head.add_child(tag)
		var title := UI.label(font, 36, WHITE, 10)
		var pips := UI.label(font, 22, GOLD, 6)
		var desc := UI.label(font, 20, Color(0.86, 0.92, 1.0), 6)
		var gap := Control.new()
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var now := UI.label(font, 19, Color(0.7, 0.78, 0.92), 6)
		var next := UI.label(font, 23, GOLD, 8)
		for l: Label in [title, pips, desc, now, next]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for l: Label in [desc, now, next]:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 290.0
		for c: Control in [title, pips, desc, gap, now, next]:
			v.add_child(c)
		row.add_child(p)
		card_panels.append(p)
		card_nums.append(num)
		card_tags.append(tag)
		card_names.append(title)
		card_pips.append(pips)
		card_descs.append(desc)
		card_nows.append(now)
		card_nexts.append(next)
	card_foot = UI.label(font, 22, ICE, 6)
	card_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_foot.text = "1 · 2 · 3 번 키로 바로 고르기      ← → 로 옮기고 Space      마우스 클릭"
	card_col.add_child(card_foot)


# ================================================================ 모양과 효과

func _make_shared() -> void:
	m_ball = SphereMesh.new()
	m_ball.radius = 0.42
	m_ball.height = 0.84
	m_ball.radial_segments = 14
	m_ball.rings = 7
	m_halo = QuadMesh.new()
	m_halo.size = Vector2(1.0, 1.0)
	m_star = SphereMesh.new()
	m_star.radius = 0.3
	m_star.height = 0.6
	m_star.radial_segments = 10
	m_star.rings = 5
	m_icicle = CylinderMesh.new()
	m_icicle.top_radius = 0.34
	m_icicle.bottom_radius = 0.0
	m_icicle.height = 2.0
	m_icicle.radial_segments = 8
	m_bolt = BoxMesh.new()
	m_bolt.size = Vector3(0.18, 0.18, 1.0)
	m_disc = CylinderMesh.new()
	m_disc.top_radius = 1.0
	m_disc.bottom_radius = 1.0
	m_disc.height = 0.04
	m_disc.radial_segments = 32
	m_edge = TorusMesh.new()
	m_edge.inner_radius = 0.92
	m_edge.outer_radius = 1.0
	m_edge.rings = 40
	m_edge.ring_segments = 6
	m_box = BoxMesh.new()
	m_box.size = Vector3(1.0, 1.0, 1.0)
	m_lump = SphereMesh.new()
	m_lump.radius = 1.0
	m_lump.height = 2.0
	m_lump.radial_segments = 20
	m_lump.rings = 10

	m_spike = CylinderMesh.new()
	m_spike.top_radius = 0.0
	m_spike.bottom_radius = 1.0
	m_spike.height = 1.0
	m_spike.radial_segments = 6
	m_spike.rings = 1

	ball_mat = mat(Color(1, 1, 1), 0.6)
	hand_mat = mat(Color(1.0, 0.9, 0.55), 0.35)
	halo_mat = glow_mat(Color(0.75, 0.88, 1.0, 0.45))
	red_halo_mat = glow_mat(Color(1.0, 0.3, 0.2, 0.55))
	gold_halo_mat = glow_mat(Color(1.0, 0.85, 0.3, 0.55))
	star_mat = mat(Color(1.0, 0.85, 0.35), 4.0)
	icicle_mat = mat(Color(0.7, 0.92, 1.0), 1.4, 0.15)
	bolt_mat = mat(Color(1.0, 1.0, 0.7), 5.0)
	danger_mat = _flat(Color(HOT.r, HOT.g, HOT.b, 0.4))
	edge_mat = mat(HOT, 3.0)
	jump_mat = _flat(Color(WARM.r, WARM.g, WARM.b, 0.3))
	wave_mat = mat(WARM, 4.0)
	lump_mat = mat(Color(0.95, 0.97, 1.0), 0.15, 0.8)
	ice_mat = mat(Color(0.5, 0.8, 1.0, 0.55), 0.7, 0.1)
	brute_mat = mat(Color(0.3, 0.45, 0.75, 0.42), 0.0, 0.4)
	dome_mat = mat(Color(0.6, 0.85, 1.0, 0.2), 0.6, 0.1)
	frost_mat = _flat(Color(0.8, 0.93, 1.0, 0.35))


## 빛을 받지 않는 반투명 색(바닥 표시용).
func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


## 미리 만들어 둔 모양·재질로 덩어리 하나를 붙인다(그림자 없음).
func _mi(mesh: Mesh, material: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	if parent != null:
		parent.add_child(m)
	else:
		add_child(m)
	return m


## 가볍게 튀는 조각들(자주 쓰므로 조각 모양은 색마다 하나만 만든다).
func _puff(pos: Vector3, color: Color, amount := 10, speed := 5.0) -> void:
	var key := color.to_html()
	if not bits.has(key):
		var bit := BoxMesh.new()
		bit.size = Vector3(0.16, 0.16, 0.16)
		bit.material = mat(color, 3.0)
		bits[key] = bit
	var p := CPUParticles3D.new()
	p.mesh = bits[key]
	p.amount = amount
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.3).timeout.connect(p.queue_free)


## 바닥에 퍼지는 고리(폭발 범위).
func _ripple(at: Vector3, radius: float, color: Color) -> void:
	var n := _mi(m_edge, mat(color, 3.0), Vector3(at.x, 0.2, at.z))
	n.scale = Vector3(0.3, 0.6, 0.3)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(radius, 0.1, radius), 0.25)
	tw.tween_callback(n.queue_free)


## 두 점을 잇는 번개 한 줄기(꺾인 세 토막).
func _zap(a: Vector3, b: Vector3) -> void:
	var prev := a
	for i in 3:
		var p := a.lerp(b, (i + 1) / 3.0)
		if i < 2:
			p += Vector3(randf_range(-0.9, 0.9), randf_range(-0.6, 0.6), randf_range(-0.9, 0.9))
		var d := prev.distance_to(p)
		if d > 0.05:
			var seg := _mi(m_bolt, bolt_mat, (prev + p) * 0.5)
			var dir := (p - prev) / d
			seg.basis = Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP)
			seg.scale = Vector3(1.0, 1.0, d)
			var tw := seg.create_tween()
			tw.tween_property(seg, "scale", Vector3(0.05, 0.05, d), 0.16)
			tw.tween_callback(seg.queue_free)
		prev = p


## 같은 소리가 한꺼번에 겹치지 않게 사이를 두고 낸다.
func _snd(sfx_name: String, pitch := 1.0, vol_db := 0.0, gap := 0.07) -> void:
	if clock - float(snd_last.get(sfx_name, -1.0)) < gap:
		return
	snd_last[sfx_name] = clock
	sfx(sfx_name, pitch, vol_db)


# ================================================================ 판이 끝나도 남는 것 · 방치형 버전

func _how_text() -> String:
	var mode := "〈 방치형 RPG 버전 〉   산타가 알아서 싸웁니다. 쓰러져도 끝나지 않고,\n자리를 비운 동안에도 코인이 쌓입니다. 모은 코인으로 작업실에서 키우세요." if idle \
		else "〈 액션 버전 〉   A / D 이동  ·  Space 점프  ·  눈덩이는 스스로 나갑니다\n눈사람과 보스가 방어선에 닿기 전에 모두 쓰러뜨리세요!"
	return mode + "\n\n레벨이 오르면 카드를 고르고, 끝까지 키운 스킬은 진화합니다.\n단계마다 보스가 옵니다. 번 코인과 보석은 판이 끝나도 남습니다.\n\nB  대기실 · 작업실(강화 · 장비 · 펫 · 환생 …)          V  버전 바꾸기"


func _show_title() -> void:
	# 제목 상자 대신 대기 마을을 걸어 다닌다. 버전이 바뀌면 표지판 글자만 고친다.
	for s in hub_spots:
		if int(s["tab"]) == -1:
			s["name"] = "출격! (%s)" % ("방치형" if idle else "액션")
		elif int(s["tab"]) == -2:
			s["name"] = "버전 바꾸기"
	hub_near = -2   # 다음 프레임에 표지 글자를 다시 쓴다


func _toggle_mode() -> void:
	idle = not idle
	meta.d["mode"] = "idle" if idle else "action"
	meta.save()
	how = _how_text()
	_show_title()
	sfx("flip")


func _stage_secs() -> float:
	return Stages.secs(stage, IDLE_STAGE_SECS) if idle else STAGE_SECS


## 난이도 공식에 넣는 깊이. 액션 버전과 방치형의 처음 10단계는 단계 번호 그대로고,
## 방치형의 그 뒤로는 한 단계에 조금씩만 오른다(stages.gd).
func _d() -> float:
	return Stages.depth(stage) if idle else float(stage)


func _di() -> int:
	return Stages.depth_int(stage) if idle else stage


func _depth() -> float:
	return _d()


## 한 단계(방치형은 구역) 안에서 얼마나 왔는가. 뒤로 갈수록 눈사람이 촘촘히 온다.
func _stage_frac() -> float:
	if idle and Stages.deep(stage):
		return Stages.zone_frac(stage, stage_t)
	return clampf(stage_t / _stage_secs(), 0.0, 1.0)


## 방치형의 구역 안에서 보스 없이 다음 단계로 넘어간다.
func _next_stage() -> void:
	stage += 1
	stage_t = 0.0
	warned = false
	meta.d["idle_stage"] = maxi(int(meta.d["idle_stage"]), stage)
	_enter_zone(false)


## 지금 단계의 구역에 맞춰 눈사람 무리를 정한다. 새 구역에 들어섰으면 알리고 도감에 올린다.
func _enter_zone(announce: bool) -> void:
	var z := Stages.zone(stage) if idle else -1
	if z < 0:
		theme = {}
		return
	if not theme.is_empty() and int(theme["z"]) == z:
		return
	theme = Stages.theme(z)
	if meta.zone_seen(z):
		_repower()   # 도감이 늘면 피해도 늘어난다
	if announce:
		hint("%d구역   ·   %s" % [Stages.zone_no(stage), theme["name"]], 4.0)


## 속성마다 재질을 한 번만 만들어 돌려쓴다. what: tint(몸에 덧씌우는 색) · dark(덩치용) · accent(꾸밈)
func _theme_mat(el: int, what: String) -> StandardMaterial3D:
	var key := "%d%s" % [el, what]
	if not theme_mats.has(key):
		var c: Color = Stages.ELEMENTS[el][1]
		match what:
			"tint":
				theme_mats[key] = mat(Color(c.r, c.g, c.b, 0.58), 0.3, 0.5)
			"dark":
				var dk := c.darkened(0.45)
				theme_mats[key] = mat(Color(dk.r, dk.g, dk.b, 0.68), 0.15, 0.4)
			_:
				theme_mats[key] = mat(c.lightened(0.15), 1.6, 0.25)
	return theme_mats[key]


## 구역의 무리에 맞춰 눈사람을 꾸민다: 속성 색을 덧씌우고 생김새에 맞는 꾸밈을 단다.
func _dress_foe(f: Foe) -> void:
	var el := int(theme["el"])
	f.tint = _theme_mat(el, "dark" if f.kind == "brute" else "tint")
	var deco := Node3D.new()
	deco.scale = Vector3.ONE * f.size   # 꾸밈은 모델 단위(눈사람 키 약 1.36)로 붙인다
	f.node.add_child(deco)
	f.crest = _deco_form(deco, int(theme["form"]), 1.37 if f.hatted else 1.17, _theme_mat(el, "accent"), 1.0)


## 생김새 하나의 꾸밈을 단다. 머리 위에 얹는 것이면 그 마디를 돌려준다(모자가 날아가면 내려야 하므로).
func _deco_form(deco: Node3D, form: int, top: float, m: Material, k: float) -> Node3D:
	match form:
		0:   # 뿔 달린: 머리 양옆으로 솟은 뿔
			for sgn: float in [-1.0, 1.0]:
				var horn := _spike(deco, 0.075 * k, 0.46 * k, Vector3(sgn * 0.27, 1.04, 0.02), m)
				horn.rotation.z = -sgn * 0.75
		1:   # 가시 돋친: 등줄기를 따라 난 가시
			for i in 3:
				var a := lerpf(-0.9, 0.9, i / 2.0)
				var sp := _spike(deco, 0.07 * k, 0.46 * k, Vector3(sin(a) * 0.48, 0.62 + cos(a) * 0.4, -0.14), m)
				sp.rotation = Vector3(-0.35, 0.0, -a)
		2:   # 왕관 쓴
			var crest := Node3D.new()
			crest.position = Vector3(0.0, top, 0.0)
			deco.add_child(crest)
			var band := _mi(m_edge, m, Vector3.ZERO, crest)
			band.scale = Vector3(0.17 * k, 0.6 * k, 0.17 * k)
			for i in 5:
				var a := TAU * i / 5.0
				_spike(crest, 0.045 * k, 0.2 * k, Vector3(cos(a) * 0.16 * k, 0.1 * k, sin(a) * 0.16 * k), m)
			return crest
		3:   # 고리 두른: 허리에 두른 빛 고리
			var hoop := _mi(m_edge, m, Vector3(0.0, 0.46, 0.0), deco)
			hoop.scale = Vector3(0.6, 0.9 * k, 0.6)
			hoop.rotation.x = 0.18
		4:   # 등불 든: 옆에 띄운 등불
			var lamp := _mi(m_star, m, Vector3(0.44, 0.8, 0.16), deco)
			lamp.scale = Vector3.ONE * 0.36 * k
			_mi(m_halo, gold_halo_mat, Vector3(0.44, 0.8, 0.16), deco).scale = Vector3.ONE * 0.7 * k
		5:   # 수정 박힌: 머리 위와 어깨에 박힌 수정
			var crest := Node3D.new()
			crest.position = Vector3(0.0, top, 0.0)
			deco.add_child(crest)
			_spike(crest, 0.09 * k, 0.4 * k, Vector3(0.0, 0.16 * k, 0.0), m)
			for sgn: float in [-1.0, 1.0]:
				var shard := _spike(deco, 0.065 * k, 0.32 * k, Vector3(sgn * 0.4, 0.8, 0.0), m)
				shard.rotation.z = -sgn * 0.5
			return crest
		_:   # 날개 단: 등 뒤로 펼친 날개
			for sgn: float in [-1.0, 1.0]:
				var wing := _spike(deco, 0.2 * k, 0.72 * k, Vector3(sgn * 0.56, 0.84, -0.12), m)
				wing.scale.z *= 0.22
				wing.rotation.z = -sgn * 1.15
	return null


## 뾰족한 꾸밈 하나(밑면 반지름 r, 높이 h, 가운데가 pos).
func _spike(parent: Node3D, r: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := _mi(m_spike, m, pos, parent)
	mi.scale = Vector3(r, h, r)
	return mi


# ---- 직접 조작(방치형)

func _input_hand(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			hand_throw()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			hand_throw()
		KEY_Q:
			hand_fervor()
		KEY_W, KEY_UP:
			hand_jump()


## 직접 던지기: 자동으로 던지는 것과 따로, 누를 때마다 눈덩이를 한 번 더 던진다.
## 한 번의 피해는 "자동이 HAND_TAP_CD 초 동안 던지는 양 × HAND_TAP" 이라서, 던지는 속도를 아무리 올려도 비율이 그대로다.
func hand_throw() -> bool:
	if not idle or phase != Phase.PLAYING or not fire_on or hand_cd > 0.0:
		return false
	hand_cd = HAND_TAP_CD
	hand_taps += 1
	_throw(HAND_TAP * HAND_TAP_CD / _ball_gap(_lv("rapid")), true)
	return true


## 기합: 잠깐 동안 모든 피해가 커진다. 보스가 나왔을 때 맞춰 쓰면 좋다.
func hand_fervor() -> bool:
	if not idle or phase != Phase.PLAYING or fervor_cd > 0.0:
		return false
	fervor_t = HAND_FERVOR_SECS
	fervor_cd = HAND_FERVOR_CD
	popup(Vector3(px, py + 5.0, PLAYER_Z), "기합!", GOLD, 84)
	flash(Color(1.0, 0.85, 0.4), 0.18)
	_snd("power", 1.2, -4.0)
	return true


## 점프: 자동으로는 뛰지 않는다. 바닥을 훑는 보스의 공격(눈사태 · 쓸기 · 눈덩이)은 직접 뛰어야 넘는다.
func hand_jump() -> bool:
	if not idle or phase != Phase.PLAYING or not on_ground:
		return false
	jump_buf = 0.15
	return true


func best_score() -> int:
	return int(shell.best(id)) if shell else 0


func _repower() -> void:
	power = meta.atk() * (1.0 + card_power)


func _earn(coin: float, pass_xp: float) -> void:
	var c := coin * meta.coin_mult()
	run_coins += c
	idle_earn += c
	idle_pass += pass_xp
	meta.add_coins(c)
	meta.add_pass(pass_xp)


## 작업실에서 뭔가 사거나 갈아입은 뒤: 바뀐 값을 지금 판에도 바로 적용한다.
func _meta_changed() -> void:
	_repower()
	_apply_skin()
	_apply_pet()
	if phase == Phase.PLAYING:
		_refresh_chips()
		_update_hud()
	elif phase == Phase.TITLE:
		_show_title()


func _apply_skin() -> void:
	var tint: Color = meta.SKINS[meta.skin()]["tint"]
	var over: Material = null
	if tint.a > 0.01:
		if skin_mat == null:
			skin_mat = StandardMaterial3D.new()
			skin_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			skin_mat.emission_enabled = true
			skin_mat.roughness = 0.5
		skin_mat.albedo_color = tint
		skin_mat.emission = Color(tint.r, tint.g, tint.b)
		skin_mat.emission_energy_multiplier = 0.35
		over = skin_mat
	for n in player.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = over


## 만난 펫은 분대가 되어 산타 양옆에 선다(가장 새로운 세대부터 meta.SQUAD_MAX 마리).
## 원래 있던 네 마리는 3D 모형으로, 새 세대 펫은 만들어 낸 그림을 세워서 보여 준다.
func _apply_pet() -> void:
	var want: Array[String] = meta.squad()
	var have: Array[String] = []
	for n in squad:
		have.append(str(n.get_meta("pet")))
	if want == have:
		return
	for n in squad:
		n.queue_free()
	squad.clear()
	for k in want:
		var p: Dictionary = meta.pet_info(k)
		var n := Node3D.new()
		n.set_meta("pet", k)
		n.set_meta("t", randf())
		n.position = Vector3(px, 0.0, PLAYER_Z + 0.5)
		add_child(n)
		if p.has("model"):
			model(n, str(p["model"]), Vector3.ZERO, 180.0, float(p["scale"]))
		else:
			var sp := Sprite3D.new()
			sp.texture = meta.Endless.texture(p["art"], 192)
			sp.pixel_size = 0.0095
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.shaded = false
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp.position = Vector3(0.0, 0.95, 0.0)
			n.add_child(sp)
		_mi(m_halo, gold_halo_mat, Vector3(0.0, 0.8, 0.0), n).scale = Vector3.ONE * 2.2
		squad.append(n)


## 펫, 저절로 차는 하트, 가끔 저장.
func _tick_meta(delta: float) -> void:
	# 분대: 펫마다 제 박자로 눈덩이를 던진다(루돌프는 더 세고 빠르게)
	for n in squad:
		if not fire_on:
			break
		var k := str(n.get_meta("pet"))
		var left := float(n.get_meta("t")) - delta
		if left <= 0.0:
			var th: Array = meta.pet_throw(k)   # [간격, 피해 배수]
			left = float(th[0]) / meta.boost_mult("rate")
			var b := Ball.new()
			b.node = _mi(m_ball, ball_mat, n.position + Vector3(0.0, 1.6, -0.6))
			b.vel = Vector3(0.0, 1.2, -BALL_SPEED)
			b.dmg = _ball_dmg(_lv("big")) * float(th[1])
			b.r = 0.42
			b.knock = 4.0
			balls.append(b)
		n.set_meta("t", left)
	if false:
		gift_pet_t += delta
		if gift_pet_t >= 42.0 - 3.0 * meta.pet_lv("gift"):
			gift_pet_t = 0.0
			_heal(1, "선물 요정")
	if false:
		regen_t += delta
		if regen_t >= maxf(15.0, 39.0 - 3.0 * _ev("cocoa")):
			regen_t = 0.0
			_heal(1, "코코아")
	# 자동 강화: 0.5초에 하나씩
	auto_up_t -= delta
	if auto_up_t <= 0.0:
		auto_up_t = 0.5
		var got: String = meta.auto_step()
		if got != "":
			_repower()
			popup(Vector3(px, py + 5.0, PLAYER_Z), "자동 강화: %s" % got, GOLD, 60)
			if shop.visible:
				shop.refresh()
	if idle and phase == Phase.PLAYING:
		idle_rate_t += delta
		if idle_rate_t >= 60.0:
			meta.note_idle_rate(idle_earn / idle_rate_t, idle_pass / idle_rate_t)
			idle_earn = 0.0
			idle_pass = 0.0
			idle_rate_t = 0.0
	save_t += delta
	if save_t >= 15.0:
		save_t = 0.0
		if idle:
			meta.d["idle_time"] = int(Time.get_unix_time_from_system())
		meta.save()


func _heal(n: int, who: String) -> void:
	if lives >= max_lives:
		return
	lives = mini(lives + n, max_lives)
	popup(Vector3(px, py + 5.0, PLAYER_Z), "%s  하트 +%d" % [who, n], RED, 72)
	_snd("power", 1.4, -8.0)


# ---- 방치형

func _begin_idle() -> void:
	stage = Stages.resume(int(meta.d["idle_stage"]))
	boss_no = _di() - 1
	bot_skill = 0.8
	_enter_zone(false)
	# 예전에 가 본 단계에서 이어 하므로, 그만큼의 카드는 미리 골라 둔다(깊이로 센다)
	for i in meta.up("start") + (_di() - 1) * 4:
		_auto_card()
	level = 1 + (_di() - 1) * 4
	var got: int = meta.take_offline()
	meta.save()
	if got > 0:
		banner("자리를 비운 동안 코인 %d 을(를) 벌었습니다!" % got, GOLD, 4.0)
	elif theme.is_empty():
		banner("%d단계" % stage, ICE, 1.8)
	else:
		banner("%d단계   ·   %s" % [stage, theme["name"]], ICE, 2.4)
	if got > 0 and not meta.offline_owned():
		hint("꺼 둔 동안은 벌던 속도의 절반만 쌓입니다. 작업실(B)의 '꺼도 진행'을 열면 켜 둔 것과 같은 속도로 법니다.", 8.0)
	else:
		hint("방치형 RPG 버전입니다. 산타가 알아서 싸우고, Space(직접 던지기) · Q(기합) · W(점프)로 거들면 더 빨리 뚫습니다. B 는 작업실.", 8.0)
	_start_fire()


func _auto_card() -> void:
	card_keys = _draw_cards()
	_apply(card_keys[_bot_choice()])


## 방치형에서 쓰러졌을 때: 싸움터를 비우고 한 단계 물러나 다시 시작한다.
func _idle_retreat() -> void:
	retreat_due = false
	retreats += 1
	for f in foes:
		if not f.dead and is_instance_valid(f.node):
			f.node.queue_free()
		f.dead = true
	foes.clear()
	for h in hazards:
		_haz_free(h)
	hazards.clear()
	boss = null
	boss_state = ""
	boss_acts.clear()
	charge_haz = null
	stage = Stages.back(stage)
	boss_no = _di() - 1
	stage_t = 0.0
	warned = false
	lives = max_lives
	_enter_zone(false)
	banner("쓰러졌습니다…  %d단계에서 다시 싸웁니다" % stage, RED, 2.6)
	hint("눈사람이 너무 단단합니다…  B 작업실의 부스트(공격력 ×2)로 뚫어 보세요.", 5.0)


# ---- 작업실

func can_start() -> bool:
	return phase == Phase.TITLE


## 대기실의 "출격" 단추.
func lobby_start() -> void:
	shop.close()
	start()


func toggle_shop() -> void:
	if shop.visible:
		shop.close()
		card_wait = maxf(card_wait, 0.3)
	else:
		meta.save()
		shop.open()
	sfx("click")


func can_buy_card() -> bool:
	return phase == Phase.PLAYING and not idle


func card_cost() -> int:
	return roundi(150.0 * pow(1.5, cards_bought))


func buy_card() -> bool:
	if not can_buy_card() or meta.coins() < card_cost():
		return false
	meta.add_coins(-float(card_cost()))
	cards_bought += 1
	pending.append("shop")
	meta.save()
	return true


func after_reset() -> void:
	shop.close()
	if shell:
		shell.toast("처음부터 다시 시작합니다!")
		shell.start_game.call_deferred(id, false)   # 대기 마을로


func after_rebirth() -> void:
	shop.close()
	if shell:
		shell.toast("환생했습니다!  환생 별 %d개" % int(meta.d["stars"]))
		shell.start_game.call_deferred(id, false)   # 대기 마을로


func _unhandled_input(event: InputEvent) -> void:
	if backdrop:
		return
	if shop != null and not paused:
		if event is InputEventKey and event.pressed and not event.echo:
			var key: Key = event.physical_keycode
			if shop.visible:
				match key:
					KEY_B, KEY_ESCAPE:
						toggle_shop()
					KEY_Q:
						shop.step_tab(-1)
					KEY_E:
						shop.step_tab(1)
				get_viewport().set_input_as_handled()
				return
			if key == KEY_B and not choosing:
				toggle_shop()
				return
			if phase == Phase.OVER and (key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER):
				# 판이 끝나면 곧바로 다시 싸우지 않고 대기 마을로 돌아간다
				if clock - _over_clock > OVER_WAIT and shell:
					shell.start_game.call_deferred(id, false)
				return
			if phase == Phase.TITLE and hub_root != null and (key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_E):
				_hub_use()
				return
			if phase == Phase.TITLE and hub_root != null and key == KEY_SPACE:
				if on_ground:
					on_ground = false
					pvy = JUMP_V
					_snd("jump", 1.0, -6.0)
					play_anim(player, "Jump", "Idle")
					hub_walk = false
				return
			if key == KEY_F and phase == Phase.PLAYING and not choosing:
				_cycle_speed()
				return
			if key == KEY_V and phase == Phase.TITLE:
				_toggle_mode()
				return
		elif shop.visible:
			return
		elif (phase == Phase.TITLE and hub_root != null or phase == Phase.OVER) and event is InputEventMouseButton:
			return   # 대기 마을에서는 클릭으로 시작하지 않는다
	super._unhandled_input(event)


# ---- 빠르기(보석으로 여는 ×2 · ×3). F 로 바꾼다.

func _apply_speed() -> void:
	if phase == Phase.PLAYING and not paused:
		Engine.time_scale = float(meta.speed_now())


func _cycle_speed() -> void:
	if meta.speed_max() <= 1:
		hint("빠르기 조절은 B 작업실의 강화 탭에서 보석으로 엽니다.", 3.5)
		return
	meta.d["speed"] = meta.speed_now() % meta.speed_max() + 1
	meta.save()
	_apply_speed()
	banner("빠르기 ×%d" % meta.speed_now(), ICE, 1.0)


# ================================================================ 대기 마을
# 판을 시작하기 전, 산타가 자유롭게 걸어 다니는 곳. 가게 앞에 서서 Space 를 누르면 그 탭이 열린다.

const HUB_SPOTS := [
	# [x, z, 모형, 크기, 이름, 탭(-1 출격 · -2 버전 바꾸기)]
	[0.0, -7.5, "sled-long", 2.2, "출격!", -1],
	[-10.5, 2.5, "present-a-cube", 3.0, "강화", 1],
	[-10.5, -3.0, "present-b-rectangle", 3.0, "장비 뽑기", 2],
	[-7.0, -8.0, "reindeer", 1.8, "펫 뽑기", 3],
	[7.0, -8.0, "snowman-hat", 2.2, "스킨", 4],
	[10.5, -3.0, "present-a-round", 3.0, "보석 상점", 10],
	[10.5, 2.5, "lantern", 2.2, "배수 부스트", 9],
	[-11.5, 7.5, "candy-cane-red", 4.0, "환생", 5],
	[0.0, 9.5, "snow-pile", 2.4, "버전 바꾸기", -2],
	[11.5, 7.5, "present-a-rectangle", 2.6, "내 정보", 0],
]


func _build_hub() -> void:
	hub_root = Node3D.new()
	add_child(hub_root)
	for s: Array in HUB_SPOTS:
		var pos := Vector3(float(s[0]), 0.0, float(s[1]))
		_build_stall(pos, str(s[2]), float(s[3]), int(s[5]))
		var l := Label3D.new()
		l.font = font
		l.font_size = 30
		l.fixed_size = true
		l.pixel_size = 0.0011
		l.outline_size = 12
		l.outline_modulate = Color(0.03, 0.05, 0.14)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = pos + Vector3(0.0, 4.6, 0.0)
		hub_root.add_child(l)
		hub_spots.append({"pos": pos, "name": str(s[4]), "tab": int(s[5]), "label": l})
	_show_title()
	hint("대기 마을입니다.  W A S D 이동 · Space 점프 · 가게 앞에서 E.  출격 문에서 E 를 누르면 싸우러 갑니다.", 8.0)


func _hub_tick(delta: float) -> void:
	if hub_boxed:
		hub_boxed = false
		_hide_box()   # 공통 제목 상자는 쓰지 않는다
	var v := Vector2.ZERO
	if not shop.visible and not paused and not auto:
		v = Vector2(axis_x(), -axis_y())
	if v.length() > 1.0:
		v = v.normalized()
	var speed := 10.0 * meta.speed()
	px = clampf(px + v.x * speed * delta, -12.0, 12.0)
	hub_z = clampf(hub_z + v.y * speed * delta, -9.0, 10.5)
	if not on_ground:
		py += pvy * delta
		pvy -= GRAVITY * delta
		if py <= 0.0:
			py = 0.0
			on_ground = true
			hub_walk = false
	player.position = Vector3(px, py, hub_z)
	if v.length() > 0.1:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(v.x, v.y), minf(delta * 12.0, 1.0))
	var walking := v.length() > 0.1
	if on_ground and walking != hub_walk:
		hub_walk = walking
		play_anim(player, "Walk" if walking else "Idle", "", 1.6)
	# 가장 가까운 가게
	var near := -1
	var best := 3.2 * 3.2
	for i in hub_spots.size():
		var p: Vector3 = hub_spots[i]["pos"]
		var d2 := (p.x - px) * (p.x - px) + (p.z - hub_z) * (p.z - hub_z)
		if d2 < best:
			best = d2
			near = i
	if near != hub_near:
		hub_near = near
		for i in hub_spots.size():
			var l: Label3D = hub_spots[i]["label"]
			if i == near:
				l.text = "▼ E 키\n%s" % hub_spots[i]["name"]
				l.modulate = GOLD
			else:
				l.text = str(hub_spots[i]["name"])
				l.modulate = Color(0.85, 0.9, 1.0)


func _hub_use() -> void:
	if hub_near < 0 or hub_near >= hub_spots.size():
		hint("가게 앞으로 걸어가서 E 를 누르세요.  출격 문에서 E 를 누르면 싸우러 갑니다.", 3.0)
		return
	var tab := int(hub_spots[hub_near]["tab"])
	if tab == -1:
		start()
	elif tab == -2:
		_toggle_mode()
		hint("방치형 RPG 버전: 산타가 알아서 싸웁니다." if idle else "액션 버전: 직접 움직이며 싸웁니다.", 3.5)
	else:
		shop.tab = tab
		toggle_shop()


# ---- 가게 모형: 계산대 · 기둥 · 줄무늬 차양 · 간판을 상자로 짜 맞춘다

const STALL_COLORS := {
	1: Color(0.85, 0.25, 0.22), 2: Color(0.25, 0.5, 0.9), 3: Color(0.3, 0.7, 0.35), 4: Color(0.7, 0.4, 0.85),
	10: Color(0.2, 0.75, 0.8), 9: Color(0.95, 0.65, 0.15), 5: Color(0.9, 0.45, 0.6), 0: Color(0.55, 0.6, 0.7),
}


func _block(parent: Node3D, size: Vector3, pos: Vector3, color: Color, tilt := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	var b := MeshInstance3D.new()
	b.mesh = mesh
	b.material_override = mat
	b.position = pos
	b.rotation.x = tilt
	parent.add_child(b)
	return b


func _build_stall(pos: Vector3, goods: String, goods_scale: float, tab: int) -> void:
	var s := Node3D.new()
	s.position = pos
	hub_root.add_child(s)
	var wood := Color(0.55, 0.36, 0.2)
	var dark := Color(0.36, 0.22, 0.12)
	var snow := Color(0.96, 0.98, 1.0)
	if tab == -1:
		# 출격 문: 기둥 둘에 가로대, 그 아래 썰매
		for sx: float in [-2.2, 2.2]:
			_block(s, Vector3(0.45, 4.4, 0.45), Vector3(sx, 2.2, 0.0), Color(0.85, 0.2, 0.2))
			_block(s, Vector3(0.6, 0.3, 0.6), Vector3(sx, 4.5, 0.0), snow)
			glow(s, Vector3(sx, 3.4, 0.4), 1.6, Color(1.0, 0.8, 0.4, 0.6))
		_block(s, Vector3(5.2, 0.9, 0.35), Vector3(0.0, 4.1, 0.0), Color(0.2, 0.5, 0.3))
		_block(s, Vector3(5.4, 0.22, 0.5), Vector3(0.0, 4.65, 0.0), snow)
		model(s, goods, Vector3(0.0, 0.0, -0.8), 180.0, goods_scale)
		return
	if tab == -2:
		# 표지판
		_block(s, Vector3(0.25, 2.6, 0.25), Vector3(0.0, 1.3, 0.0), dark)
		_block(s, Vector3(2.6, 1.1, 0.2), Vector3(0.0, 2.6, 0.05), wood)
		_block(s, Vector3(2.8, 0.18, 0.4), Vector3(0.0, 3.22, 0.05), snow)
		return
	var color: Color = STALL_COLORS.get(tab, Color(0.8, 0.3, 0.3))
	_block(s, Vector3(3.4, 1.1, 1.3), Vector3(0.0, 0.55, 0.3), wood)             # 계산대
	_block(s, Vector3(3.7, 0.16, 1.6), Vector3(0.0, 1.18, 0.3), Color(0.78, 0.6, 0.38))
	_block(s, Vector3(3.4, 3.0, 0.2), Vector3(0.0, 1.5, -0.9), dark)             # 뒷벽
	_block(s, Vector3(3.0, 0.14, 0.5), Vector3(0.0, 2.0, -0.6), wood)            # 선반
	for sx: float in [-1.65, 1.65]:
		_block(s, Vector3(0.2, 3.0, 0.2), Vector3(sx, 1.5, 0.95), dark)          # 앞 기둥
		_block(s, Vector3(0.2, 3.0, 0.2), Vector3(sx, 1.5, -0.9), dark)
	# 줄무늬 차양(앞으로 기울어 있다)
	for i in 6:
		_block(s, Vector3(0.66, 0.14, 2.6), Vector3(-1.65 + i * 0.66, 3.25, 0.15), color if i % 2 == 0 else snow, 0.32)
	_block(s, Vector3(4.1, 0.3, 0.2), Vector3(0.0, 2.86, 1.42), color.darkened(0.25))   # 차양 앞 단
	_block(s, Vector3(4.1, 0.2, 0.5), Vector3(0.0, 3.72, -1.05), snow)                    # 지붕 위 눈
	# 간판
	_block(s, Vector3(2.4, 0.7, 0.15), Vector3(0.0, 4.05, -0.9), color.darkened(0.45))
	# 진열한 물건과 불빛
	model(s, goods, Vector3(0.0, 1.26, 0.3), 180.0, goods_scale * 0.42)
	glow(s, Vector3(0.0, 2.3, 0.6), 2.2, Color(1.0, 0.78, 0.45, 0.45))
	omni(s, Vector3(0.0, 2.4, 0.8), Color(1.0, 0.75, 0.45), 1.6, 6.0)
