extends "res://common/game.gd"
## 10 선물 분류 공장
## 벨트를 타고 오는 선물을 같은 색 자루로 보낸다.
## 석탄은 난로에 버리고, 황금 선물은 아무 자루에나 넣어도 된다.

const BELT_Y := 0.9            # 벨트 윗면 높이
const BELT_W := 4.4            # 벨트 너비
const BELT_FAR := -32.0        # 벨트가 시작되는 곳(뒷벽 너머)
const SPAWN_Z := -29.5         # 선물이 생기는 곳(벽 뒤라 안 보인다)
const WALL_Z := -24.0          # 뒷벽 앞면
const BELT_END := 2.0          # 벨트 끝. 여기를 넘으면 떨어진다
const ZONE_FAR := -7.0         # 분류 구역이 시작되는 곳
const ZONE_EARLY := 0.7        # 선물 앞면이 구역 선에 닿으면 바로 보낼 수 있다
const RAMP := 110.0            # 이 시간(초)에 걸쳐 가장 빨라진다
const STRIPE_GAP := 1.7
const FIRE_BIN := 3            # 보낼 곳: 0 빨강(←) · 1 초록(↓) · 2 파랑(→) · 3 난로(↑)
const COAL := 3                # 물건 종류: 0 빨강 · 1 초록 · 2 파랑 · 3 석탄 · 4 황금
const GOLDEN := 4
const KIND_COLORS := [Color(0.86, 0.12, 0.16), Color(0.1, 0.62, 0.3), Color(0.16, 0.42, 0.9)]
# 색이 헷갈려도 모양으로 알 수 있게: 빨강은 정육면체, 초록은 길쭉, 파랑은 납작
const KIND_SIZES := [Vector3(1.7, 1.7, 1.7), Vector3(1.45, 2.2, 1.45), Vector3(2.3, 1.2, 1.8)]
const BIN_POS := [Vector3(-11.0, 0.0, -2.5), Vector3(0.0, 0.0, 7.6), Vector3(11.0, 0.0, -2.5)]
const FIRE_POS := Vector3(0.0, 6.4, -24.0)

var bins: Array[Dictionary] = []      # {node, mouth} - 0~2 자루, 3 난로
var items: Array[Dictionary] = []     # 벨트 위 물건 {node, kind} - 맨 앞이 0번
var flying: Array[Dictionary] = []    # 날아가는 물건 {node, kind, bin, from, to, u, dur}
var stripes: Array[MeshInstance3D] = []
var stripe_off := 0.0
var belt_speed := 5.0
var gap_left := 0.0                   # 다음 물건이 나오기까지 벨트가 더 흘러야 하는 거리
var lives := 3
var combo := 0
var best_combo := 0
var sorted_n := 0
var wrong_n := 0
var missed_n := 0
var coal_seen := false
var gold_seen := false
var speed_stage := 0
var fire_boost := 0.0
var intro_until := 0.0               # 이 시각(t)까지는 새 물건 안내를 다른 알림이 덮지 않는다
var marker: MeshInstance3D
var santa_node: Node3D
var fire_light: OmniLight3D
var fire_glow: MeshInstance3D
var arrow_labels: Array[Label3D] = []   # 0~2 자루 화살표, 3 난로 화살표
var fire_arrow: Label3D
# 자동 플레이
var bot_id := 0
var bot_wait := 0.0


func _setup() -> void:
	how = "←  ↓  →   같은 색 자루로 보내기  (A · S · D · 마우스도 OK)\n↑   석탄은 난로에 버리기  (W)\n\n빛나는 분류 구역에 들어온 맨 앞 선물이 날아가요.\n자루를 틀리거나 벨트 끝에서 떨어뜨리면 목숨을 잃어요.\n황금 선물은 아무 자루나 좋고 점수는 두 배!\n30 콤보마다 목숨이 하나 돌아와요."
	music_file = "music_cheerful.mp3"
	make_world("indoor", {"shadow_dist": 80.0})
	make_cam(Vector3(0.0, 15.0, 20.5), Vector3(0.0, 1.5, -5.5), 49.0)
	_build_room()
	_build_belt()
	_build_bins()
	_build_decor()
	marker = ring(self, 1.6, Vector3.ZERO, mat(Color(0.75, 0.95, 1.0), 3.0), 0.11)
	marker.visible = false
	# 제목 화면에서 벨트 위를 흘러가는 견본
	var demo := [0, 2, 1, 0, 1, 2]
	for i in demo.size():
		_spawn(int(demo[i]), -1.5 - i * 5.2)


func _begin() -> void:
	for it in items:
		(it["node"] as Node3D).queue_free()
	items.clear()
	for f in flying:
		(f["node"] as Node3D).queue_free()
	flying.clear()
	lives = 3
	combo = 0
	best_combo = 0
	sorted_n = 0
	wrong_n = 0
	missed_n = 0
	coal_seen = false
	gold_seen = false
	speed_stage = 0
	intro_until = 0.0
	belt_speed = 5.0
	# 처음 세 개는 미리 벨트에 올려 둔다(세 가지 색을 하나씩)
	var first := [0, 1, 2]
	first.shuffle()
	for i in 3:
		_spawn(int(first[i]), -13.0 - i * 7.5)
	gap_left = 6.0
	lbl_left.add_theme_color_override("font_color", RED)
	hint("←  빨강      ↓  초록      →  파랑", 7.0)


func _tick(delta: float) -> void:
	var level := clampf(t / RAMP, 0.0, 1.0)
	belt_speed = lerpf(5.0, 12.0, level)
	var move := belt_speed * delta

	# 새 물건
	gap_left -= move
	if gap_left <= 0.0:
		gap_left += lerpf(7.5, 5.8, level) * randf_range(0.92, 1.12)
		_spawn(_pick_kind(), SPAWN_Z)

	# 벨트 위 물건 이동
	for i in range(items.size() - 1, -1, -1):
		var n: Node3D = items[i]["node"]
		n.position.z += move
		if n.position.z > BELT_END + 0.5:
			var it: Dictionary = items[i]
			items.remove_at(i)
			_fall(it)
			if phase != Phase.PLAYING:
				return

	# 지금 보낼 수 있는 물건 밑에 빛 고리
	var front := _front()
	marker.visible = front != null
	if front:
		marker.position = Vector3(front.position.x, BELT_Y + 0.07, front.position.z)
		var s := 1.0 + 0.08 * sin(clock * 10.0)
		marker.scale = Vector3(s, 1.0, s)

	var stage := int((belt_speed - 5.0) / 2.0)
	if stage > speed_stage:
		speed_stage = stage
		_notice("벨트가 빨라져요!", ICE, 1.4)
		sfx("whoosh", 0.8)

	var right := "분류 %d개" % sorted_n
	if combo >= 2:
		right = "콤보 %d  ·  점수 x%d" % [combo, _mult()]
	set_hud(hearts(lives, 3), str(score), right)


func _idle(delta: float) -> void:
	# 벨트 줄무늬: 진행 중에는 벨트 속도로, 제목 화면에서는 천천히, 끝나면 멈춘다
	var sp := 0.0
	if phase == Phase.PLAYING:
		sp = belt_speed
	elif phase == Phase.TITLE:
		sp = 2.5
		for it in items:
			var n: Node3D = it["node"]
			n.position.z += sp * delta
			if n.position.z > BELT_END - 0.6:
				n.position.z = SPAWN_Z
	stripe_off = fmod(stripe_off + sp * delta, STRIPE_GAP)
	for i in stripes.size():
		stripes[i].position.z = BELT_FAR + i * STRIPE_GAP + stripe_off
	_move_flying(delta)
	# 난로 불빛 일렁임
	fire_boost = maxf(fire_boost - delta * 9.0, 0.0)
	var flick := 1.0 + 0.12 * sin(clock * 9.0) + 0.08 * sin(clock * 23.0)
	fire_light.light_energy = 3.0 * flick + fire_boost
	var gs := flick + fire_boost * 0.12
	fire_glow.scale = Vector3(gs, gs, gs)


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT, KEY_A:
				_sort(0)
			KEY_DOWN, KEY_S:
				_sort(1)
			KEY_RIGHT, KEY_D:
				_sort(2)
			KEY_UP, KEY_W:
				_sort(FIRE_BIN)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 마우스: 누른 곳에서 가장 가까운 자루(또는 난로)로 보낸다
		var mp: Vector2 = event.position
		var best := -1
		var best_d := 170.0
		for i in bins.size():
			var mouth: Vector3 = bins[i]["mouth"]
			var d := cam.unproject_position(mouth).distance_to(mp)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			_sort(best)


# ---------------------------------------------------------------- 진행

func _mult() -> int:
	return mini(1 + int(float(combo) / 5.0), 8)


## 콤보·속도 알림. 새 물건(석탄·황금) 안내가 떠 있는 동안에는 덮어쓰지 않는다.
func _notice(text: String, color: Color, secs := 1.6) -> void:
	if t >= intro_until:
		banner(text, color, secs)


## 분류 구역에 들어와 있는 맨 앞 물건(없으면 null).
func _front() -> Node3D:
	if items.is_empty():
		return null
	var n: Node3D = items[0]["node"]
	return n if n.position.z >= ZONE_FAR - ZONE_EARLY else null


func _pick_kind() -> int:
	if t >= 25.0 and not coal_seen:
		coal_seen = true
		banner("석탄 등장!   ↑ 로 난로에 버리세요", Color(1.0, 0.7, 0.4), 3.2)
		intro_until = t + 3.2
		hint("석탄은  ↑  (또는 W)  로 난로에", 6.0)
		sfx("thud")
		return COAL
	if t >= 45.0 and not gold_seen:
		gold_seen = true
		banner("황금 선물!   아무 자루나 OK · 점수 2배", GOLD, 3.2)
		intro_until = t + 3.2
		hint("황금 선물은 아무 자루나 좋아요 (난로는 안 돼요)", 6.0)
		sfx("power")
		return GOLDEN
	var r := randf()
	if coal_seen and r < 0.16:
		return COAL
	if gold_seen and r > 0.92:
		return GOLDEN
	return randi() % 3


func _spawn(kind: int, z: float) -> void:
	var n: Node3D
	var half := 0.8
	if kind == COAL:
		n = _make_coal()
		half = 0.72
	elif kind == GOLDEN:
		n = gift(self, Vector3(1.8, 1.8, 1.8), Vector3.ZERO, Color(1.0, 0.76, 0.12), Color(1, 1, 1))
		glow(n, Vector3(0.0, 0.3, 0.0), 5.0, Color(1.0, 0.85, 0.3, 0.45))
		half = 0.9
	else:
		var size: Vector3 = KIND_SIZES[kind]
		n = gift(self, size, Vector3.ZERO, KIND_COLORS[kind])
		half = size.y * 0.5
	n.position = Vector3(randf_range(-0.3, 0.3), BELT_Y + half, z)
	n.rotation.y = randf_range(-0.2, 0.2)
	items.append({"node": n, "kind": kind})


## 울퉁불퉁한 검은 석탄 덩어리(불씨가 살짝 남아 있다).
func _make_coal() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var black := shared_mat(Color(0.05, 0.05, 0.06), 0.0, 0.35)
	var lumps := [[Vector3(0.0, 0.0, 0.0), 0.72], [Vector3(0.45, -0.2, 0.2), 0.5],
		[Vector3(-0.42, -0.22, -0.15), 0.52], [Vector3(0.05, -0.15, -0.45), 0.48],
		[Vector3(-0.1, 0.35, 0.25), 0.42]]
	for l: Array in lumps:
		var s := sphere(n, float(l[1]), l[0], black)
		(s.mesh as SphereMesh).radial_segments = 7
		(s.mesh as SphereMesh).rings = 4
		s.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
		s.scale = Vector3(1.0, randf_range(0.78, 0.95), randf_range(0.85, 1.1))
	var ember := shared_mat(Color(1.0, 0.4, 0.08), 3.0)
	sphere(n, 0.1, Vector3(0.3, 0.42, 0.5), ember)
	sphere(n, 0.08, Vector3(-0.35, 0.2, 0.55), ember)
	sphere(n, 0.07, Vector3(0.55, 0.05, 0.45), ember)
	return n


## 맨 앞 물건을 bin 번 자루(3 은 난로)로 날려 보낸다.
func _sort(bin: int) -> void:
	# 누른 쪽 화살표가 톡 튀어 어느 키가 먹었는지 알려 준다
	var arrow := arrow_labels[bin]
	arrow.scale = Vector3(1.45, 1.45, 1.45)
	create_tween().tween_property(arrow, "scale", Vector3.ONE, 0.18)
	if _front() == null:
		sfx("tap", 0.8, -8.0)
		return
	var it: Dictionary = items.pop_front()
	var n: Node3D = it["node"]
	var to: Vector3 = bins[bin]["mouth"]
	flying.append({"node": n, "kind": it["kind"], "bin": bin, "from": n.position, "to": to,
		"u": 0.0, "dur": 0.5 if bin == FIRE_BIN else 0.34})
	sfx("whoosh", randf_range(1.15, 1.35), -7.0)


func _move_flying(delta: float) -> void:
	for i in range(flying.size() - 1, -1, -1):
		var f: Dictionary = flying[i]
		var n: Node3D = f["node"]
		var u := minf(float(f["u"]) + delta / float(f["dur"]), 1.0)
		f["u"] = u
		var from: Vector3 = f["from"]
		var to: Vector3 = f["to"]
		var arc := 4.5 if int(f["bin"]) == FIRE_BIN else 3.4
		n.position = from.lerp(to, u) + Vector3(0.0, sin(u * PI) * arc, 0.0)
		n.rotate_object_local(Vector3(0.94, 0.0, 0.34).normalized(), delta * 11.0)
		var s := lerpf(1.0, 0.55, u * u)
		n.scale = Vector3(s, s, s)
		if u >= 1.0:
			flying.remove_at(i)
			n.queue_free()
			if phase == Phase.PLAYING:
				_judge(int(f["kind"]), int(f["bin"]), to)


## 자루(난로)에 닿은 물건이 맞는 곳에 왔는지 따진다.
func _judge(kind: int, bin: int, at: Vector3) -> void:
	var ok := false
	if kind == COAL:
		ok = bin == FIRE_BIN
	elif kind == GOLDEN:
		ok = bin != FIRE_BIN
	else:
		ok = bin == kind
	var px := 160 if bin == FIRE_BIN else (64 if bin == 1 else 100)
	if not ok:
		wrong_n += 1
		var msg := "색이 달라요!"
		if kind == COAL:
			msg = "석탄은 난로로!"
		elif bin == FIRE_BIN:
			msg = "선물이 타 버렸어요!"
		_lose_life(at, msg, int(px * 0.62))
		return
	sorted_n += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	var pts := 10 * _mult()
	if kind == GOLDEN:
		pts *= 2
		score += pts
		_pop(at + Vector3(0.0, 0.8, 0.0), "+%d" % pts, GOLD, px + 20)
		burst(at, GOLD, 36, 9.0)
		sfx("coin")
	elif kind == COAL:
		score += pts
		_pop(at + Vector3(0.0, -1.6, 1.5), "+%d" % pts, Color(1.0, 0.7, 0.4), px)
		burst(at, Color(1.0, 0.5, 0.1), 24, 7.0)
		fire_boost = 5.0
		sfx("crack", 0.8, -2.0)
	else:
		score += pts
		_pop(at + Vector3(0.0, 0.8, 0.0), "+%d" % pts, WHITE, px)
		burst(at, (KIND_COLORS[kind] as Color).lightened(0.35), 12, 5.0)
		sfx("pop", 1.0 + 0.025 * mini(combo, 20))
	if bin != FIRE_BIN:
		var sack: Node3D = bins[bin]["node"]
		var tw := create_tween()
		tw.tween_property(sack, "scale", Vector3(1.13, 0.87, 1.13), 0.06)
		tw.tween_property(sack, "scale", Vector3.ONE, 0.16)
	if combo % 30 == 0 and lives < 3:
		# 오래 안 틀리면 목숨이 하나 돌아온다
		lives += 1
		_notice("%d 콤보!   목숨 +1" % combo, GREEN, 2.0)
		sfx("power")
		_cheer()
	elif combo % 10 == 0:
		_notice("%d 콤보!" % combo, GOLD)
		sfx("jingle")
		_cheer()
	elif combo % 5 == 0:
		sfx("bounce", 1.2, -4.0)


## 벨트 끝까지 온 물건은 낙하 구멍으로 떨어진다.
func _fall(it: Dictionary) -> void:
	var n: Node3D = it["node"]
	missed_n += 1
	var tw := create_tween()
	tw.tween_property(n, "position", Vector3(n.position.x, -0.2, BELT_END + 1.0), 0.22)
	tw.parallel().tween_property(n, "rotation:x", 1.5, 0.22)
	tw.tween_callback(n.queue_free)
	_lose_life(Vector3(0.0, BELT_Y + 0.6, BELT_END + 0.4), "놓쳤어요!", 60)


## 떠오르며 사라지는 글자. 테두리도 함께 옅어져 끝까지 깔끔하다.
func _pop(pos: Vector3, text: String, color: Color, px: int, edge := Color(0.0, 0.02, 0.1),
		rise := 2.5, secs := 0.8) -> Label3D:
	var l := label3d(self, text, pos, px, color)
	l.no_depth_test = true
	l.outline_modulate = edge
	var tw := create_tween()
	tw.tween_property(l, "position:y", pos.y + rise, secs)
	tw.parallel().tween_property(l, "modulate:a", 0.0, secs * 0.45).set_delay(secs * 0.55)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, secs * 0.45).set_delay(secs * 0.55)
	tw.tween_callback(l.queue_free)
	return l


func _lose_life(at: Vector3, msg: String, px := 96) -> void:
	lives -= 1
	combo = 0
	# 경고 글자: 어떤 배경에서도 읽히게 흰 글자에 굵은 붉은 테두리
	var l := _pop(at + Vector3(0.0, 1.0, 0.0), msg, WHITE, px, Color(0.75, 0.04, 0.04), 2.0, 1.1)
	l.outline_size = int(px * 0.4)
	burst(at, Color(0.55, 0.55, 0.6), 18, 6.0)
	shake(0.5)
	flash()
	sfx("bad")
	if lives <= 0:
		marker.visible = false
		finish(["분류한 선물  %d개" % sorted_n, "최대 콤보  x%d" % best_combo,
			"버틴 시간  %d초" % int(t), "잘못 넣음 %d번  ·  놓침 %d번" % [wrong_n, missed_n]],
			"공장이 멈췄어요!")


func _auto_play(delta: float) -> void:
	var front := _front()
	if front == null:
		return
	if bot_id != front.get_instance_id():
		# 새 물건이 구역에 들어왔다: 조금 있다가 누른다(가끔은 한눈판다)
		bot_id = front.get_instance_id()
		bot_wait = randf_range(0.05, 0.25)
		if randf() < 0.05:
			bot_wait += randf_range(0.4, 0.8)
	bot_wait -= delta
	if bot_wait > 0.0:
		return
	var kind: int = items[0]["kind"]
	var want := kind
	if kind == COAL:
		want = FIRE_BIN
	elif kind == GOLDEN:
		want = randi() % 3
	# 실수: 처음엔 드물고(1.5%), 벨트가 빨라질수록 가파르게 늘어 끝내 판이 끝난다
	var level := clampf(t / RAMP, 0.0, 1.0)
	if randf() < 0.015 + 0.1 * level * level:
		want = (want + 1 + randi() % 3) % 4
	_sort(want)


# ---------------------------------------------------------------- 공장 만들기

func _build_room() -> void:
	# 마루
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(96.0, 72.0)
	add_mesh(self, floor_mesh, Vector3(0.0, 0.0, -8.0), mat(Color(0.52, 0.32, 0.18), 0.0, 0.8))
	var seam := mat(Color(0.34, 0.2, 0.11))
	for i in 33:
		box(self, Vector3(0.07, 0.02, 72.0), Vector3(-48.0 + i * 3.0, 0.0, -8.0), seam)

	# 뒷벽: 가운데 아래에 선물이 나오는 구멍
	var wall := mat(Color(0.52, 0.14, 0.13), 0.0, 0.9)
	var trim := mat(Color(0.3, 0.17, 0.1), 0.0, 0.8)
	var hw := 2.8
	var hh := 4.1
	for sgn: float in [-1.0, 1.0]:
		box(self, Vector3(40.0, 16.0, 1.0), Vector3(sgn * (hw + 20.0), 8.0, WALL_Z - 0.5), wall)
		box(self, Vector3(40.0, 0.7, 0.16), Vector3(sgn * (hw + 20.0), 0.35, WALL_Z + 0.08), trim)
		box(self, Vector3(0.5, hh + 0.5, 0.5), Vector3(sgn * (hw + 0.25), (hh + 0.5) * 0.5, WALL_Z + 0.1), trim)
		# 옆벽
		box(self, Vector3(1.0, 16.0, 64.0), Vector3(sgn * 24.0, 8.0, WALL_Z + 31.0), mat(Color(0.43, 0.12, 0.12), 0.0, 0.9))
	box(self, Vector3(hw * 2.0, 16.0 - hh, 1.0), Vector3(0.0, hh + (16.0 - hh) * 0.5, WALL_Z - 0.5), wall)
	box(self, Vector3(hw * 2.0 + 1.0, 0.5, 0.5), Vector3(0.0, hh + 0.25, WALL_Z + 0.1), trim)
	# 구멍 안쪽은 캄캄하게
	var dark := mat(Color(0.02, 0.02, 0.02))
	box(self, Vector3(hw * 2.0 + 2.0, 0.04, 10.0), Vector3(0.0, 0.02, WALL_Z - 5.5), dark)
	box(self, Vector3(hw * 2.0 + 2.0, hh + 1.0, 0.2), Vector3(0.0, hh * 0.5, WALL_Z - 10.0), dark)

	# 선물이 놓인 선반
	for sgn: float in [-1.0, 1.0]:
		for row in 2:
			var y := 2.5 + row * 3.0
			box(self, Vector3(11.4, 0.24, 1.6), Vector3(sgn * 10.6, y, WALL_Z + 0.8), trim)
			for k in 6:
				model(self, str(PRESENTS[(k + row * 2) % PRESENTS.size()]),
					Vector3(sgn * (5.9 + k * 1.86), y + 0.12, WALL_Z + 0.8), randf_range(-30.0, 30.0), 2.3)
		_window(Vector3(sgn * 12.0, 10.2, WALL_Z + 0.1))

	# 벽 위쪽의 꼬마전구 줄
	var bulbs := [Color(1.0, 0.25, 0.2), Color(0.3, 1.0, 0.4), Color(1.0, 0.85, 0.3), Color(0.35, 0.6, 1.0)]
	for i in 37:
		var x := -22.5 + i * 1.25
		var y := 13.2 - 0.9 * absf(sin(i * PI / 6.0))
		sphere(self, 0.2, Vector3(x, y, WALL_Z + 0.25), shared_mat(bulbs[i % 4], 3.0))

	_build_furnace()


## 창밖으로 밤빛이 비치는 창문.
func _window(pos: Vector3) -> void:
	var frame := shared_mat(Color(0.3, 0.17, 0.1), 0.0, 0.8)
	box(self, Vector3(5.0, 3.6, 0.2), pos, frame)
	box(self, Vector3(4.4, 3.0, 0.26), pos, shared_mat(Color(0.12, 0.2, 0.5), 1.3))
	box(self, Vector3(0.16, 3.0, 0.32), pos, frame)
	box(self, Vector3(4.4, 0.16, 0.32), pos, frame)
	box(self, Vector3(5.2, 0.24, 0.7), pos + Vector3(0.0, -1.9, 0.2), shared_mat(Color(0.95, 0.97, 1.0)))
	glow(self, pos + Vector3(1.1, 0.75, 0.25), 1.3, Color(1.0, 0.95, 0.75, 0.9))


## 석탄을 버리는 난로(선물 구멍 위).
func _build_furnace() -> void:
	var brick := mat(Color(0.4, 0.2, 0.15), 0.0, 0.9)
	var iron := mat(Color(0.14, 0.14, 0.16), 0.0, 0.45)
	box(self, Vector3(5.6, 4.2, 1.4), FIRE_POS + Vector3(0.0, 0.0, 0.7), brick)
	box(self, Vector3(6.1, 0.4, 1.7), FIRE_POS + Vector3(0.0, 2.2, 0.8), iron)
	box(self, Vector3(6.1, 0.4, 1.7), FIRE_POS + Vector3(0.0, -2.2, 0.8), iron)
	var hole := cylinder(self, 1.5, 0.2, FIRE_POS + Vector3(0.0, 0.0, 1.36), mat(Color(1.0, 0.3, 0.05), 1.7))
	hole.rotation.x = PI * 0.5
	var rim := ring(self, 1.56, FIRE_POS + Vector3(0.0, 0.0, 1.46), iron, 0.2)
	rim.rotation.x = PI * 0.5
	cylinder(self, 0.6, 8.0, FIRE_POS + Vector3(0.0, 6.2, 0.8), iron)
	fire_glow = glow(self, FIRE_POS + Vector3(0.0, 0.0, 1.8), 6.5, Color(1.0, 0.45, 0.12, 0.3))
	fire_light = omni(self, FIRE_POS + Vector3(0.0, -0.6, 3.5), Color(1.0, 0.55, 0.2), 3.0, 14.0)
	fire_arrow = label3d(self, "↑", FIRE_POS + Vector3(0.0, 0.0, 1.9), 190)
	fire_arrow.no_depth_test = true


func _build_belt() -> void:
	var length := BELT_END - BELT_FAR
	var mid := (BELT_END + BELT_FAR) * 0.5
	# 나무 몸통과 고무 띠
	box(self, Vector3(BELT_W + 0.5, BELT_Y - 0.25, length), Vector3(0.0, (BELT_Y - 0.25) * 0.5, mid),
		mat(Color(0.33, 0.19, 0.1), 0.0, 0.8))
	box(self, Vector3(BELT_W, 0.25, length), Vector3(0.0, BELT_Y - 0.125, mid), mat(Color(0.3, 0.32, 0.38), 0.0, 0.7))
	var stripe_mat := mat(Color(0.44, 0.46, 0.53), 0.0, 0.7)
	for i in int(length / STRIPE_GAP):
		stripes.append(box(self, Vector3(BELT_W - 0.3, 0.03, 0.2),
			Vector3(0.0, BELT_Y + 0.015, BELT_FAR + i * STRIPE_GAP), stripe_mat))
	var rail := mat(Color(0.68, 0.7, 0.74), 0.0, 0.3)
	rail.metallic = 0.6
	for sgn: float in [-1.0, 1.0]:
		box(self, Vector3(0.24, 0.4, length), Vector3(sgn * (BELT_W * 0.5 + 0.12), BELT_Y, mid), rail)

	# 분류 구역: 바닥의 옅은 빛과 빛나는 난간, 시작선, 사탕 지팡이 기둥
	var zone_len := BELT_END - ZONE_FAR
	var zone_mid := (BELT_END + ZONE_FAR) * 0.5
	box(self, Vector3(BELT_W, 0.02, zone_len), Vector3(0.0, BELT_Y + 0.002, zone_mid), mat(Color(1.0, 0.86, 0.4, 0.22), 1.0))
	var lit := mat(GOLD, 1.6)
	for sgn: float in [-1.0, 1.0]:
		box(self, Vector3(0.3, 0.46, zone_len), Vector3(sgn * (BELT_W * 0.5 + 0.12), BELT_Y + 0.02, zone_mid), lit)
		model(self, "candy-cane-red", Vector3(sgn * (BELT_W * 0.5 + 1.0), 0.0, ZONE_FAR), 90.0 - sgn * 90.0, 7.0)
	box(self, Vector3(BELT_W, 0.04, 0.18), Vector3(0.0, BELT_Y + 0.02, ZONE_FAR), lit)

	# 벨트 끝의 낙하 구멍(노랑·검정 띠)
	box(self, Vector3(BELT_W + 0.5, 0.7, 1.6), Vector3(0.0, 0.35, BELT_END + 0.8), mat(Color(0.04, 0.04, 0.05)))
	var w := (BELT_W + 0.5) / 8.0
	for i in 8:
		var c := Color(1.0, 0.8, 0.1) if i % 2 == 0 else Color(0.08, 0.08, 0.08)
		box(self, Vector3(w, 0.14, 0.16), Vector3(-(BELT_W + 0.5) * 0.5 + w * (i + 0.5), 0.74, BELT_END + 1.56),
			shared_mat(c, 0.6 if i % 2 == 0 else 0.0))


func _build_bins() -> void:
	var arrows := ["←", "↓", "→"]
	for i in 3:
		var pos: Vector3 = BIN_POS[i]
		var color: Color = KIND_COLORS[i]
		# 카메라 바로 앞의 초록 자루는 벨트 끝을 가리지 않게 조금 작다
		var k := 0.8 if i == 1 else 1.0
		var n := Node3D.new()
		n.position = pos
		add_child(n)
		var sack := Node3D.new()
		sack.scale = Vector3(k, k, k)
		n.add_child(sack)
		var cloth := mat(color, 0.25, 0.85)
		var body := sphere(sack, 2.2, Vector3(0.0, 1.65, 0.0), cloth)
		body.scale = Vector3(1.0, 0.8, 1.0)
		cylinder(sack, 1.35, 0.9, Vector3(0.0, 3.1, 0.0), cloth, 1.62)
		ring(sack, 1.62, Vector3(0.0, 3.55, 0.0), mat(color.lightened(0.35), 0.4), 0.16)
		cylinder(sack, 1.52, 0.05, Vector3(0.0, 3.5, 0.0), mat(Color(0.05, 0.03, 0.03)))
		ring(sack, 1.4, Vector3(0.0, 2.72, 0.0), mat(Color(1.0, 0.92, 0.65), 0.2), 0.09)
		bins.append({"node": n, "mouth": pos + Vector3(0.0, 3.4 * k, 0.0)})
		var at := pos + (Vector3(0.0, 2.7, 1.3) if i == 1 else Vector3(0.0, 1.7, 2.4))
		var l := label3d(self, str(arrows[i]), at, 110 if i == 1 else 150)
		arrow_labels.append(l)
		l.no_depth_test = true
	# 4번째 '자루'는 난로
	bins.append({"node": fire_glow, "mouth": FIRE_POS + Vector3(0.0, 0.0, 1.3)})
	arrow_labels.append(fire_arrow)


func _build_decor() -> void:
	santa_node = santa(self, Vector3(-14.0, 0.0, 2.5), 70.0, 1.8)
	model(self, "reindeer", Vector3(14.5, 0.0, 3.0), -70.0, 2.8)
	model(self, "tree-decorated-snow", Vector3(18.0, 0.0, -18.5), 30.0, 4.4)
	for i in 5:
		var ang := i * 1.3 + 2.0
		model(self, str(PRESENTS[i % PRESENTS.size()]),
			Vector3(18.0 + cos(ang) * 4.0, 0.0, -18.5 + sin(ang) * 3.6), randf() * 360.0, 2.6)
	# 왼쪽 구석: 포장을 마친 큰 상자 더미
	gift(self, Vector3(3.0, 2.6, 3.0), Vector3(-19.0, 1.3, -20.0), GIFT_COLORS[4])
	gift(self, Vector3(2.4, 2.0, 2.4), Vector3(-15.6, 1.0, -21.0), GIFT_COLORS[5])
	gift(self, Vector3(2.0, 1.6, 2.0), Vector3(-18.8, 3.4, -20.2), GIFT_COLORS[3])
	# 등불
	for sgn: float in [-1.0, 1.0]:
		var at := Vector3(sgn * 17.0, 0.0, -10.5)
		model(self, "lantern", at, 0.0, 2.0)
		glow(self, at + Vector3(0.0, 2.9, 0.0), 2.6, Color(1.0, 0.7, 0.35, 0.6))
		omni(self, at + Vector3(0.0, 3.4, 0.0), Color(1.0, 0.72, 0.4), 2.2, 11.0)
		# 산타와 루돌프가 선 앞쪽도 따뜻하게
		omni(self, Vector3(sgn * 12.0, 5.0, 6.0), Color(1.0, 0.8, 0.6), 1.2, 12.0)


## 지켜보던 산타가 기뻐서 폴짝 뛴다.
func _cheer() -> void:
	play_anim(santa_node, "Jump", "Idle")
	var tw := create_tween()
	tw.tween_property(santa_node, "position:y", 1.3, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(santa_node, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
