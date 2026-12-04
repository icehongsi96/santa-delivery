extends "res://common/game.gd"
## 04 선물 탑 쌓기
## 좌우로 오가는 선물 상자를 탑 위에 딱 맞춰 떨어뜨려 하늘까지 쌓아 올린다.
## 삐져나온 부분은 잘려 나가 상자가 점점 작아지고, 하나도 겹치지 않으면 끝난다.

const BASE := 6.0           # 바닥 상자의 가로·세로
const BOX_H := 1.2          # 상자 한 층의 높이
const RANGE := 8.0          # 새 상자가 오가는 범위(탑 가운데에서 ±)
const PERFECT := 0.25       # 어긋남이 이 값 이하면 퍼펙트
const KEEP_MIN := 0.12      # 겹친 폭이 이보다 좁으면 걸치지 못하고 떨어진다
const SPEED_MIN := 7.0      # 상자가 오가는 빠르기: 처음
const SPEED_MAX := 13.0     # 상자가 오가는 빠르기: 가장 빠를 때
const GROW := 0.5           # 퍼펙트 3연속마다 되찾는 크기
const HILL_TOP := 1.6       # 언덕 꼭대기 높이
const HILL_R := 15.0        # 언덕(납작한 구)의 가로 반지름
const HILL_H := 3.0         # 언덕(납작한 구)의 세로 반지름
const CAM_SIDE := 11.0      # 카메라가 탑에서 떨어진 거리(x·z 각각)
const CAM_UP_LOW := 9.0     # 탑 꼭대기보다 높이 있는 정도: 처음
const CAM_UP_HIGH := 6.0    # 탑 꼭대기보다 높이 있는 정도: 높이 올라간 뒤(하늘이 보이게 낮춘다)
const CAM_LIFT := 2.8       # 높이 올라간 뒤 시선을 꼭대기보다 이만큼 위로 든다
# 상자 색(GIFT_COLORS)마다 어울리는 리본 색
const RIBBONS := [Color(1.0, 0.86, 0.3), Color(0.96, 0.97, 1.0), Color(1.0, 0.86, 0.3),
	Color(0.86, 0.12, 0.16), Color(1.0, 0.86, 0.3), Color(0.96, 0.97, 1.0)]

var floors := 0                       # 쌓은 층 수(바닥 상자는 세지 않는다)
var top_c := Vector2.ZERO             # 탑 꼭대기 상자의 가운데(x, z)
var top_size := Vector2(BASE, BASE)   # 탑 꼭대기 상자의 크기(x, z)
var top_y := 0.0                      # 탑 꼭대기 윗면의 높이
var top_node: Node3D
var mv: Node3D                        # 지금 오가는 상자
var axis := 0                         # 오가는 방향 - 0: x, 1: z
var off := 0.0                        # 탑 가운데에서 벗어난 거리
var dir := 1.0
var speed := SPEED_MIN
var streak := 0
var best_streak := 0
var perfects := 0
var dead := false                     # 빗나가서 끝나는 중
var dead_t := 0.0
var lock_t := 0.0                     # 떨어뜨린 직후 입력을 잠깐 받지 않는 시간
var pieces: Array[Dictionary] = []    # 떨어지는 조각 {node, vel, spin, life, whole}
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var helper: Node3D                    # 언덕에서 탑을 올려다보는 산타
var houses: Array[Vector3] = []
# 실제 입력(Space · Enter · 마우스 클릭)
var want_drop := false
# 자동 플레이가 대신 누르는 입력
var bot_drop := false
var bot_floor := -1
var bot_aim := 0.0
var bot_prev := 0.0
var bot_skip := 0


func _setup() -> void:
	how = "Space · 클릭   상자 떨어뜨리기\n\n오가는 선물 상자를 탑 위에 딱 맞춰 떨어뜨리세요.\n삐져나온 부분은 잘려 나가 상자가 점점 작아져요.\n딱 맞으면 퍼펙트! 세 번 연속이면 상자가 다시 커집니다.\n하나도 겹치지 않으면 끝!"
	music_file = "music_cheerful.mp3"
	make_world("night", {"fog_d": 0.006, "shadow_dist": 150.0})
	make_ground(Vector2(5000.0, 5000.0))   # 높은 곳에서도 눈밭 끝이 보이지 않게 넓게
	make_snow(1000, Vector3(26.0, 1.0, 26.0), Vector3(0.0, 20.0, 0.0))
	top_y = HILL_TOP - 0.15 + BOX_H
	cam_look = Vector3(0.0, top_y, 0.0)
	cam_pos = cam_look + Vector3(CAM_SIDE, CAM_UP_LOW, CAM_SIDE)
	make_cam(cam_pos, cam_look, 64.0)

	# 카메라 쪽 옆면이 어둡지 않게 비추는 따뜻한 보조 빛(그림자 없음)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 52.0, 0.0)
	fill.light_color = Color(1.0, 0.84, 0.68)
	fill.light_energy = 0.55
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)

	_scenery()

	# 탑의 바닥 상자와 첫 상자
	top_node = gift(self, Vector3(BASE, BOX_H, BASE), Vector3(0.0, top_y - BOX_H * 0.5, 0.0), _color(0), _ribbon(0))
	_bow(top_node, false)
	_spawn_box()


func _scenery() -> void:
	# 언덕: 눈 색 납작한 구
	var hill := sphere(self, 1.0, Vector3(0.0, HILL_TOP - HILL_H, 0.0), snow_material())
	hill.scale = Vector3(HILL_R, HILL_H, HILL_R)
	(hill.mesh as SphereMesh).radial_segments = 64
	(hill.mesh as SphereMesh).rings = 32

	# 언덕 위: 탑을 올려다보는 산타와 순록, 등불, 쌓을 차례를 기다리는 선물들
	# (상자가 오가는 십자 모양 길은 비워 둔다)
	helper = santa(self, _on_hill(5.6, 5.6), 225.0, 1.3)
	model(self, "reindeer", _on_hill(-5.2, 6.6), 140.0, 2.3)
	model(self, "snowman-hat", _on_hill(-8.6, 7.6), 120.0, 2.2)
	for p: Vector2 in [Vector2(4.5, -4.5), Vector2(-4.5, 4.5)]:
		var at := _on_hill(p.x, p.y)
		model(self, "lantern", at, 0.0, 1.8)
		glow(self, at + Vector3(0.0, 2.6, 0.0), 2.4, Color(1.0, 0.7, 0.35, 0.6))
		omni(self, at + Vector3(0.0, 2.9, 0.0), Color(1.0, 0.72, 0.4), 2.2, 9.0)
	var pile := [Vector2(6.3, -5.4), Vector2(7.6, -6.8), Vector2(5.6, -7.3), Vector2(8.2, -4.7)]
	for i in pile.size():
		var p: Vector2 = pile[i]
		model(self, str(PRESENTS[(i * 2 + 1) % PRESENTS.size()]), _on_hill(p.x, p.y), randf() * 360.0, 2.4)
	model(self, "sled-long", _on_hill(9.4, -8.6), 35.0, 2.6)

	# 언덕 둘레의 오두막 두 채와 나무
	var h1 := house(self, Vector3(-21.0, 0.0, 4.0))
	h1.rotation.y = atan2(32.0, 7.0)
	var h2 := house(self, Vector3(4.0, 0.0, -21.0))
	h2.rotation.y = atan2(7.0, 32.0)
	houses.append(h1.position)
	houses.append(h2.position)
	for a_deg: float in [135.0, 150.0, 195.0, 212.0, 238.0, 255.0, 300.0, 315.0]:
		var ang := deg_to_rad(a_deg) + randf_range(-0.08, 0.08)
		var r := randf_range(17.5, 23.0)
		tree(self, Vector3(cos(ang) * r, 0.0, sin(ang) * r), randf_range(0.9, 1.3))

	# 멀리 보이는 마을(위에서 내려다보면 불빛만 반짝인다)과 숲
	for p: Vector3 in [Vector3(-50.0, 0.0, -20.0), Vector3(-24.0, 0.0, -54.0), Vector3(-64.0, 0.0, -60.0),
			Vector3(-74.0, 0.0, 6.0), Vector3(6.0, 0.0, -76.0), Vector3(-40.0, 0.0, -90.0)]:
		var h := house(self, p, false, false)
		h.rotation.y = atan2(-p.x, -p.z) + randf_range(-0.5, 0.5)
		glow(self, p + Vector3(0.0, 3.0, 0.0), 7.0, Color(1.0, 0.72, 0.38, 0.5))
		houses.append(p)
	for i in 170:
		var ang := randf() * TAU
		var r := sqrt(randf_range(25.0 * 25.0, 125.0 * 125.0))
		# 카메라가 서는 쪽(+x +z)은 가리지 않게 비워 둔다
		if r < 60.0 and absf(angle_difference(ang, PI * 0.25)) < 1.1:
			continue
		var at := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var free := true
		for hp in houses:
			if at.distance_to(hp) < 7.5:
				free = false
		if free:
			tree(self, at, randf_range(1.0, 1.7))


func _begin() -> void:
	# 제목 화면에서 오가던 상자를 처음 자리로 돌려놓는다
	dir = 1.0
	off = -RANGE
	_place_mv()
	lbl_center.add_theme_color_override("font_color", GOLD)
	hint("Space 또는 클릭으로 상자를 떨어뜨리세요", 4.0)


func _input_game(event: InputEvent) -> void:
	if t < 0.3:
		return   # 시작하자마자 잘못 눌러 바로 끝나는 일을 막는다
	if event is InputEventKey:
		var key: Key = event.physical_keycode
		if event.pressed and not event.echo and (key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER):
			want_drop = true
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			want_drop = true


func _tick(delta: float) -> void:
	if dead:
		# 빗나간 상자가 떨어지는 것을 잠깐 보여 준 뒤 결과를 띄운다
		dead_t -= delta
		if dead_t <= 0.0:
			_end()
		return
	var press := bot_drop if auto else want_drop
	want_drop = false
	# 방금 떨어뜨린 직후의 겹친 입력(연타)은 넘긴다: 새 상자가 아직 탑에 닿을 수 없는 짧은 시간
	lock_t = maxf(lock_t - delta, 0.0)
	if lock_t > 0.0:
		press = false
	if press:
		_drop()
	else:
		_slide(delta)
	set_hud("점수 %d" % score, "%d층" % floors, ("퍼펙트 x%d" % streak) if streak > 0 else "")


func _idle(delta: float) -> void:
	if phase == Phase.TITLE:
		_slide(delta)   # 제목 화면에서도 상자가 오간다
	_move_pieces(delta)

	# 카메라: 탑 꼭대기를 비스듬히 내려다보며 따라 올라간다
	var want_pos: Vector3
	var want_look: Vector3
	var rate := 3.5
	if dead:
		# 끝: 뒤로 물러나 탑 전체를 보여 준다(결과 상자에 가리지 않게 탑을 화면 왼쪽에 둔다)
		# 낮은 탑은 조금 위에서 언덕까지 내려다보고, 높은 탑은 옆에서 하늘을 배경으로 본다
		var tall := clampf(top_y / 25.0, 0.0, 1.0)
		var dist := maxf(top_y * 1.1 + 6.0, 28.0)
		var side := Vector3(0.7071, 0.0, -0.7071) * dist * 0.7
		want_look = Vector3(0.0, top_y * 0.5 + 1.0, 0.0) + side
		want_pos = want_look + Vector3(0.7, lerpf(0.3, 0.13, tall), 0.7).normalized() * dist
		rate = 2.4
	else:
		# 올라갈수록 카메라를 낮추고 시선을 들어, 오로라와 별이 뜬 하늘이 배경이 되게 한다
		var rise := clampf(floors / 14.0, 0.0, 1.0)
		rise = rise * rise * (3.0 - 2.0 * rise)
		# 상자가 작아지면 조금 다가가서 크게 보여 준다
		var closer := lerpf(0.78, 1.0, clampf((maxf(top_size.x, top_size.y) - 1.5) / 3.0, 0.0, 1.0))
		var cx := top_c.x * 0.7
		var cz := top_c.y * 0.7
		want_look = Vector3(cx, top_y + CAM_LIFT * rise * closer, cz)
		want_pos = Vector3(cx + CAM_SIDE * closer,
			top_y + lerpf(CAM_UP_LOW, CAM_UP_HIGH, rise) * closer, cz + CAM_SIDE * closer)
	var k := 1.0 - exp(-rate * delta)
	cam_pos = cam_pos.lerp(want_pos, k)
	cam_look = cam_look.lerp(want_look, k)
	cam.position = cam_pos
	cam.look_at(cam_look, Vector3.UP)
	snow.position = Vector3(cam_look.x, cam_look.y + 16.0, cam_look.z)


# ---------------------------------------------------------------- 상자

func _color(i: int) -> Color:
	var c: Color = GIFT_COLORS[i % GIFT_COLORS.size()]
	return c


func _ribbon(i: int) -> Color:
	var c: Color = RIBBONS[i % RIBBONS.size()]
	return c


## 오가는 방향의 단위 벡터.
func _along() -> Vector3:
	return Vector3.RIGHT if axis == 0 else Vector3.BACK


## 언덕 표면 위의 점.
func _on_hill(x: float, z: float) -> Vector3:
	var k := 1.0 - (x * x + z * z) / (HILL_R * HILL_R)
	return Vector3(x, maxf(HILL_TOP - HILL_H + HILL_H * sqrt(maxf(k, 0.0)), 0.0), z)


## 선물 상자의 리본 매듭을 보이거나 숨긴다(탑에 깔린 상자는 숨긴다).
func _bow(n: Node3D, on: bool) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi and mi.mesh is SphereMesh:
			mi.visible = on


## 탑 꼭대기 높이에서 오갈 새 상자를 만든다. 층마다 x, z 방향을 번갈아 온다.
func _spawn_box() -> void:
	axis = floors % 2
	speed = minf(SPEED_MIN + floors * 0.22, SPEED_MAX)
	dir = 1.0
	if floors >= 8 and randf() < 0.5:
		dir = -1.0   # 높이 올라가면 어느 쪽에서 올지 모른다
	off = -RANGE * dir
	mv = gift(self, Vector3(top_size.x, BOX_H, top_size.y), Vector3.ZERO, _color(floors + 1), _ribbon(floors + 1))
	_place_mv()
	# 불쑥 나타나지 않게 살짝 커지며 등장한다
	mv.scale = Vector3(0.5, 0.5, 0.5)
	create_tween().tween_property(mv, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _place_mv() -> void:
	mv.position = Vector3(top_c.x, top_y + BOX_H * 0.5, top_c.y) + _along() * off


func _slide(delta: float) -> void:
	if mv == null:
		return
	off += dir * speed * delta
	if off > RANGE:
		off = RANGE * 2.0 - off
		dir = -1.0
	elif off < -RANGE:
		off = -RANGE * 2.0 - off
		dir = 1.0
	_place_mv()


## 떨어뜨리기: 아래 상자와 겹친 부분만 남긴다.
func _drop() -> void:
	var span: float = top_size.x if axis == 0 else top_size.y    # 오가는 방향의 상자 길이
	var other: float = top_size.y if axis == 0 else top_size.x
	var ad := absf(off)
	if span - ad < KEEP_MIN:
		_miss()
		return
	floors += 1
	var col := _color(floors)
	var perfect := ad <= PERFECT
	var grown := false
	mv.queue_free()
	mv = null
	if perfect:
		# 딱 맞았다: 잘리지 않고 아래 상자에 맞춰 붙는다
		streak += 1
		perfects += 1
		best_streak = maxi(best_streak, streak)
		if streak % 3 == 0 and (top_size.x < BASE or top_size.y < BASE):
			top_size.x = minf(top_size.x + GROW, BASE)
			top_size.y = minf(top_size.y + GROW, BASE)
			grown = true
	else:
		# 삐져나온 쪽은 잘라 떨어뜨리고, 겹친 부분만 남긴다
		streak = 0
		var sgn := signf(off)
		var from := Vector3(top_c.x, top_y + BOX_H * 0.5, top_c.y) + _along() * sgn * (span + ad) * 0.5
		_cut_piece(from, ad, other, sgn, col, _ribbon(floors))
		if axis == 0:
			top_c.x += off * 0.5
			top_size.x = span - ad
		else:
			top_c.y += off * 0.5
			top_size.y = span - ad

	# 남은 크기에 맞춰 새로 만든 상자를 탑에 올린다(살짝 떠 있다가 내려앉는다)
	top_y += BOX_H
	var rest := Vector3(top_c.x, top_y - BOX_H * 0.5, top_c.y)
	top_node = gift(self, Vector3(top_size.x, BOX_H, top_size.y), rest + Vector3(0.0, 0.25, 0.0), col, _ribbon(floors))
	_bow(top_node, false)
	create_tween().tween_property(top_node, "position:y", rest.y, 0.07).set_ease(Tween.EASE_IN)

	var pts := 10
	var at := Vector3(top_c.x, top_y + 0.9, top_c.y)
	# 점수 글자는 잇따라 떠도 겹치지 않게 층마다 탑 좌우로 번갈아 띄운다
	var pop_at := at + Vector3(0.0, 0.8, 0.0) + Vector3(0.7071, 0.0, -0.7071) * (2.2 if floors % 2 == 0 else -2.2)
	lock_t = 0.12
	if perfect:
		pts += 5 * mini(streak, 10)
		score += pts
		_pop(pop_at, "퍼펙트! +%d" % pts, GOLD, 64)
		sfx("coin", 1.0 + 0.07 * mini(streak - 1, 10))
		_frame_fx(rest, top_size, GREEN if grown else GOLD)
		burst(at, GOLD, 14 + 4 * mini(streak, 6), 6.0)
		play_anim(helper, "Jump", "Idle")
		if grown:
			banner("상자가 다시 커졌어요!", GREEN, 1.3)
			sfx("power", 1.0, -3.0)
	else:
		score += pts
		_pop(pop_at, "+%d" % pts, WHITE, 56)
		sfx("crack", randf_range(0.9, 1.1), -2.0)
		sfx("thud", 1.3, -9.0)
		shake(0.07)
	if floors % 10 == 0:
		banner("%d층 돌파!" % floors, GOLD)
		sfx("jingle")
		shake(0.15)
		for i in 4:
			burst(at + Vector3(randf_range(-2.5, 2.5), randf_range(0.0, 1.5), randf_range(-2.5, 2.5)), _color(floors + i), 26, 10.0)
	_spawn_box()


## 잘려 나간 조각: 같은 색 상자에 리본 한 줄. 바깥으로 구르며 떨어진다.
func _cut_piece(at: Vector3, width: float, other: float, sgn: float, col: Color, ribbon: Color) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var band := minf(other * 0.18, 0.5)
	if axis == 0:
		box(n, Vector3(width, BOX_H, other), Vector3.ZERO, shared_mat(col, 0.0, 0.55))
		box(n, Vector3(width * 1.02, BOX_H * 1.02, band), Vector3.ZERO, shared_mat(ribbon, 0.3, 0.4))
	else:
		box(n, Vector3(other, BOX_H, width), Vector3.ZERO, shared_mat(col, 0.0, 0.55))
		box(n, Vector3(band, BOX_H * 1.02, width * 1.02), Vector3.ZERO, shared_mat(ribbon, 0.3, 0.4))
	_fall(n, sgn, randf_range(2.2, 3.2), false)


## 노드를 바깥쪽(sgn)으로 밀며 떨어뜨린다. 위쪽이 바깥으로 넘어가게 돈다.
## whole: 통째로 떨어지는 상자(눈밭에 닿을 때까지 사라지지 않는다)
func _fall(n: Node3D, sgn: float, push: float, whole: bool) -> void:
	var spin := (Vector3(0.0, 0.0, -sgn) if axis == 0 else Vector3(sgn, 0.0, 0.0)) * randf_range(2.2, 3.6)
	pieces.append({"node": n, "vel": _along() * (sgn * push + dir * speed * 0.12), "spin": spin,
		"life": 0.0, "whole": whole})


func _move_pieces(delta: float) -> void:
	for i in range(pieces.size() - 1, -1, -1):
		var p: Dictionary = pieces[i]
		var n: Node3D = p["node"]
		var vel: Vector3 = p["vel"]
		var spin: Vector3 = p["spin"]
		var life: float = p["life"]
		var whole: bool = p["whole"]
		vel.y -= 26.0 * delta
		life += delta
		p["vel"] = vel
		p["life"] = life
		n.position += vel * delta
		n.rotation += spin * delta
		var gone := false
		if n.position.y < _on_hill(n.position.x, n.position.z).y + 0.4:
			# 눈밭에 떨어졌다: 눈이 튀고 사라진다
			burst(n.position, Color(1, 1, 1), 26 if whole else 10, 5.0)
			if whole:
				sfx("thud", 0.9, -3.0)
			gone = true
		elif not whole and life > 1.5:
			# 높은 데서 잘린 조각은 떨어지다 작아지며 사라진다
			var s := maxf(1.0 - (life - 1.5) / 0.3, 0.02)
			n.scale = Vector3(s, s, s)
			gone = life > 1.8
		if gone:
			n.queue_free()
			pieces.remove_at(i)


## 떠오르며 사라지는 글자. 공용 popup 과 달리 글자 테두리까지 함께 옅어진다.
func _pop(at: Vector3, text: String, color: Color, px: int) -> void:
	var l := label3d(self, text, at, px, color)
	l.no_depth_test = true
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y + 2.2, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


## 퍼펙트: 상자 둘레에서 퍼져 나가는 빛 고리.
func _frame_fx(at: Vector3, size: Vector2, color: Color) -> void:
	var m := mat(Color(color.r, color.g, color.b, 0.95), 4.0)
	var n := Node3D.new()
	n.position = at
	add_child(n)
	for sgn: float in [-1.0, 1.0]:
		box(n, Vector3(size.x + 0.5, 0.16, 0.2), Vector3(0.0, 0.0, sgn * (size.y * 0.5 + 0.15)), m)
		box(n, Vector3(0.2, 0.16, size.y + 0.5), Vector3(sgn * (size.x * 0.5 + 0.15), 0.0, 0.0), m)
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector3(1.4, 1.0, 1.4), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(n.queue_free)


## 하나도 겹치지 않았다: 상자가 통째로 떨어지고 게임이 끝난다.
func _miss() -> void:
	dead = true
	dead_t = 1.1
	streak = 0
	_pop(mv.position + Vector3(0.0, 1.2, 0.0), "앗!", RED, 110)
	_fall(mv, signf(off), 5.0, true)
	mv = null
	sfx("bad")
	sfx("whoosh", 0.8, -4.0)
	shake(0.45)
	flash(Color(1.0, 0.2, 0.15), 0.22)


func _end() -> void:
	# 완성된 탑 꼭대기에 리본 매듭과 별빛을 단다
	_bow(top_node, true)
	var tip := Vector3(top_c.x, top_y + 1.1, top_c.y)
	sphere(self, 0.32, tip, mat(GOLD, 5.0))
	glow(self, tip, 5.0, Color(1.0, 0.85, 0.4, 0.8))
	omni(self, tip, Color(1.0, 0.85, 0.5), 3.0, 10.0)
	var headline := "%d층에서 멈췄어요" % floors
	if floors == 0:
		headline = "한 층도 못 쌓았어요"
	elif floors >= 30:
		headline = "하늘에 닿은 %d층 탑!" % floors
	elif floors >= 10:
		headline = "%d층 탑 완성!" % floors
	finish(["쌓은 층  %d" % floors, "퍼펙트  %d번" % perfects, "최대 연속 퍼펙트  x%d" % best_streak],
		headline, floors >= 30)


func _auto_play(_delta: float) -> void:
	# 상자가 '탑 가운데 + 무작위 오차' 지점을 지나는 순간 누른다. 층이 오를수록 오차가 커진다
	bot_drop = false
	if mv == null or dead:
		return
	if bot_floor != floors:
		bot_floor = floors
		bot_aim = clampf(randfn(0.0, 0.1 + 0.0014 * floors * floors), -6.0, 6.0)
		bot_skip = 1 if randf() < 0.2 else 0   # 가끔은 한 번 지나가게 둔다
		bot_prev = off
		return
	if (bot_prev - bot_aim) * (off - bot_aim) <= 0.0:
		if bot_skip > 0:
			bot_skip -= 1
		else:
			bot_drop = true
	bot_prev = off
