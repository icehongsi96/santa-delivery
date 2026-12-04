extends "res://common/game.gd"
## 07 선물 벽돌깨기
## 썰매 받침으로 눈덩이를 튕겨 선물 상자 벽을 깬다.
## 눈덩이를 모두 놓치면 목숨을 잃고, 벽을 다 깨면 다음 단계로 넘어간다.

const COLS := 13
const ROWS := 7
const PITCH_X := 2.2            # 벽돌 가로 간격
const PITCH_Z := 1.5            # 벽돌 줄 간격
const BRICK := Vector3(1.9, 1.0, 0.9)
const HX := 0.95                # 벽돌 반 너비
const HZ := 0.45                # 벽돌 반 깊이
const HALF_W := 14.3            # 좌우 벽 안쪽 면
const TOP_Z := -14.5            # 위쪽 벽 안쪽 면
const ROW0_Z := -12.4           # 맨 윗줄 벽돌의 중심
const PADDLE_Z := 10.0
const LOST_Z := 13.0            # 이 선을 넘어가면 놓친 눈덩이
const BALL_R := 0.45
const BALL_Y := 0.55
const PADDLE_W := 4.5
const PADDLE_SPEED := 27.0
const MAX_BALLS := 9
const ITEM_KINDS := ["wide", "multi", "slow"]
const ITEM_TEXT := {"wide": "넓게", "multi": "세 갈래", "slow": "천천히"}
const ITEM_COLOR := {
	"wide": Color(0.45, 1.0, 0.6), "multi": Color(1.0, 0.84, 0.3), "slow": Color(0.66, 0.9, 1.0)}
# 트리 무늬에 다는 방울 색
const ORNAMENTS := [Color(0.86, 0.12, 0.16), Color(0.95, 0.72, 0.15), Color(0.16, 0.42, 0.9), Color(0.95, 0.45, 0.6)]

var paddle: Node3D
var px := 0.0                   # 받침 가운데의 x
var pvx := 0.0
var half_w := PADDLE_W * 0.5    # 지금 받침의 반 너비(넓어지면 커진다)
var mouse_mode := false
var mouse_x := 0.0
var lives := 3
var stage := 1
var chain := 0                  # 받침에 닿기 전까지 연달아 깬 수
var best_chain := 0
var broken := 0                 # 깬 선물(전체)
var broken_stage := 0           # 깬 선물(이번 단계) - 눈덩이 빠르기에 쓴다
var wide_t := 0.0
var slow_t := 0.0
var clear_t := 0.0              # 단계를 넘기고 다음 벽이 설 때까지 쉬는 시간
var dry_t := 0.0                # 아무것도 못 깬 채 흐른 시간
var stage_done := false
var held := false               # 눈덩이가 받침에 붙어 발사를 기다리는 중
var held_node: Node3D
var triple_next := false        # 다음 발사 때 세 갈래로
var wall_sfx_t := 0.0
var bricks: Array[Dictionary] = []   # {node, x, z, hp, shell, color}
var balls: Array[Dictionary] = []    # {node, x, z, vx, vz}
var items: Array[Dictionary] = []    # {node, kind}
var ball_mat: StandardMaterial3D
var shell_mat: StandardMaterial3D
var trail_mesh: QuadMesh
var launch_label: Label3D
# 자동 플레이가 대신 누르는 입력
var bot_x := 0.0
var bot_launch := false
var bot_wait := 0.0
var bot_hold_x := 0.0
var bot_aim := 0.0
var bot_miss := false
var bot_goal := Vector2.ZERO    # 봇이 노리는 벽돌의 (x, z)
var bot_has_goal := false
var bot_stage2_t := -1.0        # 봇이 2단계에 들어선 시각


func _setup() -> void:
	how = "A / D · ← / → 또는 마우스   썰매 받침 움직이기\nSpace 또는 클릭   눈덩이 발사\n\n눈덩이를 튕겨 선물 상자를 모두 깨세요.\n얼음에 갇힌 선물은 두 번 맞혀야 해요.\n받침에 닿기 전까지 연달아 깨면 점수가 쑥쑥!\n떨어지는 구슬을 받으면 좋은 일이 생겨요."
	music_file = "music_cheerful.mp3"
	make_world("night", {"fog_d": 0.003, "shadow_dist": 80.0})
	make_ground()
	make_snow(420, Vector3(34.0, 1.0, 24.0), Vector3(0.0, 9.0, -1.0))
	make_cam(Vector3(0.0, 28.0, 15.0), Vector3(0.0, 0.0, -0.5), 48.0)

	ball_mat = mat(Color(1, 1, 1), 0.7, 0.5)
	shell_mat = mat(Color(0.72, 0.9, 1.0, 0.55), 0.0, 0.05)
	shell_mat.emission_enabled = true
	shell_mat.emission = Color(0.3, 0.5, 0.75)
	shell_mat.emission_energy_multiplier = 0.7
	trail_mesh = QuadMesh.new()
	trail_mesh.size = Vector2(0.42, 0.42)
	var tm := glow_mat(Color(0.8, 0.92, 1.0, 0.55))
	tm.vertex_color_use_as_albedo = true
	trail_mesh.material = tm

	_build_field()
	_build_scenery()
	_build_paddle()
	launch_label = label3d(self, "Space 발사!", Vector3.ZERO, 44, GOLD)
	launch_label.no_depth_test = true
	launch_label.visible = false
	_build_stage()
	_hold()


func _begin() -> void:
	banner("%d단계" % stage, ICE)
	hint("받침 끝에 맞을수록 눈덩이가 비스듬히 튕겨요", 5.0)


# ================================================================ 만들기

## 얼음 바닥과 눈 둔덕 벽. 아래쪽은 뚫려 있다.
func _build_field() -> void:
	box(self, Vector3(HALF_W * 2.0, 0.1, 30.0), Vector3(0.0, 0.0, 0.5), ice_material())
	# 빈 얼음판 한가운데에 옅은 눈꽃 무늬
	var frost := mat(Color(0.7, 0.88, 1.0, 0.13), 0.5)
	for i in 6:
		var arm := Node3D.new()
		arm.position = Vector3(0.0, 0.07, 3.2)
		arm.rotation.y = i * TAU / 6.0
		add_child(arm)
		box(arm, Vector3(0.16, 0.02, 5.2), Vector3(0.0, 0.0, -2.6), frost)
		for sgn: float in [-1.0, 1.0]:
			var twig := box(arm, Vector3(0.14, 0.02, 1.5), Vector3(sgn * 0.65, 0.0, -3.5), frost)
			twig.rotation.y = -sgn * PI / 3.0
	# 눈밭과 구별되도록 벽은 조금 푸르게
	var wall := snow_material(Color(0.72, 0.83, 1.0))
	var z0 := TOP_Z - 1.2
	var z1 := LOST_Z + 1.0
	for sgn: float in [-1.0, 1.0]:
		box(self, Vector3(1.2, 1.3, z1 - z0), Vector3(sgn * (HALF_W + 0.6), 0.65, (z0 + z1) * 0.5), wall)
	box(self, Vector3(HALF_W * 2.0 + 2.4, 1.3, 1.2), Vector3(0.0, 0.65, TOP_Z - 0.6), wall)
	# 놓치는 선: 받침 뒤의 붉은 줄
	box(self, Vector3(HALF_W * 2.0, 0.02, 0.14), Vector3(0.0, 0.07, PADDLE_Z + 1.9), mat(Color(1.0, 0.3, 0.3, 0.7), 1.6))


func _build_scenery() -> void:
	# 네 귀퉁이 등불
	for sx: float in [-1.0, 1.0]:
		for z: float in [TOP_Z - 2.0, 10.5]:
			var p := Vector3(sx * (HALF_W + 2.6), 0.0, z)
			model(self, "lantern", p, 0.0, 2.0)
			glow(self, p + Vector3(0.0, 2.9, 0.0), 2.6, Color(1.0, 0.7, 0.35, 0.6))
			omni(self, p + Vector3(0.0, 3.2, 0.0), Color(1.0, 0.72, 0.4), 2.2, 9.0)
	# 양옆 오두막
	for sx: float in [-1.0, 1.0]:
		for z: float in [-9.0, 2.5]:
			var h := house(self, Vector3(sx * 23.0, 0.0, z))
			h.rotation.y = -sx * PI * 0.5
	# 위쪽 벽 너머의 구경꾼
	model(self, "snowman-hat", Vector3(-8.0, 0.0, TOP_Z - 2.8), 8.0, 2.4)
	model(self, "snowman", Vector3(-11.2, 0.0, TOP_Z - 3.0), 18.0, 2.2)
	model(self, "reindeer", Vector3(10.8, 0.0, TOP_Z - 3.0), -15.0, 2.2)
	santa(self, Vector3(7.6, 0.0, TOP_Z - 2.8), 0.0, 1.5)
	# 숲: 양옆과 위쪽
	for i in 34:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(sx * randf_range(18.5, 34.0), 0.0, randf_range(-26.0, 12.0))
		if absf(p.x) < 27.5 and (absf(p.z + 9.0) < 5.0 or absf(p.z - 2.5) < 5.0):
			continue
		tree(self, p, randf_range(0.75, 1.15))
	for i in 16:
		tree(self, Vector3(randf_range(-30.0, 30.0), 0.0, randf_range(-28.0, -20.5)), randf_range(0.8, 1.2))
	for i in 8:
		var sx := -1.0 if i % 2 == 0 else 1.0
		model(self, "snow-pile", Vector3(sx * randf_range(16.5, 19.0), 0.0, randf_range(-14.0, 12.0)), randf() * 360.0, 2.2)


## 썰매 받침: 빨간 몸통, 흰 털 끝, 금빛 허리띠.
func _build_paddle() -> void:
	paddle = Node3D.new()
	paddle.position = Vector3(0.0, 0.0, PADDLE_Z)
	add_child(paddle)
	var red := mat(Color(0.86, 0.1, 0.14), 0.25, 0.4)
	var white := mat(Color(1, 1, 1), 0.2, 0.8)
	var gold := mat(Color(1.0, 0.8, 0.25), 0.7, 0.3)
	var body_w := PADDLE_W - 1.0
	box(paddle, Vector3(body_w, 0.7, 1.0), Vector3(0.0, 0.42, 0.0), red)
	box(paddle, Vector3(0.6, 0.76, 1.06), Vector3(0.0, 0.42, 0.0), gold)
	for sgn: float in [-1.0, 1.0]:
		cylinder(paddle, 0.5, 0.7, Vector3(sgn * body_w * 0.5, 0.42, 0.0), white)
		box(paddle, Vector3(0.16, 0.74, 1.04), Vector3(sgn * (body_w * 0.5 - 0.5), 0.42, 0.0), white)


func _make_ball() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	sphere(n, BALL_R, Vector3.ZERO, ball_mat)
	glow(n, Vector3.ZERO, 2.3, Color(0.75, 0.88, 1.0, 0.38))
	# 지나간 자리에 남는 빛 꼬리
	var p := CPUParticles3D.new()
	p.mesh = trail_mesh
	p.amount = 12
	p.lifetime = 0.26
	p.gravity = Vector3.ZERO
	p.spread = 0.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.8))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	n.add_child(p)
	return n


## 지금 단계의 선물 벽을 세운다. 배치 세 가지(트리 → 엇갈린 무늬 → 꽉 찬 벽)를 돌아가며 쓰고,
## 한 바퀴 돌 때마다 얼음이 늘어난다.
func _build_stage() -> void:
	stage_done = false
	broken_stage = 0
	var kind := (stage - 1) % 3
	var loop := int((stage - 1) / 3.0)
	for r in ROWS:
		for c in COLS:
			var on := false
			var ice := false
			var color := WHITE
			if kind == 0:
				# 트리: 꼭대기 별 · 가지 · 밑동. 가지 끝 몇 군데에는 눈(얼음)이 얹혀 있다
				var d := absi(c - 6)
				if r <= 5:
					on = d <= r
					color = GIFT_COLORS[1]
					if r == 0:
						color = GIFT_COLORS[3]
						ice = true
					elif d == r:
						ice = r == 3 or r == 5
					elif (d + r) % 3 == 2:
						color = ORNAMENTS[(c + r) % ORNAMENTS.size()]
				else:
					on = d <= 1
					color = Color(0.5, 0.3, 0.14)
			elif kind == 1:
				# 엇갈린 무늬
				on = (c + r) % 2 == 0
				color = GIFT_COLORS[int((c - r + 14) / 2.0) % GIFT_COLORS.size()]
				ice = r == 3
			else:
				# 꽉 찬 벽 다섯 줄
				on = r >= 1 and r <= 5
				color = GIFT_COLORS[(r + 5) % GIFT_COLORS.size()]
				ice = (r == 1 and c % 3 == 0) or (r == 3 and (c == 3 or c == 9))
			if not on:
				continue
			if loop > 0 and (c * 5 + r * 3) % maxi(7 - loop, 3) == 0:
				ice = true
			_add_brick(c, r, color, ice)
			if kind == 0 and r == 0:
				# 트리 꼭대기 별은 반짝인다
				glow(bricks[-1]["node"] as Node3D, Vector3(0.0, 0.9, 0.0), 3.0, Color(1.0, 0.85, 0.3, 0.6))


func _add_brick(c: int, r: int, color: Color, ice: bool) -> void:
	var x := (c - (COLS - 1) * 0.5) * PITCH_X
	var z := ROW0_Z + r * PITCH_Z
	# 금색 상자에는 금색 리본이 안 보이니 빨간 리본을 맨다
	var ribbon := Color(1.0, 0.86, 0.3)
	if color.r > 0.85 and color.g > 0.6 and color.b < 0.4:
		ribbon = Color(0.86, 0.12, 0.16)
	var n := gift(self, BRICK, Vector3(x, 0.05 + BRICK.y * 0.5, z), color, ribbon)
	var shell: MeshInstance3D = null
	if ice:
		shell = box(n, BRICK + Vector3(0.16, 0.16, 0.16), Vector3.ZERO, shell_mat)
	bricks.append({"node": n, "x": x, "z": z, "hp": 2 if ice else 1, "shell": shell, "color": color})
	# 아랫줄부터 차례로 통통 솟아난다
	n.scale = Vector3(0.01, 0.01, 0.01)
	var tw := create_tween()
	tw.tween_interval(0.03 * (ROWS - 1 - r) + 0.015 * c)
	tw.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ================================================================ 진행

func _tick(delta: float) -> void:
	# 받침: 넓어지는 효과와 이동
	wide_t = maxf(wide_t - delta, 0.0)
	slow_t = maxf(slow_t - delta, 0.0)
	paddle.scale.x = lerpf(paddle.scale.x, 1.5 if wide_t > 0.0 else 1.0, minf(delta * 10.0, 1.0))
	half_w = PADDLE_W * 0.5 * paddle.scale.x
	var lim := HALF_W - half_w
	var ax := bot_x if auto else axis_x()
	if not auto and ax != 0.0:
		mouse_mode = false
	if mouse_mode and not auto:
		var nx := lerpf(px, clampf(mouse_x, -lim, lim), minf(delta * 30.0, 1.0))
		pvx = clampf((nx - px) / maxf(delta, 0.001), -60.0, 60.0)
		px = nx
	else:
		pvx = lerpf(pvx, ax * PADDLE_SPEED, minf(delta * 16.0, 1.0))
		px = clampf(px + pvx * delta, -lim, lim)
	paddle.position.x = px
	# 눈덩이를 받아칠 때 살짝 밀렸다가 돌아온다
	paddle.position.z = lerpf(paddle.position.z, PADDLE_Z, minf(delta * 14.0, 1.0))

	# 단계 사이: 잠깐 쉬고 다음 벽을 세운다
	if clear_t > 0.0:
		clear_t -= delta
		if clear_t <= 0.0:
			_build_stage()
			_hold()
			banner("%d단계" % stage, ICE)
	if held:
		held_node.position = Vector3(px, BALL_Y, PADDLE_Z - 0.5 - BALL_R - 0.04)
		if auto and bot_launch:
			_launch()

	wall_sfx_t -= delta
	_move_balls(delta)
	_move_items(delta)
	# 한동안 아무것도 못 깨면 도우미 구슬(세 갈래)이 남은 선물 쪽에서 내려온다
	if not balls.is_empty() and not bricks.is_empty():
		dry_t += delta
		if dry_t >= 9.0:
			dry_t = 0.0
			var pick: Dictionary = bricks[randi() % bricks.size()]
			_drop_item(float(pick["x"]), TOP_Z + 1.2, "multi")
			hint("한동안 못 깨면 세 갈래 구슬이 도와주러 와요", 3.5)

	var right := "%d단계" % stage
	if chain > 1:
		right += "   연쇄 x%d" % chain
	if wide_t > 0.0:
		right = "넓게 %d   %s" % [int(ceil(wide_t)), right]
	if slow_t > 0.0:
		right = "천천히 %d   %s" % [int(ceil(slow_t)), right]
	set_hud("점수 %d" % score, hearts(lives, 3), right)
	lbl_center.add_theme_color_override("font_color", RED)


func _idle(_delta: float) -> void:
	# 발사를 기다리는 동안 받침 위에 안내를 띄운다
	launch_label.visible = held and phase == Phase.PLAYING
	if launch_label.visible:
		launch_label.position = Vector3(px, 1.6 + sin(clock * 5.0) * 0.15, PADDLE_Z - 2.6)


func _input_game(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_mode = true
		mouse_x = mouse_on_plane(0.6).x
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_launch()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_SPACE or key == KEY_W or key == KEY_UP or key == KEY_ENTER or key == KEY_KP_ENTER:
			_launch()


## 눈덩이의 지금 빠르기: 선물을 깰수록, 단계가 오를수록 빨라진다.
func _speed() -> float:
	var loop := int((stage - 1) / 3.0)
	var sp := minf(15.0 + broken_stage * 0.12 + (stage - 1) * 0.7, 21.0 + loop * 1.5)
	sp = minf(sp, 25.0)
	if slow_t > 0.0:
		sp *= 0.62
	return sp


## 새 눈덩이를 받침 위에 올려놓고 발사를 기다린다.
func _hold() -> void:
	held = true
	held_node = _make_ball()
	held_node.position = Vector3(px, BALL_Y, PADDLE_Z - 0.5 - BALL_R - 0.04)
	dry_t = 0.0
	bot_wait = 0.7
	bot_hold_x = randf_range(-7.0, 7.0)


func _launch() -> void:
	if not held or clear_t > 0.0:
		return
	held = false
	# 받침이 움직이던 쪽으로 조금 기울여 쏜다. 똑바로 위로만 오가지 않게 살짝 비튼다
	var ang := clampf(pvx * 0.012, -0.45, 0.45) + randf_range(-0.22, 0.22)
	if absf(ang) < 0.14:
		ang = 0.14 if randf() < 0.5 else -0.14
	var sp := _speed()
	var p := held_node.position
	balls.append({"node": held_node, "x": p.x, "z": p.z, "vx": sin(ang) * sp, "vz": -cos(ang) * sp})
	held_node = null
	_bot_pick()
	sfx("whoosh", 1.2, -4.0)
	if triple_next:
		triple_next = false
		_split()


## 떠 있는 눈덩이마다 양옆으로 하나씩 더 갈라진다.
func _split() -> void:
	for b: Dictionary in balls.duplicate():
		for a: float in [-0.5, 0.5]:
			if balls.size() >= MAX_BALLS:
				return
			var v := Vector2(float(b["vx"]), float(b["vz"])).rotated(a)
			var n := _make_ball()
			n.position = Vector3(float(b["x"]), BALL_Y, float(b["z"]))
			balls.append({"node": n, "x": b["x"], "z": b["z"], "vx": v.x, "vz": v.y})


func _move_balls(delta: float) -> void:
	if balls.is_empty():
		return
	var sp := _speed()
	# 한 번에 너무 멀리 가서 벽돌을 뚫지 않도록 잘게 나눠 움직인다
	var steps := clampi(int(ceil(sp * delta / 0.2)), 1, 10)
	var dt := delta / steps
	var lost := false
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var n: Node3D = b["node"]
		# 빠르기를 맞추고, 옆으로만 오가지 않게 위아래 속도를 조금 남긴다
		var v := Vector2(float(b["vx"]), float(b["vz"]))
		if v.length() < 0.01:
			v = Vector2(0.0, -1.0)
		v = v.normalized()
		if absf(v.y) < 0.28:
			v.y = 0.28 if v.y >= 0.0 else -0.28
			v = v.normalized()
		b["vx"] = v.x * sp
		b["vz"] = v.y * sp
		var alive := true
		for s in steps:
			if not _step(b, dt):
				alive = false
				break
			if stage_done:
				break
		if stage_done:
			break
		if alive:
			n.position = Vector3(float(b["x"]), BALL_Y, float(b["z"]))
		else:
			burst(Vector3(float(b["x"]), 0.4, LOST_Z - 0.6), ICE, 10, 4.0)
			n.queue_free()
			balls.remove_at(i)
			lost = true
	if stage_done:
		_stage_clear()
	elif lost and balls.is_empty() and not held:
		_lose_life()


## 눈덩이 하나를 dt 만큼 움직이고 부딪힘을 처리한다. 아래로 빠져나가면 false.
func _step(b: Dictionary, dt: float) -> bool:
	var vx: float = b["vx"]
	var vz: float = b["vz"]
	var x: float = float(b["x"]) + vx * dt
	var z: float = float(b["z"]) + vz * dt
	var lim := HALF_W - BALL_R
	var bumped := false
	if x < -lim:
		x = -lim
		vx = absf(vx)
		bumped = true
	elif x > lim:
		x = lim
		vx = -absf(vx)
		bumped = true
	if z < TOP_Z + BALL_R:
		z = TOP_Z + BALL_R
		vz = absf(vz)
		bumped = true
	if bumped and wall_sfx_t <= 0.0:
		wall_sfx_t = 0.06
		sfx("tap", randf_range(0.9, 1.1), -9.0)

	# 받침: 맞은 자리에 따라 튕기는 각도가 달라진다(가운데는 곧게, 끝은 비스듬히)
	if vz > 0.0 and z + BALL_R >= PADDLE_Z - 0.5 and z < PADDLE_Z + 0.2 and absf(x - px) <= half_w + BALL_R * 0.8:
		var off := clampf((x - px) / half_w, -1.0, 1.0)
		var ang := off * deg_to_rad(58.0)
		var sp := sqrt(vx * vx + vz * vz)
		vx = sin(ang) * sp
		vz = -cos(ang) * sp
		z = PADDLE_Z - 0.5 - BALL_R
		chain = 0
		paddle.position.z = PADDLE_Z + 0.3
		sfx("bounce", randf_range(0.95, 1.08), -2.0)
		_bot_pick()

	# 벽돌: 겹친 것 중 가장 가까운 하나만 깨고 알맞은 쪽으로 튕긴다
	var hit := -1
	var best := BALL_R * BALL_R
	for k in bricks.size():
		var br: Dictionary = bricks[k]
		var bx: float = br["x"]
		var bz: float = br["z"]
		var dx := x - clampf(x, bx - HX, bx + HX)
		var dz := z - clampf(z, bz - HZ, bz + HZ)
		var d2 := dx * dx + dz * dz
		if d2 < best:
			best = d2
			hit = k
	if hit >= 0:
		var hx: float = bricks[hit]["x"]
		var hz: float = bricks[hit]["z"]
		var out_x := absf(x - hx) - HX
		var out_z := absf(z - hz) - HZ
		if out_x > out_z:
			var sx := 1.0 if x >= hx else -1.0
			vx = absf(vx) * sx
			x = hx + sx * (HX + BALL_R + 0.01)
		else:
			var sz := 1.0 if z >= hz else -1.0
			vz = absf(vz) * sz
			z = hz + sz * (HZ + BALL_R + 0.01)
		_hit_brick(hit)

	b["x"] = x
	b["z"] = z
	b["vx"] = vx
	b["vz"] = vz
	return z < LOST_Z


func _hit_brick(k: int) -> void:
	var br: Dictionary = bricks[k]
	var n: Node3D = br["node"]
	var at := Vector3(float(br["x"]), 0.9, float(br["z"]))
	dry_t = 0.0
	if int(br["hp"]) > 1:
		# 얼음 껍데기만 깨진다
		br["hp"] = 1
		var shell: MeshInstance3D = br["shell"]
		shell.queue_free()
		br["shell"] = null
		burst(at, ICE, 14, 5.0)
		sfx("crack", randf_range(0.95, 1.1))
		shake(0.08)
		score += 5
		var tw := create_tween()
		tw.tween_property(n, "scale", Vector3(1.15, 0.85, 1.15), 0.06)
		tw.tween_property(n, "scale", Vector3.ONE, 0.12)
		return
	bricks.remove_at(k)
	chain += 1
	best_chain = maxi(best_chain, chain)
	broken += 1
	broken_stage += 1
	var pts := 10 * mini(chain, 8)
	score += pts
	popup(at + Vector3(0.0, 0.8, 0.0), "+%d" % pts, GOLD if chain >= 4 else WHITE, 64)
	var color: Color = br["color"]
	burst(at, color.lightened(0.25), 16, 6.0)
	sfx("pop", 1.0 + 0.04 * mini(chain, 12), -2.0)
	if chain == 5 or chain == 10 or chain == 20:
		banner("연쇄 x%d!" % chain, GOLD, 1.1)
		sfx("jingle", 1.0, -4.0)
	var tw2 := create_tween()
	tw2.tween_property(n, "scale", Vector3(1.25, 0.05, 1.25), 0.1)
	tw2.tween_callback(n.queue_free)
	if bricks.is_empty():
		stage_done = true
	elif randf() < 0.12 and items.size() < 3:
		_drop_item(at.x, at.z)


## 구슬 하나를 떨어뜨린다. kind 를 비우면 세 가지 중 아무거나.
func _drop_item(x: float, z: float, kind := "") -> void:
	if kind == "":
		kind = str(ITEM_KINDS[randi() % ITEM_KINDS.size()])
	var color: Color = ITEM_COLOR[kind]
	var n := Node3D.new()
	n.position = Vector3(x, 2.0, z)
	add_child(n)
	sphere(n, 0.55, Vector3.ZERO, mat(color, 1.6, 0.3))
	glow(n, Vector3.ZERO, 2.8, Color(color.r, color.g, color.b, 0.5))
	var l := label3d(n, str(ITEM_TEXT[kind]), Vector3(0.0, 0.9, -0.9), 44, color)
	l.no_depth_test = true
	items.append({"node": n, "kind": kind})


func _move_items(delta: float) -> void:
	for i in range(items.size() - 1, -1, -1):
		var n: Node3D = items[i]["node"]
		var z := n.position.z + 6.5 * delta
		# 벽돌 위로 떠서 내려오다가 받침 높이까지 낮아진다
		n.position = Vector3(n.position.x, lerpf(2.0, 0.75, smoothstep(-2.0, PADDLE_Z - 2.0, z)), z)
		if z >= PADDLE_Z - 1.0 and z <= PADDLE_Z + 0.9 and absf(n.position.x - px) <= half_w + 0.55:
			_take_item(str(items[i]["kind"]), n.position)
			n.queue_free()
			items.remove_at(i)
		elif z > LOST_Z + 1.0:
			n.queue_free()
			items.remove_at(i)


func _take_item(kind: String, at: Vector3) -> void:
	var color: Color = ITEM_COLOR[kind]
	if kind == "wide":
		wide_t = 10.0
		banner("넓은 받침!  10초", color)
	elif kind == "multi":
		if balls.is_empty():
			triple_next = true
		else:
			_split()
		banner("눈덩이 세 갈래!", color)
	else:
		slow_t = 8.0
		banner("천천히~  8초", color)
	sfx("power")
	burst(at, color, 24, 6.0)
	add_score(30, at + Vector3(0.0, 1.0, -1.0), color)


func _stage_clear() -> void:
	var bonus := 200 * stage
	score += bonus
	banner("%d단계 완료!   +%d" % [stage, bonus], GOLD, 2.2)
	sfx("jingle")
	flash(Color(1.0, 0.9, 0.5), 0.25)
	# 축하 색종이
	for i in 6:
		var spot := Vector3(randf_range(-10.0, 10.0), 1.0, randf_range(-11.0, 4.0))
		burst(spot, GIFT_COLORS[i % GIFT_COLORS.size()].lightened(0.2), 26, 9.0)
	for b in balls:
		(b["node"] as Node3D).queue_free()
	balls.clear()
	for it in items:
		(it["node"] as Node3D).queue_free()
	items.clear()
	if lives < 3:
		lives += 1
		popup(Vector3(px, 2.0, PADDLE_Z - 1.5), "목숨 +1", RED, 72)
	stage += 1
	chain = 0
	clear_t = 1.3
	if bot_stage2_t < 0.0:
		bot_stage2_t = t


func _lose_life() -> void:
	lives -= 1
	chain = 0
	wide_t = 0.0
	slow_t = 0.0
	shake(0.5)
	flash()
	sfx("bad")
	if lives <= 0:
		set_hud("점수 %d" % score, hearts(0, 3), "%d단계" % stage)
		finish(["깬 선물  %d" % broken, "최대 연쇄  x%d" % best_chain, "도달 단계  %d단계" % stage],
			"눈덩이를 모두 놓쳤어요!")
		return
	banner("앗, 놓쳤다!", RED, 1.2)
	_hold()


# ================================================================ 자동 플레이

## 봇이 일부러 빗맞힐 확률: 처음엔 드물다가, 2단계에 들어서고 12초 뒤(늦어도 80초)부터
## 빠르게 늘어서 판이 반드시 끝난다.
func _miss_chance() -> float:
	var tired := t - 80.0
	if bot_stage2_t >= 0.0:
		tired = maxf(tired, t - bot_stage2_t - 12.0)
	if tired > 20.0:
		return 1.0
	return clampf(0.02 + maxf(tired, 0.0) * 0.03, 0.0, 0.9)


## 받침에 닿을 때마다 봇이 다음에 노릴 벽돌과 빗맞힘 여부를 새로 정한다.
func _bot_pick() -> void:
	bot_miss = randf() < _miss_chance()
	bot_aim = randf_range(-1.0, 1.0)
	bot_has_goal = false
	if not bricks.is_empty() and randf() < 0.85:
		var br: Dictionary = bricks[randi() % bricks.size()]
		bot_goal = Vector2(float(br["x"]), float(br["z"]))
		bot_has_goal = true


## x 를 좌우 벽에서 접어, 벽에 튕긴 뒤의 자리를 구한다.
func _fold(x: float) -> float:
	var lim := HALF_W - BALL_R
	var m := fposmod(x + lim, lim * 4.0)
	if m > lim * 2.0:
		m = lim * 4.0 - m
	return m - lim


func _auto_play(delta: float) -> void:
	bot_launch = false
	bot_x = 0.0
	if clear_t > 0.0:
		return
	if held:
		# 발사 전에 자리를 조금 옮겨 본다
		bot_wait -= delta
		bot_x = clampf((bot_hold_x - px) * 0.4, -1.0, 1.0)
		bot_launch = bot_wait <= 0.0
		return
	# 가장 먼저 받침 높이에 닿을 눈덩이의 도착 자리를 내다본다
	var soon := 1e9
	var target := px
	var found := false
	for b: Dictionary in balls:
		var vz: float = b["vz"]
		if vz <= 0.0:
			continue
		var tt := (PADDLE_Z - 0.5 - BALL_R - float(b["z"])) / vz
		if tt >= 0.0 and tt < soon:
			soon = tt
			target = _fold(float(b["x"]) + float(b["vx"]) * tt)
			found = true
	if found:
		# 받침의 어느 자리로 받을지: 노리는 벽돌 쪽으로 튕겨 나가게 맞춘다
		var off := bot_aim * 0.6
		if bot_has_goal:
			var ang := atan2(bot_goal.x - target, PADDLE_Z - 1.0 - bot_goal.y)
			off = clampf(ang / deg_to_rad(58.0) + bot_aim * 0.03, -0.85, 0.85)
		var aim := target - off * half_w
		if bot_miss:
			# 벽 반대쪽으로 비켜서서 놓친다
			aim = target + (half_w + 1.3) * (-1.0 if target > 0.0 else 1.0)
		bot_x = clampf((aim - px) * 0.5, -1.0, 1.0)
	elif not items.is_empty():
		# 눈덩이가 올라가는 동안에는 떨어지는 구슬을 받으러 간다
		var goal := px
		var low := -1e9
		for it in items:
			var n: Node3D = it["node"]
			if n.position.z > low:
				low = n.position.z
				goal = n.position.x
		bot_x = clampf((goal - px) * 0.5, -1.0, 1.0)
	elif not balls.is_empty():
		bot_x = clampf((float(balls[0]["x"]) - px) * 0.3, -1.0, 1.0)
