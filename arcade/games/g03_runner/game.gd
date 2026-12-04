extends "res://common/game.gd"
## 03 루돌프 달리기
## 세 줄 눈길을 끝없이 달린다. 높은 장애물은 옆줄로 피하고, 낮은 장애물은 뛰어넘는다.

const LANES := [-3.2, 0.0, 3.2]
const JUMP_V := 18.3         # 점프 높이 약 3.2, 체공 약 0.7초
const GRAVITY := 52.0
const SPEED_MIN := 16.0
const SPEED_MAX := 34.0
const RAMP_TIME := 110.0     # 이만큼 지나면 최고 속도
const AHEAD := 190.0         # 앞쪽으로 미리 만들어 두는 거리
const BEHIND := 70.0         # 지나간 뒤에도 남겨 두는 거리(제목·결과 화면은 뒤쪽을 돌아본다)
const NONE := 0
const LOW := 1               # 뛰어넘을 수 있는 것
const TALL := 2              # 반드시 피해야 하는 것
const SHOW_FOV := 46.0       # 제목·결과 화면 카메라
const SHOW_YAW := 28.0       # 그때 루돌프를 화면 한쪽으로 밀어 두는 각도(가운데 안내 상자를 피한다)

var runner: Node3D           # 위치
var body: Node3D             # 몸짓(통통 튀기, 기울기, 쓰러지기)
var fx: Node3D               # 루돌프와 함께 앞으로 가는 효과(글자·반짝이·바람 줄)
var dust: CPUParticles3D
var breath: CPUParticles3D
var wind: CPUParticles3D
var road: MeshInstance3D
var face_light: OmniLight3D
var stars: Node3D
var lane := 1
var px := 0.0
var py := 0.0
var vy := 0.0
var pz := 0.0
var start_z := 0.0
var cam_x := 0.0
var view := 0.0              # 카메라: 0 = 앞에서 얼굴을 보여 줌(제목·결과), 1 = 뒤에서 따라감
var view_side := -1.0        # 보여 줄 때 카메라가 서는 쪽(-1 = 왼쪽)
var fall := 0.0              # 쓰러진 정도(결과 화면)
var lean := 0.0
var turn := 0.0
var stride := 0.0
var speed := SPEED_MIN
var top_speed := 0.0
var lives := 3
var invuln := 0.0
var slow_t := 0.0
var jump_buf := 0.0
var bonus := 0
var canes := 0
var chain := 0
var chain_t := 0.0
var next_mark := 500
var rows_made := 0
var row_z := -45.0           # 다음 장애물 줄이 생길 자리
var side_z := BEHIND         # 다음 길가 나무가 생길 자리
var dash_z := BEHIND         # 다음 줄 표시가 생길 자리
var lamp_z := BEHIND - 10.0  # 다음 길가 등불이 생길 자리
var lamp_side := 1.0
var house_z := -40.0
var house_spots: Array[Vector3] = []
var jump_hint_z := 0.0
var jump_hinted := false
var rows: Array[Dictionary] = []      # {z, kinds, nodes, heights, guide} (+ bot: 자동 플레이의 판단)
var pickups: Array[Dictionary] = []   # {node, kind}
var scenery: Array[Node3D] = []
var dash_mesh: BoxMesh
var dash_mat: StandardMaterial3D
var spark_cane: QuadMesh
var spark_gold: QuadMesh
var spark_snow: QuadMesh
var shrink: Curve
# 자동 플레이가 대신 누르는 입력
var bot_move := 0
var bot_jump := false
var bot_down := false
var bot_wait := 0.0


func _setup() -> void:
	how = "A / D  옆줄로 옮기기\nSpace  점프  ·  S  빨리 내려오기\n\n나무·눈사람·가로등은 옆으로 피하고\n바위·벤치·썰매는 뛰어넘어요.\n사탕 지팡이와 황금 선물을 모으세요!\n목숨은 세 개, 갈수록 빨라져요."
	make_world("dusk", {"fog_d": 0.0085, "shadow_dist": 110.0})
	make_ground(Vector2(1000.0, 1000.0))
	make_snow(2000, Vector3(22.0, 1.0, 97.0), Vector3(0.0, 18.0, 0.0))
	make_cam(Vector3(0.0, 5.6, 9.5), Vector3(0.0, 2.2, -10.0), 62.0)

	# 다져진 눈길, 가장자리 띠, 줄 표시
	var pm := PlaneMesh.new()
	pm.size = Vector2(10.4, 1000.0)
	road = add_mesh(self, pm, Vector3(0.0, 0.05, 0.0), mat(Color(0.66, 0.7, 0.88), 0.0, 0.55))
	var em := PlaneMesh.new()
	em.size = Vector2(0.3, 1000.0)
	var edge_mat := mat(Color(1.0, 1.0, 1.0), 0.2)
	for sx: float in [-5.2, 5.2]:
		add_mesh(road, em, Vector3(sx, 0.03, 0.0), edge_mat)
	dash_mesh = BoxMesh.new()
	dash_mesh.size = Vector3(0.18, 0.05, 2.6)
	dash_mat = mat(Color(1.0, 1.0, 1.0), 0.25)

	# 루돌프: runner(위치) → body(몸짓) → 모델(뒤돌아 -Z 를 봄). 코에는 빨간 불
	runner = Node3D.new()
	add_child(runner)
	body = Node3D.new()
	runner.add_child(body)
	var deer := model(body, "reindeer", Vector3.ZERO, 180.0, 2.6)
	sphere(deer, 0.052, Vector3(0.0, 0.69, 0.45), mat(Color(1.0, 0.1, 0.1), 5.0))
	glow(deer, Vector3(0.0, 0.69, 0.5), 0.4, Color(1.0, 0.2, 0.15, 0.6))
	# 제목·결과 화면에서 얼굴을 밝혀 주는 불빛(해가 등 뒤에 있어 얼굴이 그늘진다)
	face_light = omni(runner, Vector3(-2.2, 2.6, -4.5), Color(1.0, 0.86, 0.72), 0.0, 11.0)

	# 효과에 쓰는 것들
	fx = Node3D.new()
	add_child(fx)
	spark_cane = _dot(Color(1.0, 0.88, 0.55, 0.9), 0.5)
	spark_gold = _dot(Color(1.0, 0.8, 0.25, 1.0), 0.7)
	spark_snow = _dot(Color(1.0, 1.0, 1.0, 0.5), 0.5)
	shrink = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	# 발굽에서 이는 눈가루(그 자리에 남아 뒤로 흘러간다)
	dust = CPUParticles3D.new()
	dust.mesh = _dot(Color(1.0, 1.0, 1.0, 0.5), 0.55)
	dust.amount = 26
	dust.lifetime = 0.55
	dust.position = Vector3(0.0, 0.25, 0.9)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.5, 0.1, 0.3)
	dust.direction = Vector3(0.0, 1.0, 0.4)
	dust.spread = 35.0
	dust.gravity = Vector3(0.0, -3.0, 0.0)
	dust.initial_velocity_min = 0.8
	dust.initial_velocity_max = 2.4
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	dust.emitting = false
	runner.add_child(dust)
	# 제목 화면에서 코끝에 피어나는 입김
	breath = CPUParticles3D.new()
	breath.mesh = _dot(Color(1.0, 1.0, 1.0, 0.34), 0.42)
	breath.amount = 5
	breath.lifetime = 1.4
	breath.explosiveness = 0.8
	breath.position = Vector3(0.0, 1.66, -1.5)
	breath.direction = Vector3(0.0, 0.35, -1.0)
	breath.spread = 14.0
	breath.gravity = Vector3(0.0, 0.5, 0.0)
	breath.initial_velocity_min = 0.5
	breath.initial_velocity_max = 1.0
	breath.scale_amount_min = 0.6
	breath.scale_amount_max = 1.3
	breath.scale_amount_curve = shrink
	body.add_child(breath)
	# 빨라지면 길 양옆으로 스쳐 가는 바람 줄
	var streak := BoxMesh.new()
	streak.size = Vector3(0.035, 0.035, 4.0)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(1.0, 1.0, 1.0, 0.26)
	streak.material = wm
	wind = CPUParticles3D.new()
	wind.mesh = streak
	wind.amount = 44
	wind.lifetime = 1.0
	wind.local_coords = true
	wind.position = Vector3(0.0, 3.0, -62.0)
	wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	wind.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	wind.emission_ring_height = 8.0
	wind.emission_ring_radius = 12.0
	wind.emission_ring_inner_radius = 6.0
	wind.direction = Vector3(0.0, 0.0, 1.0)
	wind.spread = 0.0
	wind.gravity = Vector3.ZERO
	wind.initial_velocity_min = 55.0
	wind.initial_velocity_max = 78.0
	wind.emitting = false
	fx.add_child(wind)

	# 출발점 옆의 오두막(제목 화면의 왼쪽 배경)
	var home := house(self, Vector3(13.5, 0.0, -5.0))
	home.rotation.y = -PI * 0.5
	scenery.append(home)
	house_spots.append(home.position)
	_spawn_ahead()
	_place(0.0)


func _begin() -> void:
	start_z = pz
	row_z = pz - 45.0
	if quick:
		view = 1.0   # 다시 하기: 카메라가 돌아 들어오는 장면 없이 바로 달린다
	_spawn_ahead()
	hint("A / D  높은 장애물은 옆줄로 피하기", 5.0)


func _speed_at(time: float) -> float:
	return lerpf(SPEED_MIN, SPEED_MAX, clampf(time / RAMP_TIME, 0.0, 1.0))


# ================================================================ 진행

func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_A or key == KEY_LEFT:
			_move(-1)
		elif key == KEY_D or key == KEY_RIGHT:
			_move(1)
		elif key == KEY_SPACE or key == KEY_W or key == KEY_UP:
			_jump()


func _move(dir: int) -> void:
	var to := clampi(lane + dir, 0, 2)
	if to != lane:
		lane = to
		sfx("tap", 1.15, -6.0)


func _jump() -> void:
	if py <= 0.0 and vy <= 0.0:
		vy = JUMP_V
		py = 0.001
		jump_buf = 0.0
		sfx("jump", randf_range(0.95, 1.05), -3.0)
	else:
		# 착지 직전에 누른 점프는 기억해 두었다가 닿자마자 뛴다
		jump_buf = 0.14


func _tick(delta: float) -> void:
	slow_t = maxf(slow_t - delta, 0.0)
	invuln = maxf(invuln - delta, 0.0)
	jump_buf = maxf(jump_buf - delta, 0.0)
	# 출발할 때 잠깐 가속하고, 부딪히면 잠깐 느려진다
	speed = _speed_at(t) * (1.0 - 0.45 * slow_t) * clampf(0.3 + t * 1.2, 0.3, 1.0)
	top_speed = maxf(top_speed, speed)

	# 입력: 자동 플레이는 같은 함수를 대신 부를 뿐이다
	if auto:
		if bot_move != 0:
			_move(bot_move)
			bot_move = 0
		if bot_jump:
			_jump()
			bot_jump = false
	var down := bot_down if auto else (
		Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))

	# 이동
	pz -= speed * delta
	px = lerpf(px, float(LANES[lane]), 1.0 - exp(-delta * 14.0))
	if py > 0.0 or vy > 0.0:
		vy -= GRAVITY * (3.0 if down else 1.0) * delta
		py += vy * delta
		if py <= 0.0:
			py = 0.0
			vy = 0.0
			sfx("thud", 1.3, -12.0)
			_sparkle(Vector3(px, 0.3, pz + 0.4), spark_snow, 12, 3.2)
			if jump_buf > 0.0:
				_jump()

	_spawn_ahead()
	_check_rows()
	_check_pickups(delta)
	_cleanup()
	if phase != Phase.PLAYING:
		return

	if not jump_hinted and rows_made >= 3 and pz - jump_hint_z < speed * 2.2:
		jump_hinted = true
		hint("Space  낮은 장애물은 뛰어넘기", 4.0)
	var dist := int(start_z - pz)
	score = dist + bonus
	if dist >= next_mark:
		banner("%dm 돌파!" % next_mark, GOLD)
		sfx("jingle")
		next_mark += 500
	set_hud("점수 %d" % score, hearts(lives, 3), "%dm" % dist)
	lbl_center.add_theme_color_override("font_color", RED)


func _idle(delta: float) -> void:
	var playing := phase == Phase.PLAYING
	view = move_toward(view, 1.0 if playing else 0.0, delta / (0.9 if playing else 0.6))
	if phase == Phase.OVER:
		fall = move_toward(fall, 1.0, delta / 0.4)
		if py > 0.0:
			# 공중에서 부딪혀 끝났으면 마저 떨어진다
			vy -= GRAVITY * delta
			py = maxf(py + vy * delta, 0.0)
		if stars != null:
			stars.rotation.y += delta * 5.0
	for p in pickups:
		var n: Node3D = p["node"]
		n.rotation.y += delta * 3.0
	_place(delta)


## 루돌프·카메라·눈밭을 지금 상태에 맞춘다.
func _place(delta: float) -> void:
	var k := smoothstep(0.0, 1.0, view)
	var f := smoothstep(0.0, 1.0, fall)
	var playing := phase == Phase.PLAYING
	runner.position = Vector3(px, py, pz)
	runner.visible = invuln <= 0.0 or fmod(invuln, 0.2) < 0.1
	fx.position.z = pz

	# 몸짓: 서서 두리번(제목) · 통통 튀며 달리기 · 공중에서는 코를 들었다 내림 · 쓰러짐(결과)
	var hop := 0.0
	var pitch := 0.0
	var look := 0.0
	if phase == Phase.TITLE:
		hop = absf(sin(clock * 2.4)) * 0.07
		look = sin(clock * 1.1) * 0.25
	elif playing and py <= 0.0:
		stride += delta * (9.0 + speed * 0.3)   # 빠를수록 발걸음도 잦아진다
		hop = absf(sin(stride)) * 0.34
		pitch = sin(stride * 2.0) * 0.09
	elif playing:
		pitch = clampf(vy * 0.02, -0.4, 0.4)
	lean = lerpf(lean, -(float(LANES[lane]) - px) * 0.14, minf(delta * 12.0, 1.0))
	turn = lerpf(turn, look, minf(delta * 8.0, 1.0))
	body.position = Vector3(view_side * 1.44 * f, hop + 0.8 * f + sin(fall * PI) * 0.45, 0.0)
	body.rotation = Vector3(pitch, turn, lerpf(lean, view_side * 1.45, f))
	dust.emitting = playing and py <= 0.0
	breath.emitting = phase == Phase.TITLE
	wind.emitting = playing and speed > 24.0

	# 카메라: 달릴 때는 뒤 위에서 따라간다. 제목(앞쪽 옆)·결과(거의 정면)에서는 앞으로 돌아가
	# 얼굴을 보여 주는데, 오가는 동안에는 루돌프 옆 위를 지나며 눈을 떼지 않는다
	cam_x = lerpf(cam_x, px * 0.6, minf(delta * 6.0, 1.0))
	var chase_pos := Vector3(cam_x, 5.6 + py * 0.3, pz + 9.5)
	var chase_look := Vector3(cam_x * 1.15, 2.2 + py * 0.2, pz - 10.0)
	var show_pos := Vector3(px + view_side * lerpf(3.4, 0.8, f), 2.0 + 0.2 * f, pz - lerpf(9.0, 11.0, f))
	var pos := show_pos.lerp(chase_pos, k) + Vector3(view_side * 2.0, 2.0, 0.0) * sin(PI * k)
	var focus := Vector3(px, 1.5 - 0.5 * f, pz).lerp(chase_look, smoothstep(0.55, 1.0, view))
	var yaw := -view_side * deg_to_rad(SHOW_YAW) * (1.0 - k) * (1.0 - k)
	var dir := (focus - pos).normalized().rotated(Vector3.UP, yaw)
	cam.fov = lerpf(SHOW_FOV, 62.0 + (speed - SPEED_MIN) / (SPEED_MAX - SPEED_MIN) * 8.0, k)
	cam.position = pos
	cam.look_at(pos + dir * 10.0, Vector3.UP)
	face_light.position = Vector3(view_side * 2.2, 2.6, -4.5)
	face_light.light_energy = 2.4 * (1.0 - k)

	# 눈밭·길·눈은 루돌프를 따라 옮긴다(뒤를 돌아볼 때는 뒤쪽까지 덮이게)
	ground.position = Vector3(0.0, 0.0, pz - 300.0 * k)
	road.position = Vector3(0.0, 0.05, pz - 300.0 * k)
	snow.position = Vector3(px, 18.0, pz - 85.0 * k)


# ================================================================ 길 만들기

func _spawn_ahead() -> void:
	var limit := pz - AHEAD
	if phase == Phase.PLAYING:
		while row_z > limit:
			_spawn_row(row_z)
			# 그 줄에 닿을 무렵의 속도로 간격을 정한다: 언제나 0.7초 이상의 여유
			var later := t + (pz - row_z) / maxf(speed, SPEED_MIN)
			var level := clampf(later / RAMP_TIME, 0.0, 1.0)
			row_z -= _speed_at(later) * randf_range(lerpf(0.95, 0.72, level), lerpf(1.45, 1.0, level)) + 4.0
	while side_z > limit - 20.0:
		_spawn_side(side_z)
		side_z -= 6.0
	while dash_z > limit:
		for sx: float in [-1.6, 1.6]:
			scenery.append(add_mesh(self, dash_mesh, Vector3(sx, 0.07, dash_z), dash_mat))
		dash_z -= 8.0
	while lamp_z > limit:
		_spawn_lamp(lamp_z)
		lamp_z -= 34.0


func _spawn_row(z: float) -> void:
	rows_made += 1
	var later := t + (pz - z) / maxf(speed, SPEED_MIN)
	var level := clampf(later / RAMP_TIME, 0.0, 1.0)
	var kinds: Array[int] = [NONE, NONE, NONE]
	if rows_made == 1:
		kinds = [NONE, TALL, NONE]          # 첫 줄: 옆으로 피하기
	elif rows_made == 2:
		kinds = [TALL, NONE, TALL]          # 둘째 줄: 가운데로 돌아오기
	elif rows_made == 3:
		kinds = [LOW, LOW, LOW]             # 셋째 줄: 뛰어넘기
		jump_hint_z = z
	elif randf() < 0.06 + 0.08 * level:
		kinds = [LOW, LOW, LOW]             # 세 줄 모두 낮은 것: 뛰어야만 지나간다
	else:
		# 높은 것은 많아야 두 줄. 남은 줄은 비거나 낮은 것
		var talls := 2 if randf() < 0.3 + 0.35 * level else 1
		if randf() < 0.12:
			talls = 0
		var order: Array[int] = [0, 1, 2]
		order.shuffle()
		for i in 3:
			if i < talls:
				kinds[order[i]] = TALL
			elif randf() < 0.22 + 0.3 * level or (talls == 0 and i == 0):
				kinds[order[i]] = LOW

	var nodes: Array = [null, null, null]
	var heights: Array[float] = [0.0, 0.0, 0.0]
	for i in 3:
		var pos := Vector3(float(LANES[i]), 0.0, z)
		if kinds[i] == TALL:
			# 처음 두 줄은 알아보기 쉬운 나무와 눈사람으로
			nodes[i] = _make_tall(pos, 0 if rows_made == 1 else (3 if rows_made == 2 else -1))
		elif kinds[i] == LOW:
			var made := _make_low(pos)
			nodes[i] = made[0]
			heights[i] = float(made[1])

	# 안내 줄: 비어 있는 줄을 먼저 고르고, 없으면 낮은 장애물이 있는 줄
	var cands: Array[int] = []
	for i in 3:
		if kinds[i] == NONE:
			cands.append(i)
	if cands.is_empty():
		for i in 3:
			if kinds[i] == LOW:
				cands.append(i)
	var guide: int = cands[randi() % cands.size()]
	rows.append({"z": z, "kinds": kinds, "nodes": nodes, "heights": heights, "guide": guide})

	# 황금 선물: 낮은 장애물 위(뛰어넘으며 먹음)나 빈 줄 위 공중
	var gold_lane := -1
	if rows_made > 3:
		var lows: Array[int] = []
		for i in 3:
			if kinds[i] == LOW:
				lows.append(i)
		if not lows.is_empty() and randf() < 0.24:
			gold_lane = lows[randi() % lows.size()]
			_add_pickup(Vector3(float(LANES[gold_lane]), heights[gold_lane] + 2.8, z), "gold")
		elif kinds[guide] == NONE and randf() < 0.07:
			gold_lane = guide
			_add_pickup(Vector3(float(LANES[guide]), 3.9, z), "gold")
	# 사탕 지팡이: 안내 줄을 따라 한 줄로, 낮은 장애물 위로는 점프 길 모양으로
	if rows_made <= 3 or randf() < 0.65:
		var lx := float(LANES[guide])
		var sp := _speed_at(later)
		for i in 5:
			if kinds[guide] == LOW:
				if gold_lane == guide and i == 2:
					continue
				var u := i / 4.0
				var lift := (heights[guide] + 1.4) * (1.0 - pow(2.0 * u - 1.0, 2.0))
				_add_pickup(Vector3(lx, 1.3 + lift, z + (0.5 - u) * sp * 0.6), "cane")
			elif gold_lane != guide:
				# 빨라질수록 띄엄띄엄 놓아 먹는 박자를 비슷하게 맞춘다
				_add_pickup(Vector3(lx, 1.3, z + (3.0 - i) * clampf(sp * 0.17, 3.0, 5.6)), "cane")


## 높은 장애물. pick: 0~2 나무, 3 눈사람, 4 가로등, -1 아무거나
func _make_tall(pos: Vector3, pick := -1) -> Node3D:
	var r := pick if pick >= 0 else randi() % 5
	if r <= 2:
		return model(self, str(TREES[randi() % TREES.size()]), pos, randf() * 360.0, randf_range(2.1, 2.5))
	if r == 3:
		return model(self, "snowman-hat", pos, randf_range(-25.0, 25.0), 2.7)
	# 가로등은 가늘어 눈에 덜 띄므로 발치에 눈더미를 쌓아 둔다
	var post := Node3D.new()
	post.position = pos
	add_child(post)
	model(post, "lantern", Vector3.ZERO, 0.0, 2.5)
	glow(post, Vector3(0.0, 3.55, 0.0), 2.8, Color(1.0, 0.72, 0.35, 0.7))
	var mound := model(post, "snow-pile", Vector3.ZERO, randf() * 360.0, 1.0)
	mound.scale = Vector3(1.9, 2.6, 1.9)
	return post


## 낮은 장애물. 반환: [노드, 높이]
func _make_low(pos: Vector3) -> Array:
	var r := randi() % 4
	if r == 0:
		return [model(self, "rocks-small", pos, randf() * 360.0, 1.5), 1.0]
	if r == 1:
		var pile := model(self, "snow-pile", pos, randf() * 360.0, 1.0)
		pile.scale = Vector3(2.5, 4.8, 2.2)
		return [pile, 0.95]
	if r == 2:
		return [model(self, "bench", pos, 0.0, 2.0), 1.45]
	return [model(self, "sled-long", pos, 90.0, 2.8), 1.05]


func _add_pickup(pos: Vector3, kind: String) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = randf() * TAU
	add_child(n)
	if kind == "cane":
		model(n, "candy-cane-red", Vector3(0.0, -0.9, 0.0), 0.0, 4.0)
		glow(n, Vector3.ZERO, 2.6, Color(1.0, 0.85, 0.5, 0.35))
	else:
		gift(n, Vector3(1.3, 1.3, 1.3), Vector3.ZERO, Color(0.98, 0.76, 0.16), Color(1.0, 1.0, 1.0))
		glow(n, Vector3.ZERO, 4.2, Color(1.0, 0.8, 0.3, 0.6))
	pickups.append({"node": n, "kind": kind})


func _spawn_side(z: float) -> void:
	# 가끔 길가에 오두막 한 채(나무와 겹치지 않게 한 걸음 앞서 자리를 잡는다)
	if z <= house_z:
		var hs := -1.0 if randf() < 0.5 else 1.0
		var spot := Vector3(hs * randf_range(13.5, 16.0), 0.0, z - 12.0)
		var h := house(self, spot)
		h.rotation.y = -hs * PI * 0.5
		scenery.append(h)
		house_spots.append(spot)
		if house_spots.size() > 3:
			house_spots.remove_at(0)
		house_z = z - randf_range(58.0, 95.0)
	for sgn: float in [-1.0, 1.0]:
		for i in 2:
			_side_tree(Vector3(sgn * randf_range(8.5, 30.0), 0.0, z + randf_range(-3.0, 3.0)), randf_range(0.9, 1.5))
		_side_tree(Vector3(sgn * randf_range(32.0, 85.0), 0.0, z + randf_range(-3.0, 3.0)), randf_range(1.3, 2.0))


func _side_tree(pos: Vector3, size: float) -> void:
	for spot in house_spots:
		if absf(pos.x - spot.x) < 6.5 and absf(pos.z - spot.z) < 7.0:
			return
	scenery.append(tree(self, pos, size))


func _spawn_lamp(z: float) -> void:
	lamp_side = -lamp_side
	var post := Node3D.new()
	post.position = Vector3(lamp_side * 6.6, 0.0, z)
	add_child(post)
	model(post, "lantern", Vector3.ZERO, 0.0, 2.6)
	glow(post, Vector3(0.0, 3.7, 0.0), 2.8, Color(1.0, 0.72, 0.35, 0.65))
	omni(post, Vector3(0.0, 3.9, 0.0), Color(1.0, 0.72, 0.4), 2.2, 10.0)
	scenery.append(post)


# ================================================================ 부딪힘 · 먹기 · 정리

func _check_rows() -> void:
	if invuln > 0.0:
		return
	for r in rows:
		var rz: float = r["z"]
		if absf(rz - pz) > 1.5:
			continue
		var kinds: Array = r["kinds"]
		var heights: Array = r["heights"]
		for i in 3:
			var k: int = kinds[i]
			if k == NONE or absf(px - float(LANES[i])) > 1.45:
				continue
			if k == TALL or py < float(heights[i]) - 0.2:
				_crash(r, i)
				return


func _crash(r: Dictionary, i: int) -> void:
	var kinds: Array = r["kinds"]
	var nodes: Array = r["nodes"]
	lives -= 1
	invuln = 1.2
	slow_t = 1.0
	chain = 0
	flash()
	shake(0.55)
	sfx("bad")
	burst(Vector3(float(LANES[i]), 1.6, float(r["z"])), Color(1, 1, 1), 26, 8.0)
	# 부딪힌 장애물은 튕겨 나가듯 사라진다
	kinds[i] = NONE
	var n: Node3D = nodes[i]
	nodes[i] = null
	if n != null and is_instance_valid(n):
		var tw := create_tween()
		tw.tween_property(n, "scale", n.scale * 0.02, 0.2)
		tw.tween_callback(n.queue_free)
	if lives > 0:
		_pop(Vector3(px, py + 3.6, pz), "아야!", RED, 44)
		if lives == 1:
			banner("마지막 목숨!", RED, 1.4)
		return

	# 끝: 카메라가 앞으로 돌아가고 루돌프는 벌렁 쓰러져 별을 본다
	invuln = 0.0
	view_side = 1.0 if px < -0.5 else -1.0
	stars = Node3D.new()
	stars.position = Vector3(-view_side * 0.85, 2.3, -1.0)
	runner.add_child(stars)
	for s in 3:
		var a := s * TAU / 3.0
		label3d(stars, "★", Vector3(cos(a) * 0.8, 0.0, sin(a) * 0.8), 34, GOLD)
	# 결과 화면에서 루돌프와 카메라 사이에 떠 있을 먹을거리는 치운다(렌즈 앞을 가리지 않게)
	for j in range(pickups.size() - 1, -1, -1):
		var item: Node3D = pickups[j]["node"]
		if item.position.z < pz + 4.0 and item.position.z > pz - 18.0:
			item.queue_free()
			pickups.remove_at(j)
	score = int(start_z - pz) + bonus
	finish(["달린 거리  %dm" % int(start_z - pz), "먹은 사탕 지팡이  %d개" % canes,
		"최고 속도  시속 %dkm" % int(top_speed * 3.6)], "루돌프가 지쳤어요!")


func _check_pickups(delta: float) -> void:
	chain_t -= delta
	if chain_t <= 0.0:
		chain = 0
	var center := Vector3(px, py + 1.4, pz)
	for i in range(pickups.size() - 1, -1, -1):
		var p: Dictionary = pickups[i]
		var n: Node3D = p["node"]
		if n.position.z > pz + BEHIND:
			n.queue_free()
			pickups.remove_at(i)
			continue
		var gold: bool = p["kind"] == "gold"
		if n.position.distance_to(center) > (2.1 if gold else 1.75):
			continue
		if gold:
			bonus += 50
			_pop(n.position + Vector3(0.0, 1.0, 0.0), "+50", GOLD, 56)
			_sparkle(n.position, spark_gold, 26, 7.0)
			flash(Color(1.0, 0.85, 0.3), 0.14)
			sfx("power")
		else:
			canes += 1
			chain += 1
			chain_t = 1.2
			bonus += 10
			_sparkle(n.position, spark_cane, 5, 3.5)
			sfx("coin", minf(1.0 + 0.06 * chain, 2.0), -5.0)
			if chain % 5 == 0:
				# 한 줄을 빠짐없이 먹으면 덤
				bonus += 20
				_pop(Vector3(px, py + 3.4, pz), "줄줄이 +20", GOLD, 34)
		n.queue_free()
		pickups.remove_at(i)


func _cleanup() -> void:
	var limit := pz + BEHIND
	for i in range(rows.size() - 1, -1, -1):
		var r: Dictionary = rows[i]
		if float(r["z"]) > limit:
			for n in r["nodes"]:
				if n != null and is_instance_valid(n):
					(n as Node3D).queue_free()
			rows.remove_at(i)
	for i in range(scenery.size() - 1, -1, -1):
		if scenery[i].position.z > limit + 10.0:
			scenery[i].queue_free()
			scenery.remove_at(i)


# ================================================================ 효과
# 공용 popup·burst 는 그 자리에 남는다. 달리는 게임에서는 순식간에 카메라 뒤로 밀려나므로
# 루돌프를 따라가는 fx 아래에 붙이는 것을 따로 둔다.

func _dot(color: Color, size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = glow_mat(color)
	return q


func _pop(at: Vector3, text: String, color: Color, px_size := 44) -> void:
	var l := label3d(fx, text, at - fx.position, px_size, color)
	l.no_depth_test = true
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.4, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


func _sparkle(at: Vector3, mesh: Mesh, amount: int, power: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = power * 0.4
	p.initial_velocity_max = power
	p.gravity = Vector3(0.0, -6.0, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.scale_amount_curve = shrink
	p.position = at - fx.position
	fx.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# ================================================================ 자동 플레이

func _auto_play(delta: float) -> void:
	bot_wait = maxf(bot_wait - delta, 0.0)
	# 가장 가까운 앞쪽 줄을 본다
	var row := {}
	var ahead := 1.0e9
	var passing := false
	for r in rows:
		var d := pz - float(r["z"])
		if absf(d) < 2.5:
			passing = true
		if d > -1.2 and d < ahead:
			ahead = d
			row = r
	# 장애물을 다 넘었으면 빨리 내려온다
	bot_down = py > 0.0 and vy < 0.0 and not passing
	if row.is_empty() or ahead > speed * 1.1 + 4.0:
		return
	if not row.has("bot"):
		# 이 줄에 제대로 반응할지 한 번만 정한다: 빨라질수록 가끔 놓친다
		var p_err := clampf(0.02 + (t - 20.0) * 0.0022, 0.0, 0.3)
		if t > 115.0:
			p_err = 0.7 if t < 128.0 else 1.0
		row["bot"] = randf() >= p_err
	if not bool(row["bot"]):
		return
	var kinds: Array = row["kinds"]
	var want: int = row["guide"]
	if want != lane and bot_wait <= 0.0:
		bot_move = signi(want - lane)
		bot_wait = 0.1
	if int(kinds[lane]) == LOW and ahead < speed * 0.3 + 1.7 and py <= 0.0:
		bot_jump = true
