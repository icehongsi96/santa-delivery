extends "res://common/game.gd"
## 09 카드 짝 맞추기
## 벽난로 방 탁자에 엎어 놓은 카드를 두 장씩 뒤집어 같은 그림을 찾는다.
## 세 판(4×3 → 4×4 → 5×4)을 제한 시간 안에 모두 맞추면 성공.

# 판마다: 가로·세로 칸 수, 제한 시간(초), 처음에 앞면을 보여 주는 시간(초)
const ROUNDS := [
	{"cols": 4, "rows": 3, "time": 50.0, "peek": 2.0},
	{"cols": 4, "rows": 4, "time": 75.0, "peek": 2.5},
	{"cols": 5, "rows": 4, "time": 100.0, "peek": 3.0},
]
# 카드 그림 10종: 모델, 세워 둘 각도(도), 크기 배율, 카드 앞면 바탕색
const KINDS := [
	{"src": "snowman-hat", "rot": 20.0, "size": 1.0, "tint": Color(0.5, 0.74, 0.96)},
	{"src": "reindeer", "rot": 40.0, "size": 1.0, "tint": Color(0.78, 0.9, 0.5)},
	{"src": "tree-decorated-snow", "rot": 0.0, "size": 1.0, "tint": Color(0.98, 0.7, 0.76)},
	{"src": "present-a-cube", "rot": 30.0, "size": 0.9, "tint": Color(1.0, 0.8, 0.58)},
	{"src": "present-b-round", "rot": 20.0, "size": 0.9, "tint": Color(0.82, 0.74, 0.97)},
	{"src": "candy-cane-red", "rot": 0.0, "size": 1.0, "tint": Color(1.0, 0.93, 0.6)},
	{"src": "lantern", "rot": 0.0, "size": 1.25, "tint": Color(0.3, 0.36, 0.6)},
	{"src": "santa-claus", "rot": 0.0, "size": 1.0, "tint": Color(0.6, 0.9, 0.9)},
	{"src": "cabin", "rot": 25.0, "size": 1.0, "tint": Color(0.62, 0.82, 0.62)},
	{"src": "sleigh-ai", "rot": 40.0, "size": 1.0, "tint": Color(0.9, 0.9, 0.93)},
]
const CARD_W := 1.6
const CARD_D := 2.1
const CARD_T := 0.12
const PITCH_X := 1.98      # 카드 사이 간격(가운데에서 가운데까지)
const PITCH_Z := 2.5
const CARD_Y := 0.085      # 카드 한가운데 높이(탁자 깔개 윗면이 0)
const GRID_W := 9.52       # 가장 큰 판(5×4)이 차지하는 넓이. 작은 판은 카드를 키워 여기에 맞춘다
const GRID_D := 9.6
const FIG_H := 1.5         # 그림의 키
const FIG_W := 1.3         # 그림의 폭
const FLIP_SECS := 0.28
const HIT_SECS := 0.42     # 둘째 장을 뒤집고 판정하기까지
const MISS_SECS := 1.2     # 틀렸을 때 다시 덮기까지
const FLOOR_Y := -5.0
const WALL_Z := -11.0
const CAM_FOV := 44.0
const CAM_PITCH := 50.0


## 카드 한 장.
class Card:
	var node: Node3D          # 자리(탁자 위 위치)
	var flip: Node3D          # 뒤집히는 판
	var fig: Node3D           # 앞면 위에 솟는 그림
	var rim: MeshInstance3D   # 짝을 맞추면 켜지는 초록 테
	var base := Vector3.ZERO
	var kind := 0
	var state := 0            # 0 엎어짐 · 1 열림 · 2 짝 맞춤
	var ang := 0.0            # 0 뒷면 … 1 앞면
	var want := 0.0
	var delay := 0.0
	var pop := 0.0            # 그림이 솟은 정도 0…1
	var drop := 0.0           # 탁자에 내려앉은 정도 0…1
	var drop_delay := 0.0
	var leaving := false
	var shake := 0.0
	var bump := 0.0
	var hover := 0.0
	var phase := 0.0
	var rot := 0.0


var cards: Array[Card] = []
var card_root: Node3D
var cols := 4
var rows := 3
var zoom := 1.0            # 이번 판의 카드 배율
var round_i := 0
var mode := ""             # deal → peek → cover → play ⇄ judge → clear
var mode_t := 0.0
var time_left := 0.0
var pairs_left := 0
var found := 0
var flips := 0
var combo := 0
var best_combo := 0
var first := -1            # 열어 둔 첫째 장
var second := -1
var judged := false
var last_sec := 999
var cur := 0               # 커서가 놓인 칸
var cursor: Node3D
var cursor_mat: StandardMaterial3D
var fire_light: OmniLight3D
var flames: Array[MeshInstance3D] = []
var twinkles: Array[MeshInstance3D] = []
var cream: StandardMaterial3D
var wraps: Array[StandardMaterial3D] = []
var ribbon: StandardMaterial3D
var rim_mat: StandardMaterial3D
var _fit := {}             # 종류별 [배율, 위치 보정]
var _tints := {}           # 종류별 앞면 재질
# 자동 플레이
var bot_mem := {}          # 칸 → 기억하는 그림
var bot_t := 0.0


func _setup() -> void:
	how = "방향키 / WASD   카드 고르기\nSpace · Enter   뒤집기   (마우스 클릭도 돼요)\n\n처음에 잠깐 보여 주는 그림을 잘 기억해 두세요.\n같은 그림 두 장을 찾으면 짝!  연달아 맞히면 점수가 커져요.\n시간 안에 세 판을 모두 끝내 보세요."
	music_file = "music_cheerful.mp3"
	make_world("indoor", {"shadow_dist": 50.0})

	# 카메라: 가장 큰 판이 화면 가운데에 크게 들어오고, 위쪽 1/4 은 방과 점수판 자리
	var fov := deg_to_rad(CAM_FOV)
	var pitch := deg_to_rad(CAM_PITCH)
	var a_far := pitch - fov * 0.25
	var a_near := pitch + fov * 0.45
	var h := GRID_D / (1.0 / tan(a_far) - 1.0 / tan(a_near))
	var cam_pos := Vector3(0.0, h, -GRID_D * 0.5 + h / tan(a_far))
	make_cam(cam_pos, cam_pos + Vector3(0.0, -1.0, -1.0), CAM_FOV)
	cam.rotation_degrees = Vector3(-CAM_PITCH, 0.0, 0.0)

	cream = mat(Color(0.98, 0.94, 0.84), 0.0, 0.7)
	wraps = [mat(Color(0.78, 0.1, 0.13), 0.0, 0.5), mat(Color(0.07, 0.45, 0.22), 0.0, 0.5)]
	ribbon = mat(Color(1.0, 0.8, 0.25), 0.35, 0.35)
	rim_mat = mat(Color(0.45, 1.0, 0.6), 0.9)
	_build_room()
	card_root = Node3D.new()
	add_child(card_root)
	_build_cursor()
	# 제목 화면 뒤에 보일 맛보기 판
	_deal()


func _begin() -> void:
	found = 0
	flips = 0
	combo = 0
	best_combo = 0
	_start_round(0)


# ================================================================ 방 꾸미기

func _build_room() -> void:
	var wood := mat(Color(0.52, 0.32, 0.17), 0.0, 0.5)
	var wood_dark := mat(Color(0.3, 0.17, 0.09), 0.0, 0.65)
	var seam := mat(Color(0.16, 0.09, 0.05), 0.0, 0.9)

	# 마룻바닥과 깔개
	box(self, Vector3(64.0, 0.4, 56.0), Vector3(0.0, FLOOR_Y - 0.2, -2.0), mat(Color(0.4, 0.25, 0.14), 0.0, 0.6))
	for i in 30:
		box(self, Vector3(0.07, 0.02, 56.0), Vector3(-31.9 + i * 2.2, FLOOR_Y + 0.005, -2.0), seam)
	box(self, Vector3(23.0, 0.1, 17.6), Vector3(0.0, FLOOR_Y + 0.05, 1.2), mat(Color(0.5, 0.08, 0.1), 0.0, 1.0))
	box(self, Vector3(21.4, 0.11, 16.0), Vector3(0.0, FLOOR_Y + 0.055, 1.2), mat(Color(0.72, 0.15, 0.15), 0.0, 1.0))

	# 통나무 벽
	var wall := mat(Color(0.44, 0.27, 0.16), 0.0, 0.85)
	box(self, Vector3(64.0, 30.0, 0.6), Vector3(0.0, FLOOR_Y + 15.0, WALL_Z - 0.3), wall)
	for i in 14:
		box(self, Vector3(64.0, 0.08, 0.05), Vector3(0.0, FLOOR_Y + 1.4 + i * 1.5, WALL_Z + 0.02), seam)
	for sgn: float in [-1.0, 1.0]:
		box(self, Vector3(0.6, 30.0, 56.0), Vector3(sgn * 21.0, FLOOR_Y + 15.0, -2.0), wall)

	# 창으로 드는 달빛처럼, 옆에서 비추는 푸른 빛 한 줄기
	var moonlight := DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-28.0, 72.0, 0.0)
	moonlight.light_color = Color(0.55, 0.7, 1.0)
	moonlight.light_energy = 0.3
	add_child(moonlight)

	# 탁자: 상판, 초록 깔개와 금테, 다리
	var tw := 14.6
	var td := 13.0
	var tz := 0.1
	box(self, Vector3(tw, 0.5, td), Vector3(0.0, -0.3, tz), wood)
	box(self, Vector3(tw - 1.0, 0.7, td - 1.0), Vector3(0.0, -0.9, tz), wood_dark)
	box(self, Vector3(11.9, 0.04, 11.7), Vector3(0.0, -0.035, 0.0), mat(Color(0.9, 0.68, 0.2), 0.25, 0.4))
	box(self, Vector3(11.5, 0.05, 11.3), Vector3(0.0, -0.025, 0.0), mat(Color(0.07, 0.3, 0.17), 0.0, 1.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			box(self, Vector3(0.8, 4.3, 0.8), Vector3(sx * (tw * 0.5 - 0.8), FLOOR_Y + 2.15, tz + sz * (td * 0.5 - 0.8)), wood_dark)
	# 탁자 모서리의 등불
	for sx: float in [-1.0, 1.0]:
		var lp := Vector3(sx * 6.5, -0.05, -5.6)
		model(self, "lantern", lp, 0.0, 1.2)
		sphere(self, 0.11, lp + Vector3(0.0, 1.7, 0.0), mat(Color(1.0, 0.8, 0.4), 6.0))
		glow(self, lp + Vector3(0.0, 1.7, 0.0), 1.6, Color(1.0, 0.7, 0.35, 0.5))
		omni(self, lp + Vector3(0.0, 1.9, 0.3), Color(1.0, 0.72, 0.4), 1.2, 7.0)

	# 벽난로: 돌 몸체와 벽돌 줄눈, 높직한 화덕, 아궁이, 선반
	var stone := mat(Color(0.47, 0.44, 0.42), 0.0, 0.95)
	var stone_dark := mat(Color(0.3, 0.28, 0.27), 0.0, 0.95)
	var zf := WALL_Z + 1.8     # 돌 몸체 앞면
	var hearth_y := -2.5       # 화덕 윗면(탁자 너머로 불이 보이는 높이)
	box(self, Vector3(10.0, 11.0, 1.8), Vector3(0.0, FLOOR_Y + 5.5, WALL_Z + 0.9), stone)
	box(self, Vector3(11.0, hearth_y - FLOOR_Y, 3.0), Vector3(0.0, (hearth_y + FLOOR_Y) * 0.5, WALL_Z + 1.5), stone_dark)
	box(self, Vector3(5.4, 3.6, 0.5), Vector3(0.0, hearth_y + 1.8, WALL_Z + 1.62), mat(Color(0.03, 0.02, 0.02), 0.0, 1.0))
	box(self, Vector3(11.2, 0.5, 2.6), Vector3(0.0, 1.6, WALL_Z + 1.3), wood_dark)
	for row in 5:
		var sy := hearth_y + 0.2 + row * 0.9
		box(self, Vector3(10.0, 0.06, 0.03), Vector3(0.0, sy, zf + 0.01), stone_dark)
		for k in 6:
			var sx := -4.5 + k * 1.8 + (0.9 if row % 2 == 1 else 0.0)
			if absf(sx) < 4.9:
				box(self, Vector3(0.06, 0.9, 0.03), Vector3(sx, sy + 0.45, zf + 0.01), stone_dark)
	# 장작과 불: 뒤쪽의 큰 불빛, 일렁이는 불꽃, 밝은 속불, 튀는 불티
	var fire := Vector3(0.0, hearth_y + 0.3, WALL_Z + 2.4)
	for i in 3:
		var wood_log := cylinder(self, 0.3, 3.2, fire + Vector3(-0.2 + i * 0.2, 0.45 if i == 1 else 0.0, (i - 1) * 0.4), wood_dark)
		wood_log.rotation_degrees = Vector3(0.0, -12.0 + i * 12.0, 90.0)
	glow(self, fire + Vector3(0.0, 1.2, -0.3), 7.0, Color(1.0, 0.4, 0.1, 0.4))
	for i in 5:
		flames.append(glow(self, fire + Vector3(-1.3 + i * 0.65, 1.0, 0.1), 1.9,
			Color(1.0, 0.5 + 0.09 * (i % 3), 0.12, 0.8)))
	flames.append(glow(self, fire + Vector3(0.0, 0.65, 0.2), 2.4, Color(1.0, 0.9, 0.5, 0.9)))
	var spark := QuadMesh.new()
	spark.size = Vector2(0.14, 0.14)
	spark.material = glow_mat(Color(1.0, 0.7, 0.3, 0.9))
	var embers := CPUParticles3D.new()
	embers.mesh = spark
	embers.amount = 16
	embers.lifetime = 1.6
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(1.4, 0.3, 0.3)
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.gravity = Vector3(0.0, 1.5, 0.0)
	embers.initial_velocity_min = 0.8
	embers.initial_velocity_max = 1.8
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	embers.position = fire + Vector3(0.0, 1.0, 0.2)
	add_child(embers)
	fire_light = omni(self, Vector3(0.0, 2.2, WALL_Z + 3.2), Color(1.0, 0.55, 0.22), 3.6, 30.0)
	# 벽난로에 건 양말 두 짝과 벽의 리스
	var red := mat(Color(0.8, 0.1, 0.12), 0.0, 0.9)
	var fluff := mat(Color(0.96, 0.95, 0.92), 0.0, 1.0)
	for sgn: float in [-1.0, 1.0]:
		var sp := Vector3(sgn * 3.9, 0.3, zf + 0.16)
		box(self, Vector3(0.62, 1.2, 0.26), sp, red)
		box(self, Vector3(0.96, 0.46, 0.26), sp + Vector3(0.2, -0.62, 0.0), red)
		box(self, Vector3(0.76, 0.36, 0.32), sp + Vector3(0.0, 0.66, 0.0), fluff)
	var wp := Vector3(7.7, -0.7, WALL_Z + 0.3)
	ring(self, 0.8, wp, mat(Color(0.08, 0.4, 0.16), 0.0, 1.0), 0.24).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	for i in 6:
		var wa := i * TAU / 6.0 + 0.4
		sphere(self, 0.11, wp + Vector3(cos(wa) * 0.8, sin(wa) * 0.8, 0.22), mat(Color(1.0, 0.2, 0.15), 1.2))
	box(self, Vector3(0.7, 0.3, 0.2), wp + Vector3(0.0, -0.82, 0.24), red)

	# 왼쪽 구석의 장식 트리와 선물
	var tp := Vector3(-11.4, FLOOR_Y, -6.6)
	model(self, "tree-decorated-snow", tp, 20.0, 3.7)
	var dots := [Color(1.0, 0.3, 0.25), Color(1.0, 0.85, 0.3), Color(0.4, 1.0, 0.5), Color(0.4, 0.7, 1.0), Color(1.0, 0.5, 0.8)]
	for i in 16:
		var hgt := randf_range(1.3, 6.9)
		var r := (1.0 - hgt / 8.5) * 2.5
		var ang := randf_range(-0.6, 2.2)
		var col: Color = dots[i % dots.size()]
		col.a = 0.85
		twinkles.append(glow(self, tp + Vector3(cos(ang) * r, hgt, sin(ang) * r), 0.6, col))
	omni(self, tp + Vector3(1.5, 4.0, 2.5), Color(1.0, 0.8, 0.5), 1.6, 10.0)
	for i in 5:
		var a := -0.3 + i * 0.6
		model(self, str(PRESENTS[i % PRESENTS.size()]), tp + Vector3(cos(a) * 3.0, 0.0, sin(a) * 3.0), randf() * 360.0, 2.4)

	# 오른쪽에서 구경하는 산타
	santa(self, Vector3(10.9, FLOOR_Y, -6.2), -30.0, 2.7)


func _build_cursor() -> void:
	cursor = Node3D.new()
	cursor.visible = false
	add_child(cursor)
	cursor_mat = mat(GOLD, 2.4)
	var w := CARD_W + 0.34
	var d := CARD_D + 0.34
	var th := 0.1
	for sgn: float in [-1.0, 1.0]:
		box(cursor, Vector3(w + th, 0.06, th), Vector3(0.0, 0.0, sgn * d * 0.5), cursor_mat)
		box(cursor, Vector3(th, 0.06, d - th), Vector3(sgn * w * 0.5, 0.0, 0.0), cursor_mat)


# ================================================================ 카드

func _cell_pos(col: int, row: int) -> Vector3:
	return Vector3((col - (cols - 1) * 0.5) * PITCH_X * zoom, CARD_Y * zoom, (row - (rows - 1) * 0.5) * PITCH_Z * zoom)


## 새 판을 깐다. 모든 카드는 앞면으로 내려앉는다.
func _deal() -> void:
	for c in cards:
		c.node.queue_free()
	cards.clear()
	zoom = minf(GRID_W / ((cols - 1) * PITCH_X + CARD_W), GRID_D / ((rows - 1) * PITCH_Z + CARD_D))
	var order: Array = range(KINDS.size())
	order.shuffle()
	@warning_ignore("integer_division")
	var n_pairs := cols * rows / 2
	var deck: Array[int] = []
	for i in n_pairs:
		deck.append(int(order[i]))
		deck.append(int(order[i]))
	deck.shuffle()
	pairs_left = n_pairs
	for i in deck.size():
		_add_card(i, deck[i])


func _add_card(i: int, kind: int) -> void:
	var c := Card.new()
	var col := i % cols
	@warning_ignore("integer_division")
	var row := i / cols
	c.base = _cell_pos(col, row)
	c.kind = kind
	c.ang = 1.0
	c.want = 1.0
	c.state = 1
	c.drop_delay = i * 0.035
	c.phase = randf() * TAU
	c.rot = float(KINDS[kind]["rot"])
	c.node = Node3D.new()
	c.node.position = c.base
	c.node.visible = false
	card_root.add_child(c.node)
	c.flip = Node3D.new()
	c.node.add_child(c.flip)
	# 몸통(크림색) · 앞면 바탕(아래쪽) · 뒷면 포장지와 금 리본(위쪽)
	box(c.flip, Vector3(CARD_W, 0.08, CARD_D), Vector3(0.0, -0.02, 0.0), cream)
	box(c.flip, Vector3(CARD_W - 0.24, 0.012, CARD_D - 0.24), Vector3(0.0, -0.064, 0.0), _tint_mat(kind))
	box(c.flip, Vector3(CARD_W, 0.04, CARD_D), Vector3(0.0, 0.04, 0.0), wraps[(col + row) % 2])
	box(c.flip, Vector3(0.2, 0.03, CARD_D + 0.004), Vector3(0.0, 0.065, 0.0), ribbon)
	box(c.flip, Vector3(CARD_W + 0.004, 0.03, 0.2), Vector3(0.0, 0.065, 0.0), ribbon)
	for sgn: float in [-1.0, 1.0]:
		var loop := sphere(c.flip, 0.17, Vector3(sgn * 0.16, 0.1, 0.0), ribbon)
		loop.scale = Vector3(1.0, 0.4, 0.75)
	sphere(c.flip, 0.08, Vector3(0.0, 0.11, 0.0), ribbon)
	c.rim = box(c.node, Vector3(CARD_W + 0.14, 0.03, CARD_D + 0.14), Vector3(0.0, -0.06, 0.0), rim_mat)
	c.rim.visible = false
	c.fig = _figure(c.node, kind)
	c.fig.visible = false
	cards.append(c)


func _tint_mat(kind: int) -> StandardMaterial3D:
	if not _tints.has(kind):
		var col: Color = KINDS[kind]["tint"]
		_tints[kind] = mat(col, 0.0, 0.8)
	return _tints[kind]


## 카드 위에 세울 그림. 종류마다 크기를 재서 카드에 맞춘다.
func _figure(parent: Node3D, kind: int) -> Node3D:
	var holder := Node3D.new()
	holder.position = Vector3(0.0, 0.075, 0.0)
	parent.add_child(holder)
	var src := str(KINDS[kind]["src"])
	var big := float(KINDS[kind]["size"])
	if src == "santa-claus":
		# 뼈대 모델은 덩어리 크기를 잴 수 없어 키(약 2.4)로 맞춘다
		santa(holder, Vector3.ZERO, 0.0, FIG_H * big / 2.4)
		return holder
	var inner: Node3D
	if src == "cabin":
		inner = house(holder, Vector3.ZERO, false, false)
	else:
		inner = model(holder, src)
	if not _fit.has(kind):
		var bb := _bounds(inner)
		var s := minf(FIG_H / maxf(bb.size.y, 0.01), FIG_W / maxf(maxf(bb.size.x, bb.size.z), 0.01)) * big
		var mid := bb.get_center()
		_fit[kind] = [s, Vector3(-mid.x * s, -bb.position.y * s, -mid.z * s)]
	var fit: Array = _fit[kind]
	var fs: float = fit[0]
	var off: Vector3 = fit[1]
	inner.scale = Vector3(fs, fs, fs)
	inner.position = off
	if src == "lantern":
		# 등불에는 불을 켠다(등은 모델 원점에서 1.42 높이)
		var lamp := off + Vector3(0.0, 1.42 * fs, 0.0)
		sphere(holder, 0.07, lamp, shared_mat(Color(1.0, 0.82, 0.45), 6.0))
		glow(holder, lamp, 1.1, Color(1.0, 0.72, 0.35, 0.6))
	return holder


## 보이는 덩어리들을 모두 감싸는 상자(node 기준 좌표).
func _bounds(node: Node3D) -> AABB:
	var bb := AABB()
	var first_one := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		var x := Transform3D()
		var up: Node = mi
		while up != node and up != null:
			if up is Node3D:
				x = (up as Node3D).transform * x
			up = up.get_parent()
		var a: AABB = x * mi.get_aabb()
		bb = a if first_one else bb.merge(a)
		first_one = false
	return bb


func _back_out(x: float) -> float:
	var k := 1.70158
	var y := x - 1.0
	return 1.0 + (k + 1.0) * y * y * y + k * y * y


func _animate(delta: float) -> void:
	var picking := phase == Phase.PLAYING and (mode == "play" or mode == "judge")
	for i in cards.size():
		var c := cards[i]
		# 내려앉기 · 걷어 가기
		if c.drop_delay > 0.0:
			c.drop_delay -= delta
		else:
			c.drop = move_toward(c.drop, 0.0 if c.leaving else 1.0, delta / 0.32)
		# 뒤집기(덮을 때는 그림이 들어간 뒤에)
		if c.delay > 0.0:
			c.delay -= delta
		elif c.want > 0.5 or c.pop <= 0.01:
			c.ang = move_toward(c.ang, c.want, delta / FLIP_SECS)
		var a := smoothstep(0.0, 1.0, c.ang)
		c.flip.rotation.z = a * PI
		# 그림 솟아오르기
		var up := (c.want > 0.5 or c.delay > 0.0) and c.ang >= 1.0 and c.drop >= 1.0 and not c.leaving
		c.pop = move_toward(c.pop, 1.0 if up else 0.0, delta / (0.26 if up else 0.09))
		c.bump = maxf(c.bump - delta, 0.0)
		var fs := maxf(_back_out(c.pop), 0.01) * (1.0 + 0.3 * sin(c.bump / 0.35 * PI))
		c.fig.visible = c.pop > 0.01
		c.fig.scale = Vector3(fs, fs, fs)
		c.fig.rotation.y = deg_to_rad(c.rot) + sin(clock * 1.7 + c.phase) * 0.28
		# 자리: 뒤집힐 때 떠오르고, 커서가 놓이면 살짝 들린다
		c.hover = move_toward(c.hover, 1.0 if (picking and i == cur and c.state == 0) else 0.0, delta * 9.0)
		c.shake = maxf(c.shake - delta, 0.0)
		var d := 1.0 - c.drop
		var lift := (sin(a * PI) * 0.95 + c.hover * 0.14) * zoom + d * d * 5.0
		c.node.position = c.base + Vector3(0.0, lift, 0.0)
		c.node.rotation.y = sin(c.shake * 42.0) * c.shake * 0.5
		var ns := clampf(c.drop * 1.5, 0.01, 1.0) * zoom
		c.node.scale = Vector3(ns, ns, ns)
		c.node.visible = c.drop > 0.01


# ================================================================ 진행

func _start_round(n: int) -> void:
	round_i = n
	var rd: Dictionary = ROUNDS[n]
	cols = int(rd["cols"])
	rows = int(rd["rows"])
	time_left = float(rd["time"])
	last_sec = 999
	first = -1
	second = -1
	_deal()
	@warning_ignore("integer_division")
	cur = ((rows - 1) / 2) * cols + (cols - 1) / 2
	mode = "deal"
	mode_t = 0.0
	banner("라운드 %d  ·  그림을 기억하세요!" % (n + 1), ICE, _deal_secs() + 0.7)
	sfx("whoosh")
	# 봇도 처음 본 그림을 조금은 기억한다
	bot_mem.clear()
	for i in cards.size():
		if randf() < 0.25:
			bot_mem[i] = cards[i].kind
	bot_t = 0.5


func _deal_secs() -> float:
	return 0.5 + cards.size() * 0.035


func _tick(delta: float) -> void:
	mode_t += delta
	match mode:
		"deal":
			if mode_t >= _deal_secs():
				mode = "peek"
				mode_t = 0.0
		"peek":
			if mode_t >= float(ROUNDS[round_i]["peek"]):
				for c in cards:
					c.want = 0.0
					c.state = 0
					c.delay = (c.base.x + 6.0) * 0.03   # 왼쪽부터 물결처럼 덮인다
				sfx("whoosh")
				mode = "cover"
				mode_t = 0.0
		"cover":
			if mode_t >= 0.85:
				mode = "play"
				mode_t = 0.0
				banner("시작!", GOLD, 0.9)
				sfx("pop")
				if round_i == 0:
					hint("방향키로 고르고 Space 로 뒤집기  ·  마우스 클릭도 돼요", 5.0)
		"play", "judge":
			_run_clock(delta)
		"clear":
			if round_i + 1 >= ROUNDS.size():
				if mode_t >= 1.6:
					_end("모두 찾았다!", true)
					return
			else:
				if mode_t >= 1.5 and not cards[0].leaving:
					for c in cards:
						c.leaving = true
						c.drop_delay = randf() * 0.25
					sfx("whoosh")
				if mode_t >= 2.3:
					_start_round(round_i + 1)
	var secs := int(ceil(maxf(time_left, 0.0)))
	set_hud("라운드 %d / %d  ·  남은 쌍 %d" % [round_i + 1, ROUNDS.size(), pairs_left], "%d점" % score, "시간 %d초" % secs)
	lbl_right.add_theme_color_override("font_color", RED if secs <= 10 else WHITE)


## 제한 시간을 줄이고, 뒤집어 둔 두 장을 판정한다.
func _run_clock(delta: float) -> void:
	time_left -= delta
	var sec := int(ceil(time_left))
	if sec != last_sec:
		last_sec = sec
		if sec <= 10 and sec > 0:
			sfx("tick")
	if mode == "judge":
		if not judged and mode_t >= HIT_SECS:
			_judge()
		elif judged and mode_t >= MISS_SECS:
			_cover_pair()
	if time_left <= 0.0 and mode != "clear":
		# 막 뒤집은 두 장은 판정까지 해 준다
		if mode == "judge" and not judged:
			_judge()
		if mode != "clear":
			_time_up()


func _try_flip(i: int) -> void:
	if mode != "play" or i < 0 or i >= cards.size():
		return
	var c := cards[i]
	if c.state != 0 or c.drop < 1.0:
		return
	c.state = 1
	c.want = 1.0
	c.delay = 0.0
	flips += 1
	sfx("flip", randf_range(0.95, 1.1))
	if randf() < 0.75:
		bot_mem[i] = c.kind
	if first < 0:
		first = i
	else:
		second = i
		judged = false
		mode = "judge"
		mode_t = 0.0


func _judge() -> void:
	judged = true
	var a := cards[first]
	var b := cards[second]
	if a.kind != b.kind:
		combo = 0
		a.shake = 0.35
		b.shake = 0.35
		sfx("bad", 1.15, -7.0)
		return
	a.state = 2
	b.state = 2
	a.rim.visible = true
	b.rim.visible = true
	a.bump = 0.35
	b.bump = 0.35
	bot_mem.erase(first)
	bot_mem.erase(second)
	combo += 1
	best_combo = maxi(best_combo, combo)
	found += 1
	pairs_left -= 1
	var pts := 100 + 50 * (mini(combo, 5) - 1)
	score += pts
	burst(a.base + Vector3(0.0, zoom, 0.0), GOLD, 16, 5.0)
	burst(b.base + Vector3(0.0, zoom, 0.0), GOLD, 16, 5.0)
	popup(b.base + Vector3(0.0, 2.0 * zoom, 0.0), "+%d" % pts, GOLD if combo > 1 else WHITE, 60)
	sfx("coin", 1.0 + 0.07 * mini(combo - 1, 6))
	if combo >= 3:
		banner("%d번 연속!" % combo, GOLD, 1.0)
	first = -1
	second = -1
	if pairs_left <= 0:
		_round_clear()
	else:
		mode = "play"
		mode_t = 0.0


## 틀린 두 장을 다시 덮는다.
func _cover_pair() -> void:
	for i: int in [first, second]:
		cards[i].state = 0
		cards[i].want = 0.0
	sfx("flip", 0.8, -4.0)
	first = -1
	second = -1
	mode = "play"
	mode_t = 0.0


func _round_clear() -> void:
	mode = "clear"
	mode_t = 0.0
	var bonus := int(ceil(maxf(time_left, 0.0))) * 5
	score += bonus
	banner("라운드 %d 완료!   시간 보너스 +%d" % [round_i + 1, bonus], GOLD, 2.0)
	sfx("jingle")
	for i in 6:
		var col: Color = GIFT_COLORS[i % GIFT_COLORS.size()]
		burst(Vector3(randf_range(-4.0, 4.0), 1.2, randf_range(-3.5, 3.5)), col, 22, 7.0)


func _time_up() -> void:
	# 못 찾은 카드도 보여 준다
	for c in cards:
		if c.state == 0:
			c.want = 1.0
			c.delay = randf() * 0.4
	flash(Color(1.0, 0.3, 0.2), 0.25)
	_end("시간 끝!", false)


## 결과 화면을 띄운다.
func _end(headline: String, good: bool) -> void:
	finish(["맞춘 쌍  %d" % found, "뒤집은 횟수  %d" % flips, "최대 콤보  x%d" % best_combo,
		"도달 라운드  %d / %d" % [round_i + 1, ROUNDS.size()]], headline, good)


# ================================================================ 입력

func _input_game(event: InputEvent) -> void:
	if auto:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return
		match k.physical_keycode:
			KEY_LEFT, KEY_A:
				_move_cursor(-1, 0)
			KEY_RIGHT, KEY_D:
				_move_cursor(1, 0)
			KEY_UP, KEY_W:
				_move_cursor(0, -1)
			KEY_DOWN, KEY_S:
				_move_cursor(0, 1)
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if not k.echo:
					_try_flip(cur)
	elif event is InputEventMouseMotion:
		var over := _cell_at((event as InputEventMouseMotion).position)
		if over >= 0:
			cur = over
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var hit := _cell_at(mb.position)
			if hit >= 0:
				cur = hit
				_try_flip(hit)


func _move_cursor(dx: int, dy: int) -> void:
	if cards.is_empty():
		return
	@warning_ignore("integer_division")
	var row := posmod(cur / cols + dy, rows)
	var col := posmod(cur % cols + dx, cols)
	cur = row * cols + col
	sfx("click", 1.0, -8.0)


## 화면의 한 점이 가리키는 카드 칸(없으면 -1).
func _cell_at(screen: Vector2) -> int:
	if cam == null or cards.is_empty():
		return -1
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if d.y > -0.001:
		return -1
	var p := o + d * (((CARD_Y + CARD_T * 0.5) * zoom - o.y) / d.y)
	var col := int(round(p.x / (PITCH_X * zoom) + (cols - 1) * 0.5))
	var row := int(round(p.z / (PITCH_Z * zoom) + (rows - 1) * 0.5))
	if col < 0 or col >= cols or row < 0 or row >= rows:
		return -1
	var c := _cell_pos(col, row)
	if absf(p.x - c.x) > (CARD_W * 0.5 + 0.15) * zoom or absf(p.z - c.z) > (CARD_D * 0.5 + 0.15) * zoom:
		return -1
	return row * cols + col


# ================================================================ 늘 도는 것

func _idle(delta: float) -> void:
	_animate(delta)
	# 커서
	var picking := phase == Phase.PLAYING and (mode == "play" or mode == "judge") and cur < cards.size()
	cursor.visible = picking
	if picking:
		var goal := cards[cur].base
		goal.y = 0.03 * zoom
		cursor.position = cursor.position.lerp(goal, minf(delta * 22.0, 1.0))
		var pulse := (1.0 + 0.03 * sin(clock * 6.0)) * zoom
		cursor.scale = Vector3(pulse, zoom, pulse)
		cursor_mat.emission_energy_multiplier = 2.2 + 0.8 * sin(clock * 6.0)
	# 벽난로 불과 트리 전구
	fire_light.light_energy = 4.6 + sin(clock * 11.0) * 0.6 + sin(clock * 27.3) * 0.4
	for i in flames.size():
		var s := sin(clock * (8.0 + i * 2.3) + i * 1.7)
		if i < flames.size() - 1:
			flames[i].scale = Vector3(0.7 - 0.1 * s, 1.5 + 0.45 * s, 1.0)
		else:
			flames[i].scale = Vector3(1.3 + 0.12 * s, 0.9 + 0.1 * s, 1.0)
	for i in twinkles.size():
		var s := 0.75 + 0.35 * sin(clock * (2.0 + i * 0.37) + i)
		twinkles[i].scale = Vector3(s, s, s)


# ================================================================ 자동 플레이

func _auto_play(delta: float) -> void:
	if mode != "play":
		return
	bot_t -= delta
	if bot_t > 0.0:
		return
	bot_t = 0.45
	var pick := _bot_pick()
	if pick >= 0:
		cur = pick
		_try_flip(pick)


## 봇이 뒤집을 칸: 아는 짝이 있으면 그것부터, 없으면 아직 안 본 카드.
func _bot_pick() -> int:
	var down: Array[int] = []
	var unknown: Array[int] = []
	for i in cards.size():
		if cards[i].state == 0:
			down.append(i)
			if not bot_mem.has(i):
				unknown.append(i)
	if down.is_empty():
		return -1
	if first >= 0:
		var want_kind := cards[first].kind
		for i in down:
			if bot_mem.has(i) and int(bot_mem[i]) == want_kind:
				return i
	else:
		var seen := {}
		for i in down:
			if bot_mem.has(i):
				var k := int(bot_mem[i])
				if seen.has(k):
					return i
				seen[k] = i
	if not unknown.is_empty():
		return unknown[randi() % unknown.size()]
	return down[randi() % down.size()]
