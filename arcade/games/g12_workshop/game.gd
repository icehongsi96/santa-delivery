extends Node2D
## 산타의 선물 공방 — 크리스마스 블록 퍼즐. 오락실에 끼운 판(원본: C:\테트리스\scripts\main.gd).
## 모든 그래픽은 _draw() 로 직접 그린다(외부 이미지 없음).
## 원본과 다른 점: 최고 기록·배경음악·소리 끄기·전체 화면·메뉴 복귀를 오락실 껍데기(shell)에 맡기고,
## 개발용 자동 점검 대신 오락실 검증 도구가 쓰는 자동 플레이(auto)를 넣었다.

const BgScript := preload("res://games/g12_workshop/background.gd")
const SfxScript := preload("res://games/g12_workshop/sfx.gd")

# ---- 오락실 껍데기와의 약속
var shell: Node
var id := "g12_workshop"
var info := {}
var quick := false      # 제목 화면을 건너뛰고 바로 시작
var auto := false       # 자동 플레이(검증용)
var phase: int:         # 0 제목 · 1 진행 · 2 결과
	get:
		return 0 if state == St.TITLE else (2 if state == St.GAMEOVER else 1)
var paused: bool:
	get:
		return state == St.PAUSED

const COLS := 10
const ROWS := 22          # 위쪽 2줄은 화면 밖 대기 공간
const HIDDEN := 2
const CELL := 32.0
const BOARD_POS := Vector2(480.0, 56.0)
const BOARD_W := COLS * CELL
const BOARD_H := (ROWS - HIDDEN) * CELL
const SCREEN := Vector2(1280.0, 720.0)

const LOCK_DELAY := 0.5
const MAX_LOCK_RESETS := 15
const CLEAR_TIME := 0.32
const SANTA_TIME := 1.5
const FEVER_TIME := 12.0
const FREEZE_TIME := 8.0
const DAS := 0.15
const ARR := 0.03
const GIFT_CHANCE := 0.22
const OVER_WAIT := 1.2     # 결과 화면에서 다시 시작을 받기까지 기다리는 시간(초)

# 그림판(묶어 그리기용): 한 조각의 크기와 간격, 한 줄의 조각 수, 조각 번호
const TILE := 96.0
const TILE_PITCH := 104.0
const TILE_COLS := 12
const TILE_SPARK := 10
const TILE_DISK := 11
const TILE_WHITE := 22

enum St { TITLE, PLAYING, CLEARING, SANTA, PAUSED, GAMEOVER }
enum Gift { RUDOLPH, STAR, FREEZE, CANDY, FIRE }

const K_SNOW := 8
const K_ICE := 9
const K_CRACK := 10

const SHAPES := [
	[],
	[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
]
const BOX := [0, 4, 2, 3, 3, 3, 3, 3]
const KICKS := [
	Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2),
]
const LINE_SCORE := [0, 100, 300, 500, 800]
const LINE_NAME := ["", "한 줄!", "두 줄!", "세 줄!", "징글벨!!"]
const LIGHT_COLORS := [
	Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 1.0),
	Color(0.5, 1.0, 0.5), Color(1.0, 0.5, 0.9),
]

# ---- 리소스
var font: SystemFont
var palette: Array[Color] = []
var cell_styles: Array[StyleBoxFlat] = []
var sb_hi: StyleBoxFlat
var sb_ghost: StyleBoxFlat
var sb_board: StyleBoxFlat
var sb_panel: StyleBoxFlat
var sb_bar: StyleBoxFlat
var rots: Array = []      # rots[종류][회전] = 칸 목록
var bg: Node2D
var snow_front: Node2D
var sfx: Node

# ---- 게임 상태
var state: int = St.TITLE
var grid: Array = []
var gifts: Array = []
var bag: Array[int] = []
var queue: Array = []     # [종류, 선물 칸 번호(-1 = 없음)]
var has_piece := false
var cur_type := 0
var cur_rot := 0
var cur_x := 0
var cur_y := 0
var cur_gift := -1
var hold_type := 0
var hold_gift := -1
var hold_used := false

var score := 0
var best := 0
var new_best := false
var level := 1
var lines := 0
var combo := -1
var cheer := 0.0          # 캐럴 게이지 0..1
var fever_time := 0.0     # 산타 타임(점수 2배) 남은 시간
var freeze_time := 0.0
var blizzard := 0.0       # 눈보라 게이지 0..1
var pending_snow := 0
var storm_kick := 0.0

var fall_timer := 0.0
var lock_timer := 0.0
var lock_resets := 0
var das_dir := 0
var last_dir := 0
var das_timer := 0.0
var arr_timer := 0.0

var clear_rows: Array[int] = []
var clear_timer := 0.0
var santa_timer := 0.0
var santa_x := 0.0
var santa_col := -1
var gift_queue: Array[Vector2] = []
var over_timer := 0.0

# ---- 연출
var t := 0.0
var shake := 0.0
var particles: Array = []
var popups: Array = []

# ---- 자동 플레이(검증용)
var bot_wait := 0.0
var bot_pieces := 0
var play_time := 0.0      # 이번 판에서 흐른 시간(초)
var resume_state: int = St.PLAYING   # 일시정지를 풀 때 돌아갈 상태

# ---- 묶어 그리기(아래 "묶어 그리기" 참고)
var atlas: ImageTexture
var atlas_vp: SubViewport
var atlas_wait := 0
var atlas_styles: Array[StyleBoxFlat] = []
var atlas_hi: StyleBoxFlat
var white_src := Rect2()
var no_uv := PackedVector2Array()


## 그림판을 그려 주는 작은 화면 속 노드.
class AtlasPainter extends Node2D:
	var game: Node

	func _draw() -> void:
		game.call("_paint_atlas", self)


func _ready() -> void:
	randomize()
	_build_rotations()
	_build_styles()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_start_atlas()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Noto Sans CJK KR", "Noto Sans KR", "Apple SD Gothic Neo", "NanumGothic"])
	font.font_weight = 700
	bg = BgScript.new()
	bg.z_index = -10
	add_child(bg)
	snow_front = BgScript.new()
	snow_front.set("front", true)
	snow_front.z_index = 10
	add_child(snow_front)
	sfx = SfxScript.new()
	add_child(sfx)
	_load_best()
	_reset_board()
	if quick:
		_new_game()


## 제목 화면에서 게임을 시작한다(검증 도구도 이 함수를 부른다).
func start() -> void:
	if state == St.TITLE:
		_new_game()


# =================================================================== 준비

func _build_rotations() -> void:
	rots = [[]]
	for tp in range(1, 8):
		var n: int = BOX[tp]
		var cells: Array = SHAPES[tp].duplicate()
		var per: Array = []
		for r in 4:
			per.append(cells)
			var nxt: Array = []
			for c: Vector2i in cells:
				nxt.append(Vector2i(n - 1 - c.y, c.x))
			cells = nxt
		rots.append(per)


func _build_styles() -> void:
	palette = [
		Color.BLACK,
		Color("f3efe6"),  # 1 지팡이 사탕
		Color("f2b632"),  # 2 금빛 포장지
		Color("b8457e"),  # 3 산딸기색
		Color("2e9d5a"),  # 4 전나무색
		Color("d93a3a"),  # 5 산타 빨강
		Color("2f7fc4"),  # 6 겨울 파랑
		Color("b9733c"),  # 7 진저브레드
		Color("eaf2fb"),  # 8 눈
		Color(0.62, 0.86, 0.98, 0.9),   # 9 얼음
		Color(0.55, 0.78, 0.93, 0.85),  # 10 금 간 얼음
	]
	cell_styles = []
	for i in palette.size():
		var sb := StyleBoxFlat.new()
		sb.bg_color = palette[i]
		sb.set_corner_radius_all(6)
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 2
		sb.border_width_bottom = 4
		sb.border_color = palette[i].darkened(0.32)
		cell_styles.append(sb)
	sb_hi = StyleBoxFlat.new()
	sb_hi.bg_color = Color(1, 1, 1, 0.28)
	sb_hi.set_corner_radius_all(3)
	sb_ghost = StyleBoxFlat.new()
	sb_ghost.draw_center = false
	sb_ghost.set_border_width_all(2)
	sb_ghost.border_color = Color(1, 1, 1, 0.42)
	sb_ghost.set_corner_radius_all(6)
	sb_board = StyleBoxFlat.new()
	sb_board.bg_color = Color(0.03, 0.05, 0.14, 0.86)
	sb_board.set_corner_radius_all(10)
	sb_board.set_border_width_all(3)
	sb_board.border_color = Color(0.78, 0.9, 1.0, 0.9)
	sb_panel = StyleBoxFlat.new()
	sb_panel.bg_color = Color(0.05, 0.08, 0.2, 0.74)
	sb_panel.set_corner_radius_all(12)
	sb_panel.set_border_width_all(2)
	sb_panel.border_color = Color(0.7, 0.85, 1.0, 0.5)
	sb_bar = StyleBoxFlat.new()
	sb_bar.bg_color = Color(0.0, 0.02, 0.08, 0.8)
	sb_bar.set_corner_radius_all(6)
	sb_bar.set_border_width_all(1)
	sb_bar.border_color = Color(1, 1, 1, 0.25)


func _empty_row() -> Array:
	var a: Array = []
	a.resize(COLS)
	a.fill(0)
	return a


func _reset_board() -> void:
	grid = []
	gifts = []
	for r in ROWS:
		grid.append(_empty_row())
		gifts.append(_empty_row())


## 최고 기록은 오락실 저장 파일에서 읽고, 판이 끝나면 껍데기에 넘긴다.
func _load_best() -> void:
	best = int(shell.best(id)) if shell else 0


func _new_game() -> void:
	_reset_board()
	bag = []
	queue = []
	hold_type = 0
	hold_gift = -1
	hold_used = false
	score = 0
	level = 1
	lines = 0
	combo = -1
	cheer = 0.0
	fever_time = 0.0
	freeze_time = 0.0
	blizzard = 0.0
	pending_snow = 0
	storm_kick = 0.0
	das_dir = 0
	particles = []
	popups = []
	gift_queue = []
	clear_rows = []
	new_best = false
	play_time = 0.0
	bot_pieces = 0
	bot_wait = 0.4
	state = St.PLAYING
	if shell:
		shell.pause_music(false)
		shell.play_game_music(id)
	_spawn_next()
	_popup("메리 크리스마스!", _board_center() - Vector2(0, 60), Color(1, 0.9, 0.5), 34)
	sfx.call("play", "level")


# =================================================================== 블록

func _cells(tp: int, rot: int) -> Array:
	return rots[tp][rot]


func _collides(tp: int, rot: int, x: int, y: int) -> bool:
	for c: Vector2i in _cells(tp, rot):
		var cx := x + c.x
		var cy := y + c.y
		if cx < 0 or cx >= COLS or cy >= ROWS:
			return true
		if cy >= 0 and int(grid[cy][cx]) != 0:
			return true
	return false


func _next_from_bag() -> Array:
	if bag.is_empty():
		bag = [1, 2, 3, 4, 5, 6, 7]
		bag.shuffle()
	var tp: int = bag.pop_back()
	var g := -1
	if randf() < GIFT_CHANCE:
		g = randi() % 4
	return [tp, g]


func _spawn_next() -> void:
	while pending_snow > 0:
		pending_snow -= 1
		_push_snow_row()
		if state == St.GAMEOVER:
			return
	while queue.size() < 4:
		queue.append(_next_from_bag())
	var nx: Array = queue.pop_front()
	queue.append(_next_from_bag())
	hold_used = false
	_spawn_piece(int(nx[0]), int(nx[1]))


func _spawn_piece(tp: int, gift_idx: int) -> void:
	cur_type = tp
	cur_gift = gift_idx
	cur_rot = 0
	var n: int = BOX[tp]
	cur_x = int((COLS - n) / 2.0)
	cur_y = 0
	fall_timer = 0.0
	lock_timer = 0.0
	lock_resets = 0
	has_piece = true
	if _collides(cur_type, cur_rot, cur_x, cur_y):
		has_piece = false
		_game_over()


func _touch_lock() -> void:
	if lock_resets < MAX_LOCK_RESETS:
		lock_timer = 0.0
		lock_resets += 1


func _try_move(dx: int) -> bool:
	if not has_piece or _collides(cur_type, cur_rot, cur_x + dx, cur_y):
		return false
	cur_x += dx
	_touch_lock()
	sfx.call("play", "move")
	return true


func _try_rotate(dir: int) -> void:
	if not has_piece or cur_type == 2:
		return
	var nr := (cur_rot + dir + 4) % 4
	for k: Vector2i in KICKS:
		if not _collides(cur_type, nr, cur_x + k.x, cur_y + k.y):
			cur_rot = nr
			cur_x += k.x
			cur_y += k.y
			_touch_lock()
			sfx.call("play", "rotate")
			return


func _ghost_y() -> int:
	var gy := cur_y
	while not _collides(cur_type, cur_rot, cur_x, gy + 1):
		gy += 1
	return gy


func _hard_drop() -> void:
	if not has_piece:
		return
	var gy := _ghost_y()
	var d := gy - cur_y
	score += d * 2
	# 낙하 궤적 반짝이
	for c: Vector2i in _cells(cur_type, cur_rot):
		for yy in range(cur_y + c.y, gy + c.y, 2):
			if yy >= HIDDEN:
				_emit(_cell_pos(cur_x + c.x, yy) + Vector2(CELL * 0.5, CELL * 0.5), Vector2(randf_range(-10, 10), randf_range(-40, -10)), Color(1, 1, 1, 0.5), 2.0, 0.3, 0)
	cur_y = gy
	shake = maxf(shake, 5.0)
	sfx.call("play", "drop")
	_lock_piece(true)


func _hold() -> void:
	if not has_piece or hold_used:
		return
	var tp := cur_type
	var g := cur_gift
	sfx.call("play", "hold")
	if hold_type == 0:
		hold_type = tp
		hold_gift = g
		has_piece = false
		_spawn_next()
	else:
		var ht := hold_type
		var hg := hold_gift
		hold_type = tp
		hold_gift = g
		_spawn_piece(ht, hg)
	hold_used = true


func _lock_piece(silent: bool = false) -> void:
	var cells: Array = _cells(cur_type, cur_rot)
	var above := true
	for i in cells.size():
		var c: Vector2i = cells[i]
		var cx := cur_x + c.x
		var cy := cur_y + c.y
		if cy < 0:
			continue
		if cy >= HIDDEN:
			above = false
		grid[cy][cx] = cur_type
		gifts[cy][cx] = 1 if i == cur_gift else 0
		if cy >= HIDDEN:
			_emit(_cell_pos(cx, cy) + Vector2(CELL * 0.5, CELL), Vector2(randf_range(-40, 40), randf_range(-30, 0)), Color(1, 1, 1, 0.7), 2.5, 0.35, 2)
	has_piece = false
	if not silent:
		sfx.call("play", "lock")
	if above:
		_game_over()
		return
	_after_lock()


func _after_lock() -> void:
	clear_rows = []
	for r in ROWS:
		var full := true
		for c in COLS:
			if int(grid[r][c]) == 0:
				full = false
				break
		if full:
			clear_rows.append(r)
	if clear_rows.is_empty():
		combo = -1
		_spawn_next()
		return
	state = St.CLEARING
	clear_timer = CLEAR_TIME
	sfx.call("play", "clear%d" % mini(clear_rows.size(), 4))
	shake = maxf(shake, 2.0 + clear_rows.size() * 2.0)
	for r in clear_rows:
		if r < HIDDEN:
			continue
		for c in COLS:
			var col: Color = palette[int(grid[r][c])]
			var p := _cell_pos(c, r) + Vector2(CELL * 0.5, CELL * 0.5)
			for i in 3:
				_emit(p, Vector2(randf_range(-160, 160), randf_range(-220, 40)), col.lerp(Color.WHITE, randf() * 0.6), randf_range(3.0, 6.0), randf_range(0.5, 1.0), 1)


# =================================================================== 줄 지우기

## 줄 하나를 지운다. 얼음(K_ICE)이 있는 줄은 통째로 사라지지 않고
## 얼음만 금이 간 채 남는다. 지워진 선물 칸은 gift_queue 에 쌓인다.
func _clear_row(r: int, force: bool = false) -> void:
	var has_ice := false
	if not force:
		for c in COLS:
			if int(grid[r][c]) == K_ICE:
				has_ice = true
				break
	for c in COLS:
		if int(gifts[r][c]) != 0:
			gift_queue.append(_cell_pos(c, maxi(r, HIDDEN)) + Vector2(CELL * 0.5, CELL * 0.5))
	if has_ice:
		for c in COLS:
			grid[r][c] = K_CRACK if int(grid[r][c]) == K_ICE else 0
			gifts[r][c] = 0
	else:
		grid.remove_at(r)
		gifts.remove_at(r)
		grid.insert(0, _empty_row())
		gifts.insert(0, _empty_row())


func _mult() -> int:
	return 2 if fever_time > 0.0 else 1


func _add_lines(n: int) -> void:
	lines += n
	var nl := 1 + int(lines / 10.0)
	if nl > level:
		level = nl
		_popup("레벨 %d" % level, _board_center() - Vector2(0, 110), Color(0.6, 1.0, 0.8), 40)
		sfx.call("play", "level")
		for i in 40:
			_emit(_board_center() + Vector2(randf_range(-150, 150), -110), Vector2(randf_range(-120, 120), randf_range(-200, 60)), LIGHT_COLORS[i % LIGHT_COLORS.size()], randf_range(3, 6), randf_range(0.6, 1.2), 1)


func _finish_clear() -> void:
	var n := clear_rows.size()
	var mid_y := 0.0
	for r in clear_rows:
		mid_y += _cell_pos(0, maxi(r, HIDDEN)).y
	mid_y = mid_y / n + CELL * 0.5
	for r in clear_rows:   # 위에서 아래 순서라 인덱스가 어긋나지 않는다
		_clear_row(r)
	clear_rows = []
	combo += 1
	var gain: int = LINE_SCORE[mini(n, 4)] * level
	if combo > 0:
		gain += 50 * combo * level
	gain *= _mult()
	score += gain
	var pc := Vector2(BOARD_POS.x + BOARD_W * 0.5, mid_y)
	_popup(LINE_NAME[mini(n, 4)], pc, Color(1, 1, 1) if n < 4 else Color(1, 0.85, 0.3), 26 + n * 4)
	_popup("+%s" % _fmt(gain), pc + Vector2(0, 30), Color(1, 0.92, 0.55), 20)
	if combo > 0:
		_popup("캐럴 콤보 x%d" % (combo + 1), pc + Vector2(0, -36), Color(0.6, 0.95, 1.0), 22)
	if fever_time <= 0.0:
		var add: float = [0.0, 0.10, 0.22, 0.36, 0.55][mini(n, 4)]
		cheer = minf(1.0, cheer + add + 0.03 * maxi(combo, 0))
	blizzard = maxf(0.0, blizzard - 0.12 * n)
	_add_lines(n)
	_process_gifts()
	if _board_empty():
		score += 2000 * level * _mult()
		_popup("화이트 크리스마스!", _board_center(), Color(1, 1, 1), 38)
		sfx.call("play", "clear4")
	state = St.PLAYING
	_spawn_next()


func _board_empty() -> bool:
	for r in ROWS:
		for c in COLS:
			if int(grid[r][c]) != 0:
				return false
	return true


func _row_has_cells(r: int) -> bool:
	for c in COLS:
		if int(grid[r][c]) != 0:
			return true
	return false


func _has_ice() -> bool:
	for r in ROWS:
		for c in COLS:
			var k: int = grid[r][c]
			if k == K_ICE or k == K_CRACK:
				return true
	return false


# =================================================================== 선물 효과

func _process_gifts() -> void:
	var guard := 0
	while not gift_queue.is_empty() and guard < 24:
		guard += 1
		var pos: Vector2 = gift_queue.pop_front()
		_open_gift(pos)
	gift_queue = []
	_unstick_piece()


func _roll_gift() -> int:
	var opts: Array[int] = [Gift.STAR, Gift.CANDY, Gift.CANDY, Gift.FREEZE]
	if _row_has_cells(ROWS - 1):
		opts.append(Gift.RUDOLPH)
		opts.append(Gift.RUDOLPH)
	if _has_ice():
		opts.append(Gift.FIRE)
		opts.append(Gift.FIRE)
	return opts[randi() % opts.size()]


func _open_gift(pos: Vector2) -> void:
	sfx.call("play", "gift")
	for i in 16:
		_emit(pos, Vector2.from_angle(randf() * TAU) * randf_range(60, 220), Color(1, 0.88, 0.4).lerp(Color.WHITE, randf() * 0.5), randf_range(3, 6), randf_range(0.5, 0.9), 1)
	var label_pos := Vector2(clampf(pos.x, BOARD_POS.x + 70, BOARD_POS.x + BOARD_W - 70), pos.y - 20)
	match _roll_gift():
		Gift.RUDOLPH:
			_popup("루돌프 돌진!", label_pos, Color(1, 0.5, 0.4), 24)
			var y := _cell_pos(0, ROWS - 1).y + CELL * 0.5
			for i in 50:
				_emit(Vector2(BOARD_POS.x + randf() * BOARD_W, y), Vector2(randf_range(200, 520), randf_range(-60, 60)), Color(1, 0.4, 0.3).lerp(Color(1, 0.9, 0.5), randf()), randf_range(3, 6), randf_range(0.3, 0.7), 1)
			_clear_row(ROWS - 1, true)
			score += 100 * level * _mult()
			shake = maxf(shake, 6.0)
			_add_lines(1)
		Gift.STAR:
			_popup("별빛 가득!", label_pos, Color(1, 0.95, 0.5), 24)
			if fever_time <= 0.0:
				cheer = minf(1.0, cheer + 0.4)
		Gift.FREEZE:
			_popup("시간 얼림!", label_pos, Color(0.6, 0.9, 1.0), 24)
			freeze_time = FREEZE_TIME
			sfx.call("play", "freeze")
		Gift.CANDY:
			var g := 500 * level * _mult()
			score += g
			_popup("사탕 보너스 +%s" % _fmt(g), label_pos, Color(1, 0.6, 0.8), 24)
		Gift.FIRE:
			_popup("따뜻한 난로!", label_pos, Color(1, 0.7, 0.3), 24)
			for r in ROWS:
				for c in COLS:
					var k: int = grid[r][c]
					if k == K_ICE or k == K_CRACK:
						grid[r][c] = K_SNOW
						if r >= HIDDEN:
							for i in 4:
								_emit(_cell_pos(c, r) + Vector2(CELL * 0.5, CELL * 0.5), Vector2(randf_range(-60, 60), randf_range(-120, -20)), Color(1, 0.6, 0.2, 0.9), randf_range(2, 5), randf_range(0.4, 0.8), 0)


## 줄이 내려앉은 뒤 조작 중인 블록이 겹치면 위로 빼 준다.
func _unstick_piece() -> void:
	if not has_piece:
		return
	var n := 0
	while _collides(cur_type, cur_rot, cur_x, cur_y) and n < ROWS:
		cur_y -= 1
		n += 1


# =================================================================== 산타 타임 / 눈보라

func _activate_santa() -> void:
	if state != St.PLAYING or cheer < 1.0:
		return
	cheer = 0.0
	state = St.SANTA
	santa_timer = 0.0
	santa_col = -1
	santa_x = BOARD_POS.x - 300.0
	gift_queue = []
	sfx.call("play", "santa")
	_popup("산타 타임!", _board_center() - Vector2(0, 40), Color(1, 0.85, 0.3), 46)


func _santa_y() -> float:
	return BOARD_POS.y + BOARD_H - CELL * 1.5 + sin(t * 9.0) * 4.0


func _update_santa(delta: float) -> void:
	santa_timer += delta
	var prog := santa_timer / SANTA_TIME
	santa_x = lerpf(BOARD_POS.x - 300.0, BOARD_POS.x + BOARD_W + 220.0, prog)
	var nose := santa_x + 120.0
	var col := mini(floori((nose - BOARD_POS.x) / CELL), COLS - 1)
	while santa_col < col:
		santa_col += 1
		for y in range(ROWS - 3, ROWS):
			var k: int = grid[y][santa_col]
			if k == 0:
				continue
			var p := _cell_pos(santa_col, y) + Vector2(CELL * 0.5, CELL * 0.5)
			for i in 5:
				_emit(p, Vector2(randf_range(-80, 260), randf_range(-240, 40)), palette[k].lerp(Color(1, 0.9, 0.5), randf()), randf_range(3, 6), randf_range(0.5, 1.0), 1)
			if int(gifts[y][santa_col]) != 0:
				gift_queue.append(p)
			grid[y][santa_col] = 0
			gifts[y][santa_col] = 0
		shake = maxf(shake, 3.0)
	# 썰매 뒤 별가루
	for i in 3:
		_emit(Vector2(santa_x - 70.0, _santa_y() + randf_range(-10, 16)), Vector2(randf_range(-160, -40), randf_range(-40, 40)), Color(1, 0.9, 0.5).lerp(Color.WHITE, randf()), randf_range(2, 5), randf_range(0.4, 0.9), 1)
	if prog >= 1.0:
		for i in 3:
			grid.remove_at(ROWS - 1)
			gifts.remove_at(ROWS - 1)
			grid.insert(0, _empty_row())
			gifts.insert(0, _empty_row())
		score += 1000 * level
		fever_time = FEVER_TIME
		blizzard = 0.0
		_add_lines(3)
		state = St.PLAYING
		_process_gifts()
		_popup("12초 동안 점수 2배!", _board_center() + Vector2(0, 10), Color(1, 0.9, 0.5), 26)


func _blizzard_period() -> float:
	return maxf(9.0, 24.0 - level * 1.3)


func _push_snow_row() -> void:
	var lost := _row_has_cells(0)
	grid.remove_at(0)
	gifts.remove_at(0)
	var row := _empty_row()
	var grow := _empty_row()
	var hole := randi() % COLS
	for c in COLS:
		row[c] = 0 if c == hole else K_SNOW
	var ice_n := 0
	if level >= 8:
		ice_n = 2
	elif level >= 4:
		ice_n = 1
	for i in ice_n:
		var c := randi() % COLS
		if c != hole:
			row[c] = K_ICE
	if randf() < 0.3:
		var c := randi() % COLS
		if c != hole:
			grow[c] = 1
	grid.append(row)
	gifts.append(grow)
	shake = maxf(shake, 7.0)
	storm_kick = 1.5
	sfx.call("play", "snow")
	for i in 30:
		_emit(Vector2(BOARD_POS.x + randf() * BOARD_W, BOARD_POS.y + BOARD_H - 6.0), Vector2(randf_range(-80, 80), randf_range(-200, -40)), Color(1, 1, 1, 0.9), randf_range(2, 5), randf_range(0.4, 0.9), 2)
	if lost:
		_game_over()


func _game_over() -> void:
	state = St.GAMEOVER
	over_timer = 0.0
	has_piece = false
	if shell:
		new_best = shell.submit_score(id, score)
		best = int(shell.best(id))
	elif score > best:
		new_best = true
		best = score
	sfx.call("play", "over")


func _set_paused(on: bool) -> void:
	if on:
		if state != St.PLAYING:
			return
		resume_state = state
		state = St.PAUSED
	else:
		if state != St.PAUSED:
			return
		state = resume_state
	if shell:
		shell.pause_music(on)


# =================================================================== 입력 / 진행

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ev := event as InputEventKey
	if not ev.pressed or ev.echo:
		return
	var k := ev.physical_keycode
	# M(소리)과 F11(전체 화면)은 오락실 껍데기가 처리한다.
	var confirm := k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE
	match state:
		St.TITLE:
			if confirm:
				_new_game()
			elif k == KEY_ESCAPE:
				shell.show_menu()
		St.GAMEOVER:
			if k == KEY_ESCAPE:
				shell.show_menu()
			elif over_timer > OVER_WAIT and (confirm or k == KEY_R):
				_new_game()
		St.PAUSED:
			if k == KEY_P or k == KEY_ESCAPE:
				_set_paused(false)
			elif k == KEY_R:
				_new_game()
			elif k == KEY_Q:
				shell.show_menu()
		St.PLAYING:
			match k:
				KEY_LEFT:
					last_dir = -1
					das_dir = -1
					das_timer = 0.0
					arr_timer = 0.0
					_try_move(-1)
				KEY_RIGHT:
					last_dir = 1
					das_dir = 1
					das_timer = 0.0
					arr_timer = 0.0
					_try_move(1)
				KEY_UP, KEY_X:
					_try_rotate(1)
				KEY_Z, KEY_CTRL:
					_try_rotate(-1)
				KEY_SPACE:
					_hard_drop()
				KEY_C, KEY_SHIFT:
					_hold()
				KEY_F, KEY_ENTER, KEY_KP_ENTER:
					_activate_santa()
				KEY_P, KEY_ESCAPE:
					_set_paused(true)


func _notification(what: int) -> void:
	# 다른 창으로 넘어가면 잠깐 멈춘다(자동 검증 중에는 창이 뒤에 있어도 계속 돈다)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == St.PLAYING and not auto \
			and not (shell and shell.is_testing()):
		_set_paused(true)


func _gravity_interval() -> float:
	return maxf(0.06, 0.85 * pow(0.84, level - 1))


func _update_das(delta: float) -> void:
	var l := Input.is_physical_key_pressed(KEY_LEFT)
	var r := Input.is_physical_key_pressed(KEY_RIGHT)
	var dir := 0
	if l and r:
		dir = last_dir
	elif l:
		dir = -1
	elif r:
		dir = 1
	if dir != das_dir:
		das_dir = dir
		das_timer = 0.0
		arr_timer = 0.0
	elif dir != 0:
		das_timer += delta
		if das_timer >= DAS:
			arr_timer += delta
			while arr_timer >= ARR:
				arr_timer -= ARR
				if not _try_move(dir):
					arr_timer = 0.0
					break


func _update_playing(delta: float) -> void:
	if fever_time > 0.0:
		fever_time = maxf(0.0, fever_time - delta)
	if freeze_time > 0.0:
		freeze_time = maxf(0.0, freeze_time - delta)
	elif level >= 2:
		var before := blizzard
		blizzard += delta / _blizzard_period()
		if before < 0.8 and blizzard >= 0.8:
			sfx.call("play", "warn")
		if blizzard >= 1.0:
			blizzard = 0.0
			pending_snow += 1
			_popup("눈보라!", _board_center() + Vector2(0, 200), Color(0.8, 0.92, 1.0), 30)
	_update_das(delta)
	if not has_piece:
		return
	var soft := Input.is_physical_key_pressed(KEY_DOWN)
	if _collides(cur_type, cur_rot, cur_x, cur_y + 1):
		fall_timer = 0.0
		lock_timer += delta
		if lock_timer >= LOCK_DELAY:
			_lock_piece()
		return
	var iv := _gravity_interval()
	if soft:
		iv = minf(iv, 0.04)
	elif freeze_time > 0.0:
		return
	fall_timer += delta
	while fall_timer >= iv and not _collides(cur_type, cur_rot, cur_x, cur_y + 1):
		fall_timer -= iv
		cur_y += 1
		if soft:
			score += 1


func _process(delta: float) -> void:
	if atlas_vp != null:
		# 그림판을 그린 작은 화면이 한 번 그려지기를 기다렸다가 그림으로 굳힌다
		atlas_wait += 1
		if atlas_wait >= 3:
			_finish_atlas()
	if auto:
		_auto_play(delta)
	if state != St.TITLE and state != St.PAUSED and state != St.GAMEOVER:
		play_time += delta
	t += delta
	shake = maxf(0.0, shake - delta * 30.0)
	storm_kick = maxf(0.0, storm_kick - delta)
	_update_particles(delta)
	_update_popups(delta)
	match state:
		St.PLAYING:
			_update_playing(delta)
		St.CLEARING:
			clear_timer -= delta
			if clear_timer <= 0.0:
				_finish_clear()
		St.SANTA:
			_update_santa(delta)
		St.GAMEOVER:
			over_timer += delta
	var storm_target := clampf((blizzard - 0.7) * 3.3, 0.0, 1.0)
	if storm_kick > 0.0:
		storm_target = 1.0
	var fever_target := 1.0 if (fever_time > 0.0 or state == St.SANTA) else 0.0
	for n: Node2D in [bg, snow_front]:
		n.set("fever", move_toward(float(n.get("fever")), fever_target, delta * 2.0))
		n.set("storm", move_toward(float(n.get("storm")), storm_target, delta * 1.5))
	queue_redraw()


# =================================================================== 파티클 / 팝업

func _emit(pos: Vector2, vel: Vector2, col: Color, size: float, life: float, kind: int) -> void:
	if particles.size() > 900:
		return
	particles.append({"p": pos, "v": vel, "c": col, "s": size, "l": life, "m": life, "k": kind})


func _update_particles(delta: float) -> void:
	var i := particles.size() - 1
	while i >= 0:
		var p: Dictionary = particles[i]
		p.l = float(p.l) - delta
		if float(p.l) <= 0.0:
			particles.remove_at(i)
		else:
			var v: Vector2 = p.v
			v.y += 420.0 * delta
			v.x *= 1.0 - delta * 1.2
			p.v = v
			p.p = Vector2(p.p) + v * delta
		i -= 1


func _popup(text: String, pos: Vector2, col: Color, size: int) -> void:
	popups.append({"t": text, "p": pos, "c": col, "s": size, "l": 1.5})


func _update_popups(delta: float) -> void:
	var i := popups.size() - 1
	while i >= 0:
		var p: Dictionary = popups[i]
		p.l = float(p.l) - delta
		p.p = Vector2(p.p) + Vector2(0, -34.0 * delta)
		if float(p.l) <= 0.0:
			popups.remove_at(i)
		i -= 1


# =================================================================== 그리기 도구

func _cell_pos(x: int, y: int) -> Vector2:
	return BOARD_POS + Vector2(x * CELL, (y - HIDDEN) * CELL)


func _board_center() -> Vector2:
	return BOARD_POS + Vector2(BOARD_W, BOARD_H) * 0.5


func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _txt(pos: Vector2, s: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = 0, ocol: Color = Color(0, 0, 0, 0.65)) -> void:
	if outline > 0:
		draw_string_outline(font, pos, s, align, width, size, outline, ocol)
	draw_string(font, pos, s, align, width, size, col)


# ---- 묶어 그리기
# draw_circle · draw_colored_polygon · draw_style_box 는 부를 때마다 그리기 호출이 하나씩 나가서,
# 칸이 많이 쌓이면 한 화면에 천 번이 넘어 느려진다(원본이 이 PC에서 36~50fps 였던 까닭).
# 그래서 칸·반짝이·원을 그림판(atlas) 한 장에 미리 그려 두고, 화면에는 그 조각을 찍는다.
# 같은 그림의 조각은 엔진이 한꺼번에 묶어 그리므로 모양은 그대로이고 호출만 줄어든다.

func _tile_src(index: int) -> Rect2:
	return Rect2((index % TILE_COLS) * TILE_PITCH + 4.0, int(index / float(TILE_COLS)) * TILE_PITCH + 4.0, TILE, TILE)


## 그림판을 그릴 작은 화면을 만든다. 두세 프레임 뒤 _finish_atlas() 가 그림으로 굳힌다.
func _start_atlas() -> void:
	if DisplayServer.get_name() == "headless":
		return   # 화면 없이 도는 경우(검증): 그림판 없이 원래 방식으로 그린다
	var k := TILE / CELL
	atlas_styles = []
	for sb: StyleBoxFlat in cell_styles:
		var big := sb.duplicate() as StyleBoxFlat
		big.set_corner_radius_all(int(6 * k))
		big.border_width_left = int(1 * k)
		big.border_width_top = int(1 * k)
		big.border_width_right = int(2 * k)
		big.border_width_bottom = int(4 * k)
		atlas_styles.append(big)
	atlas_hi = sb_hi.duplicate() as StyleBoxFlat
	atlas_hi.set_corner_radius_all(int(3 * k))
	atlas_vp = SubViewport.new()
	atlas_vp.size = Vector2i(int(TILE_COLS * TILE_PITCH), int(2 * TILE_PITCH))
	atlas_vp.transparent_bg = true
	atlas_vp.disable_3d = true
	atlas_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := AtlasPainter.new()
	painter.game = self
	atlas_vp.add_child(painter)
	add_child(atlas_vp)
	atlas_wait = 0


func _paint_atlas(ci: CanvasItem) -> void:
	for kind in range(1, 11):
		_paint_cell(ci, _tile_src(kind - 1).position, TILE, kind, false, false)
		_paint_cell(ci, _tile_src(TILE_COLS + kind - 1).position, TILE, kind, true, false)
	_paint_spark(ci, _tile_src(TILE_SPARK).get_center(), TILE * 0.5, Color.WHITE)
	ci.draw_circle(_tile_src(TILE_DISK).get_center(), TILE * 0.5, Color.WHITE)
	ci.draw_rect(_tile_src(TILE_WHITE), Color.WHITE)


func _finish_atlas() -> void:
	var img: Image = atlas_vp.get_texture().get_image()
	atlas_vp.queue_free()
	atlas_vp = null
	if img == null or img.is_empty():
		return   # 화면 없이 도는 경우 등: 그림판 없이 원래 방식으로 계속 그린다
	img.convert(Image.FORMAT_RGBA8)
	# 투명한 화면에 그린 결과는 색에 불투명도가 곱해져 있다. 그대로 찍으면 가장자리가 어두워지므로 되돌린다.
	var data := img.get_data()
	var i := 0
	var n := data.size()
	while i < n:
		var a := data[i + 3]
		if a != 0 and a != 255:
			data[i] = mini(255, data[i] * 255 / a)
			data[i + 1] = mini(255, data[i + 1] * 255 / a)
			data[i + 2] = mini(255, data[i + 2] * 255 / a)
		i += 4
	img = Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	atlas = ImageTexture.create_from_image(img)
	white_src = _tile_src(TILE_WHITE).grow(-TILE * 0.3)


## 원(draw_circle 대신). 그림판이 아직 없으면 원래대로 그린다.
func _disk(c: Vector2, r: float, col: Color) -> void:
	if atlas == null:
		draw_circle(c, r, col)
	else:
		draw_texture_rect_region(atlas, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), _tile_src(TILE_DISK), col)


## 채운 사각(draw_rect 대신, 칸·원과 같은 묶음에 들어가도록).
func _fill(r: Rect2, col: Color) -> void:
	if atlas == null:
		draw_rect(r, col)
	else:
		draw_texture_rect_region(atlas, r, white_src, col)


## 사각 테두리(draw_rect(…, false, 굵기) 대신): 선의 가운데가 r 의 변 위에 온다.
func _frame(r: Rect2, col: Color, width: float) -> void:
	var h := width * 0.5
	_fill(Rect2(r.position.x - h, r.position.y - h, r.size.x + width, width), col)
	_fill(Rect2(r.position.x - h, r.end.y - h, r.size.x + width, width), col)
	_fill(Rect2(r.position.x - h, r.position.y + h, width, r.size.y - width), col)
	_fill(Rect2(r.end.x - h, r.position.y + h, width, r.size.y - width), col)


## 한 가지 색 세모·사각 조각(draw_colored_polygon 대신).
func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c, c]), PackedColorArray([col]), no_uv)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([col]), no_uv)


func _paint_spark(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var q := r * 0.28
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(q, -q), c + Vector2(r, 0), c + Vector2(q, q),
		c + Vector2(0, r), c + Vector2(-q, q), c + Vector2(-r, 0), c + Vector2(-q, -q),
	]), col)


func _spark(c: Vector2, r: float, col: Color) -> void:
	if r < 0.8:
		return
	if atlas == null:
		_paint_spark(self, c, r, col)
	else:
		draw_texture_rect_region(atlas, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), _tile_src(TILE_SPARK), col)


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	if atlas != null:
		draw_texture_rect_region(atlas, Rect2(c.x - rx, c.y - ry, rx * 2.0, ry * 2.0), _tile_src(TILE_DISK), col)
		return
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


## 칸 하나를 화면에 그린다: 그림판의 조각 하나 + (선물 칸이면) 반짝이는 테두리와 별.
func _draw_cell(p: Vector2, s: float, kind: int, gift: bool) -> void:
	if atlas == null:
		_paint_cell(self, p, s, kind, gift, true)
		return
	draw_texture_rect_region(atlas, Rect2(p, Vector2(s, s)), _tile_src((TILE_COLS if gift else 0) + kind - 1))
	if gift:
		var u := s / 32.0
		var pulse := 0.5 + 0.5 * sin(t * 6.0 + p.x * 0.05)
		_frame(Rect2(p, Vector2(s, s)), Color(1, 1, 0.8, 0.25 + 0.45 * pulse), 2.0)
		_spark(p + Vector2(s - 6.0 * u, 6.0 * u), (3.0 + 3.0 * pulse) * u, Color(1, 1, 1, 0.9))


## 칸의 실제 그림(원본의 _draw_cell). ci 에 그린다: 그림판을 만들 때는 작은 화면, 그림판이 없을 때는 자기 자신.
## live 가 참이면 화면에 바로 그리는 중이라 움직이는 부분(선물 칸의 반짝임)도 함께 그린다.
func _paint_cell(ci: CanvasItem, p: Vector2, s: float, kind: int, gift: bool, live: bool) -> void:
	var u := s / 32.0
	var r := Rect2(p + Vector2(u, u), Vector2(s - 2.0 * u, s - 2.0 * u))
	ci.draw_style_box(cell_styles[kind] if live else atlas_styles[kind], r)
	match kind:
		1:  # 지팡이 사탕 줄무늬
			for i in 3:
				var o := (4.0 + i * 8.0) * u
				ci.draw_line(p + Vector2(o - 1.0 * u, 24.0 * u), p + Vector2(o + 9.0 * u, 7.0 * u), Color(0.86, 0.16, 0.2), 3.5 * u)
		2:  # 금빛 반짝이
			_paint_spark(ci, p + Vector2(s * 0.5, s * 0.5), 6.5 * u, Color(1, 0.97, 0.75, 0.9))
		3:  # 물방울
			ci.draw_circle(p + Vector2(10, 13) * u, 2.6 * u, Color(1, 1, 1, 0.8))
			ci.draw_circle(p + Vector2(21, 20) * u, 2.6 * u, Color(1, 1, 1, 0.8))
		4:  # 전나무 무늬
			ci.draw_polyline(PackedVector2Array([p + Vector2(8, 21) * u, p + Vector2(16, 11) * u, p + Vector2(24, 21) * u]), Color(0.78, 1.0, 0.82, 0.75), 2.5 * u)
		5:  # 산타 옷 흰 띠
			ci.draw_rect(Rect2(p + Vector2(3, 18) * u, Vector2(26, 5) * u), Color(1, 1, 1, 0.88))
		6:  # 눈꽃
			var c6 := p + Vector2(s * 0.5, s * 0.5 + u)
			for i in 3:
				var d := Vector2.from_angle(PI / 3.0 * i + PI / 6.0) * 7.0 * u
				ci.draw_line(c6 - d, c6 + d, Color(1, 1, 1, 0.78), 2.0 * u)
		7:  # 아이싱
			ci.draw_polyline(PackedVector2Array([p + Vector2(6, 19) * u, p + Vector2(11, 13) * u, p + Vector2(16, 19) * u, p + Vector2(21, 13) * u, p + Vector2(26, 19) * u]), Color(1, 1, 1, 0.9), 2.5 * u)
		K_SNOW:
			ci.draw_circle(p + Vector2(9, 12) * u, 1.6 * u, Color(0.6, 0.75, 0.95, 0.8))
			ci.draw_circle(p + Vector2(21, 19) * u, 2.0 * u, Color(0.6, 0.75, 0.95, 0.7))
			ci.draw_circle(p + Vector2(23, 9) * u, 1.3 * u, Color(0.6, 0.75, 0.95, 0.8))
		K_ICE, K_CRACK:
			ci.draw_line(p + Vector2(7, 22) * u, p + Vector2(18, 8) * u, Color(1, 1, 1, 0.7), 2.5 * u)
			ci.draw_line(p + Vector2(15, 24) * u, p + Vector2(22, 15) * u, Color(1, 1, 1, 0.5), 1.8 * u)
			if kind == K_CRACK:
				ci.draw_polyline(PackedVector2Array([p + Vector2(5, 6) * u, p + Vector2(13, 13) * u, p + Vector2(11, 19) * u, p + Vector2(19, 22) * u, p + Vector2(26, 27) * u]), Color(0.1, 0.25, 0.5, 0.9), 2.0 * u)
				ci.draw_line(p + Vector2(13, 13) * u, p + Vector2(23, 9) * u, Color(0.1, 0.25, 0.5, 0.9), 2.0 * u)
	ci.draw_style_box(sb_hi if live else atlas_hi, Rect2(p + Vector2(4, 3) * u, Vector2(s - 8.0 * u, 4.0 * u)))
	if gift:
		var band := Color(0.86, 0.14, 0.2) if kind == 2 else Color(1.0, 0.84, 0.3)
		var mid := p + Vector2(s * 0.5, s * 0.5)
		ci.draw_rect(Rect2(mid.x - 3.0 * u, p.y + 2.0 * u, 6.0 * u, s - 5.0 * u), band)
		ci.draw_rect(Rect2(p.x + 2.0 * u, mid.y - 3.0 * u, s - 4.0 * u, 6.0 * u), band)
		ci.draw_circle(mid + Vector2(-5.5, -1) * u, 4.6 * u, band.lightened(0.25))
		ci.draw_circle(mid + Vector2(5.5, -1) * u, 4.6 * u, band.lightened(0.25))
		ci.draw_circle(mid, 3.2 * u, band.darkened(0.15))
		if live:
			var pulse := 0.5 + 0.5 * sin(t * 6.0 + p.x * 0.05)
			ci.draw_rect(r.grow(u), Color(1, 1, 0.8, 0.25 + 0.45 * pulse), false, 2.0)
			_paint_spark(ci, p + Vector2(s - 6.0 * u, 6.0 * u), (3.0 + 3.0 * pulse) * u, Color(1, 1, 1, 0.9))


func _draw_piece_at(center: Vector2, tp: int, gift_idx: int, cs: float) -> void:
	var cells: Array = _cells(tp, 0)
	var mn := Vector2(99, 99)
	var mx := Vector2(-99, -99)
	for c: Vector2i in cells:
		mn = mn.min(Vector2(c))
		mx = mx.max(Vector2(c) + Vector2.ONE)
	var origin := center - (mn + mx) * 0.5 * cs
	for i in cells.size():
		var c: Vector2i = cells[i]
		_draw_cell(origin + Vector2(c) * cs, cs, tp, i == gift_idx)


func _draw_bar(r: Rect2, v: float, col: Color, stripes: bool) -> void:
	draw_style_box(sb_bar, r)
	var inner := r.grow(-3.0)
	var w := inner.size.x * clampf(v, 0.0, 1.0)
	if w < 1.0:
		return
	draw_rect(Rect2(inner.position, Vector2(w, inner.size.y)), col)
	if stripes:
		var x0 := inner.position.x
		var x1 := x0 + w
		var y0 := inner.position.y
		var y1 := y0 + inner.size.y
		var off := fmod(t * 24.0, 20.0)
		var x := x0 - 20.0 + off
		while x < x1:
			var a := clampf(x, x0, x1)
			var b := clampf(x + 8.0, x0, x1)
			var c := clampf(x + 16.0, x0, x1)
			var d := clampf(x + 8.0, x0, x1)
			if c - a > 1.0:
				_quad(Vector2(a, y1), Vector2(b, y1), Vector2(c, y0), Vector2(d, y0), Color(1, 1, 1, 0.85))
			x += 20.0
	draw_rect(Rect2(inner.position, Vector2(w, inner.size.y * 0.4)), Color(1, 1, 1, 0.18))


# =================================================================== 화면 그리기

func _draw() -> void:
	var sh := Vector2.ZERO
	if shake > 0.0:
		sh = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	draw_set_transform(sh)
	_draw_lights()
	_draw_side_panels()
	_draw_board(sh)
	_draw_particles()
	_draw_popups()
	draw_set_transform(Vector2.ZERO)
	match state:
		St.TITLE:
			_draw_title()
		St.PAUSED:
			_draw_pause()
		St.GAMEOVER:
			_draw_game_over()


func _draw_lights() -> void:
	# 화면 위를 가로지르는 전구 줄
	var n := 6
	var w := SCREEN.x / n
	# 줄을 먼저 다 긋고 전구를 그 위에 그린다(같은 종류끼리 이어 그려야 한 묶음이 된다)
	var bulbs := PackedVector2Array()
	for s in n:
		var prev := Vector2(s * w, 6.0)
		for j in range(1, 13):
			var k := j / 12.0
			var p := Vector2((s + k) * w, 6.0 + sin(k * PI) * 26.0)
			draw_line(prev, p, Color(0.1, 0.25, 0.15), 2.0)
			prev = p
			if j % 2 == 1:
				bulbs.append(p)
	for idx in bulbs.size():
		var p := bulbs[idx]
		var col: Color = LIGHT_COLORS[idx % LIGHT_COLORS.size()]
		var on := 0.5 + 0.5 * sin(t * 2.6 + idx * 2.1)
		if fever_time > 0.0:
			on = 0.5 + 0.5 * sin(t * 12.0 + idx)
		_disk(p + Vector2(0, 7), 13.0, Color(col.r, col.g, col.b, 0.16 * on))
		_ellipse(p + Vector2(0, 7), 4.5, 6.0, col.darkened(0.45).lerp(col.lightened(0.3), on))
		_fill(Rect2(p.x - 2.5, p.y - 1.0, 5.0, 4.0), Color(0.25, 0.3, 0.3))


func _draw_side_panels() -> void:
	var lx := 250.0
	var rx := 830.0
	var pw := 200.0
	var title_col := Color(0.8, 0.9, 1.0)
	var gold := Color(1.0, 0.88, 0.45)

	# ---- 왼쪽: 자루(보관)
	draw_style_box(sb_panel, Rect2(lx, 56, pw, 150))
	_txt(Vector2(lx, 84), "산타 자루", 18, title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	if hold_type != 0:
		_draw_piece_at(Vector2(lx + pw * 0.5, 142), hold_type, hold_gift, 28.0)
		if hold_used:
			draw_rect(Rect2(lx + 20, 98, pw - 40, 90), Color(0.05, 0.08, 0.2, 0.55))
	else:
		_txt(Vector2(lx, 150), "C 키로 보관", 14, Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_CENTER, pw)

	# ---- 왼쪽: 점수
	draw_style_box(sb_panel, Rect2(lx, 222, pw, 300))
	_txt(Vector2(lx, 252), "점수", 16, title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	_txt(Vector2(lx, 290), _fmt(score), 30, gold if fever_time > 0.0 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, pw)
	if fever_time > 0.0:
		_txt(Vector2(lx, 312), "x2", 16, gold, HORIZONTAL_ALIGNMENT_CENTER, pw)
	_txt(Vector2(lx, 344), "최고 점수", 14, title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	_txt(Vector2(lx, 368), _fmt(maxi(best, score)), 20, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, pw)
	draw_line(Vector2(lx + 20, 388), Vector2(lx + pw - 20, 388), Color(1, 1, 1, 0.15), 1.0)
	_txt(Vector2(lx + 24, 420), "레벨", 16, title_col)
	_txt(Vector2(lx, 420), str(level), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, pw - 24)
	_txt(Vector2(lx + 24, 456), "지운 줄", 16, title_col)
	_txt(Vector2(lx, 456), str(lines), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, pw - 24)
	_txt(Vector2(lx + 24, 492), "다음 레벨", 14, Color(1, 1, 1, 0.5))
	_draw_bar(Rect2(lx + 100, 479, pw - 124, 16), (lines % 10) / 10.0, Color(0.4, 0.85, 0.6), false)

	# ---- 왼쪽: 현재 효과
	draw_style_box(sb_panel, Rect2(lx, 538, pw, 158))
	_txt(Vector2(lx, 566), "지금 효과", 16, title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	var ey := 598.0
	if fever_time > 0.0:
		_spark(Vector2(lx + 30, ey - 6), 8.0, gold)
		_txt(Vector2(lx + 48, ey), "산타 타임 %.0f초" % ceilf(fever_time), 16, gold)
		ey += 30.0
	if freeze_time > 0.0:
		_draw_cell(Vector2(lx + 20, ey - 18), 20.0, K_ICE, false)
		_txt(Vector2(lx + 48, ey), "시간 얼림 %.0f초" % ceilf(freeze_time), 16, Color(0.7, 0.92, 1.0))
		ey += 30.0
	if combo > 0:
		_txt(Vector2(lx + 24, ey), "캐럴 콤보 x%d" % (combo + 1), 16, Color(0.6, 0.95, 1.0))
		ey += 30.0
	if ey < 600.0:
		_txt(Vector2(lx, 606), "리본 달린 선물 칸을", 13, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, pw)
		_txt(Vector2(lx, 626), "줄과 함께 지워 보세요", 13, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, pw)

	# ---- 오른쪽: 다음 블록
	draw_style_box(sb_panel, Rect2(rx, 56, pw, 290))
	_txt(Vector2(rx, 84), "다음 선물", 18, title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	for i in mini(3, queue.size()):
		var q: Array = queue[i]
		var cs := 28.0 if i == 0 else 22.0
		var cy := 136.0 + i * 78.0
		if i == 0:
			draw_rect(Rect2(rx + 24, 98, pw - 48, 76), Color(1, 1, 1, 0.06))
		_draw_piece_at(Vector2(rx + pw * 0.5, cy), int(q[0]), int(q[1]), cs)

	# ---- 오른쪽: 캐럴 게이지
	draw_style_box(sb_panel, Rect2(rx, 362, pw, 96))
	var is_ready := cheer >= 1.0 and fever_time <= 0.0
	_txt(Vector2(rx, 390), "캐럴 게이지", 16, title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	var gv := fever_time / FEVER_TIME if fever_time > 0.0 else cheer
	_draw_bar(Rect2(rx + 18, 402, pw - 36, 20), gv, Color(0.88, 0.18, 0.22) if fever_time <= 0.0 else Color(1.0, 0.75, 0.2), true)
	if is_ready:
		var bl := 0.55 + 0.45 * sin(t * 8.0)
		_txt(Vector2(rx, 446), "F 키 : 산타 타임!", 16, Color(1, 0.9, 0.4, bl), HORIZONTAL_ALIGNMENT_CENTER, pw)
		draw_rect(Rect2(rx, 362, pw, 96).grow(2.0), Color(1, 0.88, 0.4, 0.5 * bl), false, 3.0)
	elif fever_time > 0.0:
		_txt(Vector2(rx, 446), "점수 2배 진행 중", 14, gold, HORIZONTAL_ALIGNMENT_CENTER, pw)
	else:
		_txt(Vector2(rx, 446), "줄을 지워 채우세요", 13, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, pw)

	# ---- 오른쪽: 눈보라
	draw_style_box(sb_panel, Rect2(rx, 474, pw, 80))
	var danger := blizzard > 0.8
	_txt(Vector2(rx, 502), "눈보라", 16, Color(1, 0.6, 0.6) if danger and sin(t * 12.0) > 0.0 else title_col, HORIZONTAL_ALIGNMENT_CENTER, pw)
	if level < 2:
		_txt(Vector2(rx, 534), "레벨 2부터 시작", 13, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, pw)
	else:
		_draw_bar(Rect2(rx + 18, 514, pw - 36, 18), blizzard, Color(0.75, 0.9, 1.0) if freeze_time <= 0.0 else Color(0.4, 0.6, 0.9), false)

	# ---- 오른쪽: 조작법
	draw_style_box(sb_panel, Rect2(rx, 570, pw, 126))
	var help := ["← → 이동    ↓ 내리기", "↑ / X 회전    Z 반대로", "Space 바로 떨어뜨리기", "C 보관    F 산타 타임", "P 멈춤    M 소리"]
	for i in help.size():
		_txt(Vector2(rx + 16, 594 + i * 21.0), help[i], 13, Color(1, 1, 1, 0.7))


func _draw_board(sh: Vector2) -> void:
	var r := Rect2(BOARD_POS, Vector2(BOARD_W, BOARD_H))
	if fever_time > 0.0 or state == St.SANTA:
		var pul := 0.7 + 0.3 * sin(t * 8.0)
		for i in 6:
			draw_rect(r.grow(9.0 + i * 3.0), Color(1.0, 0.82, 0.3, (0.18 - i * 0.028) * pul), false, 3.0)
	draw_style_box(sb_board, r.grow(8.0))
	for c in range(1, COLS):
		draw_line(BOARD_POS + Vector2(c * CELL, 0), BOARD_POS + Vector2(c * CELL, BOARD_H), Color(1, 1, 1, 0.045), 1.0)
	for y in range(1, ROWS - HIDDEN):
		draw_line(BOARD_POS + Vector2(0, y * CELL), BOARD_POS + Vector2(BOARD_W, y * CELL), Color(1, 1, 1, 0.045), 1.0)
	if freeze_time > 0.0:
		draw_rect(r, Color(0.5, 0.8, 1.0, 0.07 + 0.03 * sin(t * 3.0)))
	if blizzard > 0.8 and freeze_time <= 0.0:
		var a := (blizzard - 0.8) * 5.0 * (0.5 + 0.5 * sin(t * 12.0))
		draw_rect(Rect2(BOARD_POS.x, BOARD_POS.y + BOARD_H - 14.0, BOARD_W, 14.0), Color(0.85, 0.95, 1.0, 0.5 * a))

	# 쌓인 칸
	for y in range(HIDDEN, ROWS):
		for x in COLS:
			var k: int = grid[y][x]
			if k != 0:
				_draw_cell(_cell_pos(x, y), CELL, k, int(gifts[y][x]) != 0)

	# 조작 중인 블록 + 착지 위치
	if has_piece and state != St.GAMEOVER:
		var cells: Array = _cells(cur_type, cur_rot)
		var gy := _ghost_y()
		if gy != cur_y:
			for c: Vector2i in cells:
				if gy + c.y >= HIDDEN:
					var gp := _cell_pos(cur_x + c.x, gy + c.y)
					draw_rect(Rect2(gp + Vector2(2, 2), Vector2(CELL - 4, CELL - 4)), Color(palette[cur_type].r, palette[cur_type].g, palette[cur_type].b, 0.12))
					draw_style_box(sb_ghost, Rect2(gp + Vector2(2, 2), Vector2(CELL - 4, CELL - 4)))
		for i in cells.size():
			var c: Vector2i = cells[i]
			if cur_y + c.y >= HIDDEN:
				_draw_cell(_cell_pos(cur_x + c.x, cur_y + c.y), CELL, cur_type, i == cur_gift)
		if lock_timer > 0.0:
			var la := clampf(lock_timer / LOCK_DELAY, 0.0, 1.0) * 0.35
			for c: Vector2i in cells:
				if cur_y + c.y >= HIDDEN:
					draw_rect(Rect2(_cell_pos(cur_x + c.x, cur_y + c.y) + Vector2(1, 1), Vector2(CELL - 2, CELL - 2)), Color(1, 1, 1, la))

	# 줄 지우는 섬광
	if state == St.CLEARING:
		var prog := 1.0 - clear_timer / CLEAR_TIME
		for row in clear_rows:
			if row < HIDDEN:
				continue
			var rp := _cell_pos(0, row)
			var h := CELL * (1.0 - prog * 0.7)
			draw_rect(Rect2(rp.x, rp.y + (CELL - h) * 0.5, BOARD_W, h), Color(1, 1, 1, 0.55 + 0.4 * sin(prog * PI * 3.0)))
			draw_rect(Rect2(rp.x - 30.0 * prog, rp.y + CELL * 0.5 - 2.0, BOARD_W + 60.0 * prog, 4.0), Color(1, 0.95, 0.6, 1.0 - prog))

	# 산타 썰매
	if state == St.SANTA:
		_draw_sleigh(Vector2(santa_x, _santa_y()), sh)

	# 게임 오버: 눈이 차오른다
	if state == St.GAMEOVER:
		var rows_cov := mini(ROWS - HIDDEN, int(over_timer * 34.0))
		if rows_cov > 0:
			draw_rect(Rect2(BOARD_POS.x, BOARD_POS.y + BOARD_H - rows_cov * CELL, BOARD_W, rows_cov * CELL), Color(0.92, 0.96, 1.0, 0.5))

	# 눈 덮인 윗테두리 + 고드름
	var y0 := BOARD_POS.y - 9.0
	draw_rect(Rect2(BOARD_POS.x - 12.0, y0 - 2.0, BOARD_W + 24.0, 8.0), Color(0.95, 0.97, 1.0))
	for i in 15:
		var cx := BOARD_POS.x - 10.0 + i * (BOARD_W + 20.0) / 14.0
		_disk(Vector2(cx, y0 - 2.0), 8.5 + 3.0 * sin(i * 1.7), Color(0.95, 0.97, 1.0))
	for i in 9:
		var ix := BOARD_POS.x + 14.0 + i * (BOARD_W - 28.0) / 8.0
		var ln := 5.0 + 6.0 * absf(sin(i * 2.3))
		_tri(Vector2(ix - 3.0, y0 + 5.0), Vector2(ix + 3.0, y0 + 5.0), Vector2(ix, y0 + 5.0 + ln), Color(0.85, 0.93, 1.0, 0.85))


func _draw_sleigh(pos: Vector2, sh: Vector2) -> void:
	draw_set_transform(sh + pos, 0.0, Vector2(1.15, 1.15))
	var red := Color(0.85, 0.12, 0.16)
	var gold := Color(1.0, 0.82, 0.3)
	var brown := Color(0.55, 0.36, 0.2)
	# 고삐
	draw_line(Vector2(-18, -22), Vector2(78, -12), Color(0.9, 0.8, 0.5), 1.5)
	# 루돌프
	var bob := sin(t * 18.0) * 3.0
	var rc := Vector2(92, -6 + bob)
	for lx: float in [-14.0, -8.0, 10.0, 16.0]:
		var swing := sin(t * 18.0 + lx) * 7.0
		draw_line(rc + Vector2(lx, 6), rc + Vector2(lx + swing, 26), brown.darkened(0.2), 3.5)
	_ellipse(rc, 22.0, 11.0, brown)
	draw_line(rc + Vector2(16, -4), rc + Vector2(27, -20), brown, 8.0)
	_ellipse(rc + Vector2(31, -23), 10.0, 7.5, brown)
	draw_line(rc + Vector2(26, -29), rc + Vector2(21, -42), brown.lightened(0.25), 2.5)
	draw_line(rc + Vector2(23, -36), rc + Vector2(16, -39), brown.lightened(0.25), 2.0)
	draw_line(rc + Vector2(30, -30), rc + Vector2(33, -43), brown.lightened(0.25), 2.5)
	draw_line(rc + Vector2(32, -37), rc + Vector2(39, -41), brown.lightened(0.25), 2.0)
	_disk(rc + Vector2(33, -25), 1.6, Color.BLACK)
	_disk(rc + Vector2(41, -22), 9.0, Color(1, 0.2, 0.2, 0.3))
	_disk(rc + Vector2(41, -22), 3.8, Color(1, 0.15, 0.15))
	_ellipse(rc + Vector2(-22, -3), 4.0, 3.0, Color(0.95, 0.9, 0.85))
	# 썰매
	draw_polyline(PackedVector2Array([Vector2(-70, 18), Vector2(-2, 18), Vector2(10, 12), Vector2(14, 2)]), gold, 3.5)
	draw_line(Vector2(-52, 8), Vector2(-52, 18), gold, 2.5)
	draw_line(Vector2(-14, 8), Vector2(-14, 18), gold, 2.5)
	draw_colored_polygon(PackedVector2Array([Vector2(-70, -8), Vector2(-62, -22), Vector2(-52, -10), Vector2(-10, -10), Vector2(0, -30), Vector2(8, -30), Vector2(4, 8), Vector2(-60, 8)]), red)
	draw_line(Vector2(-58, 2), Vector2(2, 2), gold, 2.0)
	# 선물 자루
	_disk(Vector2(-50, -20), 15.0, Color(0.5, 0.3, 0.18))
	draw_rect(Rect2(-58, -30, 9, 9), Color(0.2, 0.7, 0.4))
	draw_rect(Rect2(-47, -36, 10, 10), Color(0.3, 0.55, 0.95))
	# 산타
	_disk(Vector2(-26, -20), 13.0, red.lightened(0.08))
	draw_rect(Rect2(-39, -16, 26, 4), Color(0.1, 0.1, 0.1))
	_disk(Vector2(-24, -39), 8.5, Color(1.0, 0.82, 0.7))
	_disk(Vector2(-21, -33), 7.0, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(-33, -43), Vector2(-15, -44), Vector2(-38, -62)]), red)
	draw_rect(Rect2(-34, -46, 20, 5), Color.WHITE)
	_disk(Vector2(-38, -62), 4.0, Color.WHITE)
	_disk(Vector2(-19, -40), 1.4, Color.BLACK)
	draw_set_transform(sh)


func _draw_particles() -> void:
	for p: Dictionary in particles:
		var k := clampf(float(p.l) / float(p.m), 0.0, 1.0)
		var col: Color = p.c
		col.a *= k
		var pos: Vector2 = p.p
		var size: float = p.s
		match int(p.k):
			1:
				_spark(pos, size * (0.5 + k), col)
			_:
				_disk(pos, size * (0.4 + 0.6 * k), col)


func _draw_popups() -> void:
	for p: Dictionary in popups:
		var life: float = p.l
		var a := clampf(life / 0.5, 0.0, 1.0)
		var grow := 1.0 + 0.35 * clampf((life - 1.3) / 0.2, 0.0, 1.0)
		var col: Color = p.c
		col.a = a
		var pos: Vector2 = p.p
		var size := int(float(p.s) * grow)
		_txt(Vector2(pos.x - 300.0, pos.y), str(p.t), size, col, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 6, Color(0.05, 0.05, 0.15, 0.85 * a))


# =================================================================== 오버레이

func _draw_title() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.03, 0.10, 0.80))
	var bob := sin(t * 1.6) * 4.0
	_txt(Vector2(0, 150 + bob), "산타의 선물 공방", 76, Color(1.0, 0.86, 0.4), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 12, Color(0.55, 0.08, 0.1))
	_txt(Vector2(0, 196), "크리스마스 블록 퍼즐", 24, Color(0.85, 0.93, 1.0), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	for i in 7:
		_draw_cell(Vector2(486.0 + i * 44.0, 30.0 + sin(t * 2.0 + i) * 5.0), 36.0, i + 1, i % 3 == 0)

	var box := Rect2(250, 232, 780, 336)
	draw_style_box(sb_panel, box)
	var rules := [
		["선물 상자", "리본 달린 칸이 든 줄을 지우면 깜짝 효과!", "루돌프 돌진 · 별빛 · 시간 얼림 · 사탕 보너스 · 난로"],
		["산타 타임", "줄을 지워 캐럴 게이지를 채우고 F 키!", "썰매가 아래 3줄을 쓸어 가고 12초 동안 점수 2배"],
		["눈보라", "눈보라 게이지가 차면 바닥에서 눈 줄이 솟아올라요", "줄을 지우면 눈보라를 늦출 수 있어요 (레벨 2부터)"],
		["얼음 블록", "얼음 칸은 두 번 지워야 깨져요", "얼음이 든 줄은 한 번 지워도 얼음만 금이 간 채 남아요"],
	]
	for i in rules.size():
		var y := 262.0 + i * 78.0
		var ic := Vector2(282, y + 2.0)
		match i:
			0:
				_draw_cell(ic, 44.0, 5, true)
			1:
				_disk(ic + Vector2(22, 22), 22.0, Color(1, 0.85, 0.3, 0.2))
				_spark(ic + Vector2(22, 22), 20.0 + 3.0 * sin(t * 5.0), Color(1, 0.88, 0.4))
			2:
				_draw_cell(ic, 44.0, K_SNOW, false)
			3:
				_draw_cell(ic, 44.0, K_CRACK, false)
		var r: Array = rules[i]
		_txt(Vector2(346, y + 20.0), str(r[0]), 22, Color(1.0, 0.88, 0.45))
		_txt(Vector2(470, y + 18.0), str(r[1]), 18, Color.WHITE)
		_txt(Vector2(470, y + 43.0), str(r[2]), 14, Color(0.8, 0.9, 1.0, 0.7))

	var bl := 0.55 + 0.45 * sin(t * 4.0)
	_txt(Vector2(0, 622), "Enter 시작   ·   Esc 메뉴", 30, Color(1, 1, 1, bl), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 6)
	_txt(Vector2(0, 662), "← → 이동   ↑ 회전   ↓ 내리기   Space 떨어뜨리기   C 보관   F 산타 타임   P 일시정지   M 소리", 15, Color(0.8, 0.9, 1.0, 0.7), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	if best > 0:
		_txt(Vector2(0, 694), "최고 점수  %s" % _fmt(best), 16, Color(1.0, 0.88, 0.45, 0.9), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)


func _draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.03, 0.10, 0.6))
	draw_rect(Rect2(BOARD_POS, Vector2(BOARD_W, BOARD_H)), Color(0.03, 0.05, 0.14, 0.97))
	_txt(Vector2(0, 340), "잠깐 쉬는 중", 48, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 8)
	_txt(Vector2(0, 386), "P 또는 Esc 계속하기   ·   R 처음부터   ·   Q 메뉴로", 20, Color(0.85, 0.93, 1.0), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x, 4)


func _draw_game_over() -> void:
	var a := clampf((over_timer - 0.5) * 2.0, 0.0, 1.0)
	if a <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.03, 0.10, 0.65 * a))
	var box := Rect2(390, 220, 500, 280)
	draw_style_box(sb_panel, box)
	_txt(Vector2(390, 286), "오늘 배달 끝!", 46, Color(1.0, 0.86, 0.4, a), HORIZONTAL_ALIGNMENT_CENTER, 500.0, 8, Color(0.5, 0.08, 0.1, a))
	_txt(Vector2(390, 340), "점수", 18, Color(0.8, 0.9, 1.0, a), HORIZONTAL_ALIGNMENT_CENTER, 500.0)
	_txt(Vector2(390, 384), _fmt(score), 44, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 500.0)
	if new_best and score > 0:
		_txt(Vector2(390, 418), "새로운 최고 기록!", 20, Color(1.0, 0.6, 0.7, a * (0.6 + 0.4 * sin(t * 8.0))), HORIZONTAL_ALIGNMENT_CENTER, 500.0)
	else:
		_txt(Vector2(390, 418), "최고 점수  %s" % _fmt(best), 18, Color(1, 1, 1, 0.7 * a), HORIZONTAL_ALIGNMENT_CENTER, 500.0)
	_txt(Vector2(390, 448), "레벨 %d  ·  %d줄" % [level, lines], 16, Color(0.8, 0.9, 1.0, 0.8 * a), HORIZONTAL_ALIGNMENT_CENTER, 500.0)
	if over_timer > OVER_WAIT:
		_txt(Vector2(390, 482), "Enter 다시 하기   ·   Esc 메뉴", 20, Color(1, 1, 1, 0.55 + 0.45 * sin(t * 4.0)), HORIZONTAL_ALIGNMENT_CENTER, 500.0)


# =================================================================== 자동 플레이(검증용)

## 사람 대신 블록을 놓는다. 처음에는 꽤 잘 놓다가(줄 지우기·선물·산타 타임이 나오도록),
## 시간이 지나면 일부러 대충 놓아서 판이 끝나게 한다.
func _auto_play(delta: float) -> void:
	if state != St.PLAYING or not has_piece:
		return
	bot_wait -= delta
	if bot_wait > 0.0:
		return
	bot_wait = 0.12
	if cheer >= 1.0:
		_activate_santa()
		return
	bot_pieces += 1
	if bot_pieces % 9 == 0 and not hold_used:
		_hold()
		return
	var careful := play_time < 55.0
	var want_rot := cur_rot
	var want_x := cur_x
	if careful:
		var best_v := -1e18
		for rot in 4:
			for x in range(-2, COLS):
				if _collides(cur_type, rot, x, cur_y):
					continue
				var v := _bot_value(cur_type, rot, x)
				if v > best_v:
					best_v = v
					want_rot = rot
					want_x = x
	else:
		want_rot = randi() % 4
		want_x = randi_range(3, 6)
	for i in 3:
		if cur_rot == want_rot:
			break
		_try_rotate(1)
	for i in COLS:
		if cur_x == want_x:
			break
		if not _try_move(signi(want_x - cur_x)):
			break
	_hard_drop()


## 블록을 (rot, x) 에 떨어뜨렸을 때의 판을 점수로 매긴다: 줄을 지우면 좋고, 높거나 구멍이 생기면 나쁘다.
func _bot_value(tp: int, rot: int, x: int) -> float:
	var y := cur_y
	while not _collides(tp, rot, x, y + 1):
		y += 1
	var filled := {}
	var top := ROWS
	for c: Vector2i in _cells(tp, rot):
		filled[Vector2i(x + c.x, y + c.y)] = true
		top = mini(top, y + c.y)
	var cleared := 0
	for r in ROWS:
		var full := true
		for c in COLS:
			if int(grid[r][c]) == 0 and not filled.has(Vector2i(c, r)):
				full = false
				break
		if full:
			cleared += 1
	var holes := 0
	var bumps := 0
	var prev_h := -1
	for c in COLS:
		var seen := false
		var h := 0
		for r in ROWS:
			var on := int(grid[r][c]) != 0 or filled.has(Vector2i(c, r))
			if on and not seen:
				seen = true
				h = ROWS - r
			elif seen and not on:
				holes += 1
		if prev_h >= 0:
			bumps += absi(h - prev_h)
		prev_h = h
	return cleared * 12.0 - holes * 9.0 - bumps * 1.2 - (ROWS - top) * 0.8
