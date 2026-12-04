extends "res://common/game.gd"
## 02 선물 받기
## 하늘을 오가는 썰매가 떨어뜨리는 선물을 머리에 인 자루로 받는다. 석탄은 피한다.

const FIELD_X := 11.0      # 산타가 움직일 수 있는 좌우 범위
const SANTA_S := 1.6
const SACK_Y := 3.72       # 자루 바닥 높이(산타 모자 위)
const CATCH_Y := 5.0       # 물건이 이 높이까지 내려오면 자루에 들어간다
const CATCH_R := 1.6       # 받는 너비(반쪽)
const COAL_R := 1.25       # 석탄에 맞는 너비(반쪽)
const SLEIGH_Y := 14.2
const DROP_Y := 12.8
const GAME_TIME := 60.0
const MAX_SPEED := 15.0
const DASH_SPEED := 40.0   # × DASH_TIME = 한 번에 6칸
const DASH_TIME := 0.15
const DASH_COOL := 1.0
const PEEK_AT := [4, 12, 24]   # 선물을 이만큼 받을 때마다 자루 위로 선물이 하나씩 삐져나온다

var player: Node3D
var sack: Node3D
var sack_tw: Tween
var peek: Array[Node3D] = []
var dash_ring: MeshInstance3D
var ring_mat: StandardMaterial3D
var sleigh: Node3D
var sleigh_tw: Tween
var deer: Array[Node3D] = []
var coal_mat: StandardMaterial3D
var trail_mesh := {}       # 색 → 반짝이 조각(같은 색은 한 번만 만든다)
var px := -FIELD_X         # 제목 화면에서는 설명 상자 옆에 서 있는다
var pvx := 0.0
var facing := 1.0
var moving := false
var dash_t := 0.0
var dash_cool := 0.0
var ghost_t := 0.0
var want_dash := false     # Space(또는 봇)가 켠다
var time_left := GAME_TIME
var last_tick := 0
var warned := false        # "10초 남았어요!" 는 한 번만
var lives := 3
var combo := 0
var best_combo := 0
var caught := 0
var missed := 0
var pop_side := 1.0        # 점수 글자가 겹치지 않게 좌우로 번갈아 띄운다
var spawn_t := 1.2
var candy_at := 7.0        # 다음 사탕 지팡이가 나올 시각
var candy_n := 0
var sleigh_x := 6.0
var sleigh_dir := -1.0
var turn_t := 3.0
var items: Array[Dictionary] = []   # {node, kind, x0, tx, speed, mark, mat, spin}
# 자동 플레이가 대신 누르는 입력
var bot_x := 0.0
var bot_think := 0.0


func _setup() -> void:
	how = "A / D 또는 방향키   좌우로 달리기\nSpace   대시 (가던 쪽으로 휙)\n\n썰매에서 떨어지는 선물을 머리 위 자루로 받으세요.\n황금 선물은 +50점, 사탕 지팡이는 시간 +3초.\n검은 석탄을 받으면 목숨이 줄어요!"
	music_file = "music_cheerful.mp3"
	make_world("day", {"shadow_dist": 90.0})
	make_ground()
	make_snow(700, Vector3(26.0, 1.0, 16.0), Vector3(0.0, 21.0, -2.0))
	make_cam(Vector3(0.0, 9.0, 22.0), Vector3(0.0, 8.0, 0.0), 50.0)
	coal_mat = mat(Color(0.07, 0.07, 0.09), 0.0, 0.95)

	# 배경: 오두막 세 채와 숲, 구경꾼들
	house(self, Vector3(-15.5, 0.0, -13.0))
	house(self, Vector3(1.0, 0.0, -18.0), true)
	house(self, Vector3(16.5, 0.0, -12.0))
	for i in 70:
		tree(self, Vector3(randf_range(-62.0, 62.0), 0.0, randf_range(-78.0, -25.0)), randf_range(1.0, 1.7))
	for sgn: float in [-1.0, 1.0]:
		for i in 8:
			tree(self, Vector3(sgn * randf_range(25.0, 52.0), 0.0, randf_range(-22.0, 3.0)), randf_range(1.0, 1.5))
	tree(self, Vector3(-7.5, 0.0, -9.0), 1.25, true)
	model(self, "snowman-hat", Vector3(8.5, 0.0, -7.5), -15.0, 2.8)
	model(self, "snowman", Vector3(-11.5, 0.0, -6.5), 25.0, 2.6)
	model(self, "bench", Vector3(6.0, 0.0, -10.5), 10.0, 2.6)
	for i in 5:
		model(self, str(PRESENTS[i]), Vector3(-9.6 + i * 1.1, 0.0, -8.0 + (i % 2) * 0.9), randf() * 360.0, 2.2)
	# 놀이터 양 끝을 알려 주는 등불 기둥
	for sgn: float in [-1.0, 1.0]:
		model(self, "lantern", Vector3(sgn * 14.6, 0.0, -0.4), 0.0, 2.0)
		glow(self, Vector3(sgn * 14.6, 2.85, -0.4), 2.2, Color(1.0, 0.7, 0.35, 0.5))

	_build_player()
	_build_sleigh()


## 산타, 머리에 인 자루, 발밑의 대시 표시 고리.
func _build_player() -> void:
	player = santa(self, Vector3(px, 0.0, 0.0), 0.0, SANTA_S)
	sack = Node3D.new()
	sack.position = Vector3(px, SACK_Y, 0.0)
	add_child(sack)
	var cloth := mat(Color(0.07, 0.5, 0.26), 0.0, 0.85)
	var bottom := sphere(sack, 0.82, Vector3(0.0, 0.42, 0.0), cloth)
	bottom.scale = Vector3(1.0, 0.6, 1.0)
	cylinder(sack, 0.8, 1.0, Vector3(0.0, 0.9, 0.0), cloth, 1.18)
	cylinder(sack, 1.08, 0.04, Vector3(0.0, 1.36, 0.0), mat(Color(0.02, 0.14, 0.07)))
	ring(sack, 1.18, Vector3(0.0, 1.4, 0.0), mat(Color(0.96, 0.72, 0.2), 0.0, 0.5), 0.19)
	var patch := box(sack, Vector3(0.55, 0.42, 0.05), Vector3(0.12, 0.86, 0.98), mat(Color(0.88, 0.14, 0.16), 0.0, 0.8))
	patch.rotation_degrees = Vector3(-21.0, 0.0, 8.0)
	# 자루 위로 삐져나올 선물들(처음에는 숨겨 둔다)
	var spots := [Vector3(-0.42, 1.55, 0.1), Vector3(0.45, 1.6, -0.1), Vector3(0.02, 1.72, 0.3)]
	for i in spots.size():
		var g := gift(sack, Vector3(0.62, 0.62, 0.62), spots[i], GIFT_COLORS[(i * 2 + 1) % GIFT_COLORS.size()])
		g.rotation_degrees = Vector3(randf_range(-12.0, 12.0), randf() * 90.0, randf_range(-12.0, 12.0))
		g.visible = false
		peek.append(g)

	ring_mat = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.25, 0.75, 1.0, 0.8)
	dash_ring = ring(self, 1.3, Vector3(px, 0.06, 0.0), ring_mat, 0.07)
	dash_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 하늘을 오가는 썰매와 순록 두 마리(앞이 +X).
func _build_sleigh() -> void:
	sleigh = Node3D.new()
	sleigh.position = Vector3(sleigh_x, SLEIGH_Y, 0.0)
	sleigh.rotation.y = 0.0 if sleigh_dir > 0.0 else PI
	add_child(sleigh)
	model(sleigh, "sleigh-ai", Vector3.ZERO, 0.0, 5.0)
	for i in 2:
		deer.append(model(sleigh, "reindeer", Vector3(4.3 + i * 2.3, -1.4, 0.0), 90.0, 2.0))
	sphere(deer[1], 0.06, Vector3(0.0, 0.69, 0.45), mat(Color(1.0, 0.1, 0.1), 5.0))
	box(sleigh, Vector3(4.4, 0.07, 0.07), Vector3(4.4, 0.1, 0.0), mat(Color(1.0, 0.8, 0.2), 0.4))
	var dust := CPUParticles3D.new()
	dust.mesh = _bit(Color(1.0, 0.85, 0.3), 0.14)
	dust.amount = 28
	dust.lifetime = 0.8
	dust.position = Vector3(-2.6, -0.8, 0.0)
	dust.direction = Vector3(0.0, 0.3, 0.0)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 1.6
	dust.gravity = Vector3(0.0, -2.5, 0.0)
	sleigh.add_child(dust)
	_no_shadow(sleigh)


## 떨어지는 물건과 썰매는 땅에 진짜 그림자를 드리우지 않게 한다(낙하 지점 표시와 헷갈리지 않게).
func _no_shadow(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in node.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 반짝이 조각 하나(스스로 빛나는 작은 상자).
func _bit(color: Color, size: float) -> BoxMesh:
	var key := "%s|%.2f" % [color.to_html(), size]
	if not trail_mesh.has(key):
		var bm := BoxMesh.new()
		bm.size = Vector3(size, size, size)
		bm.material = mat(color, 3.0)
		trail_mesh[key] = bm
	return trail_mesh[key]


func _begin() -> void:
	if quick:
		# 다시 하기: 설명 상자가 없으니 한가운데에서 시작
		px = 0.0
		player.position.x = px
	hint("A / D 달리기   ·   Space 대시", 4.0)
	banner("선물을 받아라!", GOLD, 1.3)


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		want_dash = true


func _idle(delta: float) -> void:
	var level := clampf(t / 60.0, 0.0, 1.0)
	# 썰매: 좌우로 오가다가, 진행 중에는 가끔 갑자기 방향을 바꾼다
	turn_t -= delta
	var flip := false
	if (sleigh_x > FIELD_X + 0.8 and sleigh_dir > 0.0) or (sleigh_x < -FIELD_X - 0.8 and sleigh_dir < 0.0):
		flip = true
	elif turn_t <= 0.0:
		turn_t = randf_range(2.0, 5.0) - level
		flip = phase == Phase.PLAYING and absf(sleigh_x) < 7.0 and randf() < 0.5
	if flip:
		sleigh_dir = -sleigh_dir
		if sleigh_tw:
			sleigh_tw.kill()
		sleigh_tw = create_tween()
		sleigh_tw.tween_property(sleigh, "rotation:y", 0.0 if sleigh_dir > 0.0 else PI, 0.35)
	sleigh_x += sleigh_dir * lerpf(7.0, 11.0, level) * delta
	sleigh.position = Vector3(sleigh_x, SLEIGH_Y + sin(clock * 2.2) * 0.3, 0.0)
	for i in deer.size():
		deer[i].position.y = -1.4 + absf(sin(clock * 7.0 + i * 1.4)) * 0.3

	sack.position.x = px
	# 발밑 고리: 대시를 쓸 수 있으면 밝게, 쉬는 동안에는 작고 흐리게 차오른다
	dash_ring.position.x = px
	if dash_cool > 0.0:
		var k := 1.0 - dash_cool / DASH_COOL
		var s := lerpf(0.35, 1.0, k)
		dash_ring.scale = Vector3(s, 1.0, s)
		ring_mat.albedo_color.a = 0.3
	else:
		dash_ring.scale = Vector3.ONE
		ring_mat.albedo_color.a = 0.75 + 0.2 * sin(clock * 5.0)

	# 끝난 뒤에도 공중에 남은 것들은 마저 떨어진다(점수와는 무관)
	if phase == Phase.OVER:
		for i in range(items.size() - 1, -1, -1):
			var it: Dictionary = items[i]
			var n: Node3D = it["node"]
			n.position.y -= float(it["speed"]) * 1.4 * delta
			if n.position.y <= 0.6:
				burst(Vector3(n.position.x, 0.4, 0.0), Color(1, 1, 1), 8, 3.0)
				_remove(i)


func _tick(delta: float) -> void:
	var level := clampf(t / 60.0, 0.0, 1.0)

	# 시간
	time_left -= delta
	var sec := int(ceil(time_left))
	if sec <= 10 and sec != last_tick and time_left > 0.0:
		last_tick = sec
		sfx("tick")
		if not warned:
			warned = true
			banner("10초 남았어요!", RED, 1.3)
	if time_left <= 0.0:
		time_left = 0.0
		_end("시간 끝! 수고했어요")
		return

	# 산타 이동과 대시
	var ax := bot_x if auto else axis_x()
	if absf(ax) > 0.1:
		facing = signf(ax)
	dash_cool = maxf(dash_cool - delta, 0.0)
	if want_dash and dash_cool <= 0.0:
		_dash()
	want_dash = false
	if dash_t > 0.0:
		dash_t -= delta
		pvx = facing * DASH_SPEED
		ghost_t -= delta
		if ghost_t <= 0.0:
			ghost_t = 0.04
			_ghost()
		if dash_t <= 0.0:
			pvx = facing * MAX_SPEED * 0.6
	else:
		pvx = lerpf(pvx, ax * MAX_SPEED, minf(delta * 10.0, 1.0))
	px = clampf(px + pvx * delta, -FIELD_X, FIELD_X)
	player.position.x = px
	player.rotation.y = lerp_angle(player.rotation.y,
		deg_to_rad(70.0) * clampf(pvx / MAX_SPEED, -1.0, 1.0), minf(delta * 12.0, 1.0))
	var now_moving := absf(pvx) > 2.0
	if now_moving != moving:
		moving = now_moving
		play_anim(player, "Sprint" if moving else "Idle", "", 1.3)

	# 떨어뜨리기: 갈수록 자주, 가끔 여러 개를 한꺼번에
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = lerpf(0.9, 0.35, level) * randf_range(0.85, 1.15)
		if t > 6.0 and randf() < 0.1 + 0.2 * level:
			var count := 3 if randf() < 0.35 else 2
			var start := randf_range(-1.5, 1.5) - (count - 1) * 2.4
			for i in count:
				_drop(_pick_kind(level), sleigh_x + start + i * 4.8 + randf_range(-0.8, 0.8), level)
			spawn_t += 0.25
		else:
			var spread := 2.5 + 2.0 * level
			_drop(_pick_kind(level), sleigh_x + randf_range(-spread, spread), level)

	_move_items(delta)

	var right := hearts(lives, 3)
	if combo > 1:
		right += "   콤보 x%d" % combo
	set_hud("점수 %d" % score, "%d" % int(ceil(time_left)), right)
	lbl_center.add_theme_color_override("font_color", RED if time_left <= 10.0 else WHITE)
	lbl_right.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))


func _dash() -> void:
	dash_t = DASH_TIME
	dash_cool = DASH_COOL
	ghost_t = 0.0
	sfx("whoosh")
	burst(Vector3(px, 0.3, 0.3), Color(1, 1, 1), 16, 5.0)


## 대시 잔상: 붉은 그림자가 잠깐 남았다 사라진다.
func _ghost() -> void:
	var m := mat(Color(0.95, 0.2, 0.2, 0.5))
	var g := sphere(self, 1.0, Vector3(px, 2.0, 0.0), m)
	g.scale = Vector3(0.9, 1.9, 0.9)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.28)
	tw.tween_callback(g.queue_free)


func _pick_kind(level: float) -> String:
	# 사탕 지팡이는 정해진 때에만 나오고 갈수록 뜸해진다(시간이 끝없이 늘지 않게)
	if t >= candy_at:
		candy_n += 1
		candy_at = t + 9.0 + 2.0 * candy_n
		return "candy"
	var r := randf() * 100.0
	var coal := 0.0 if t < 5.0 else 16.0 + 12.0 * level
	if r < coal:
		return "coal"
	if r < coal + 7.0:
		return "gold"
	return "gift"


func _drop(kind: String, target_x: float, level: float) -> void:
	var x0 := clampf(sleigh_x, -FIELD_X - 1.0, FIELD_X + 1.0)
	var tx := clampf(target_x, -FIELD_X + 0.3, FIELD_X - 0.3)
	var n := Node3D.new()
	n.position = Vector3(x0, DROP_Y, 0.0)
	add_child(n)
	var mark_color := Color(0.05, 0.1, 0.3, 0.2)
	var trail := Color(1.0, 0.95, 0.7)
	if kind == "gift":
		model(n, str(PRESENTS[randi() % PRESENTS.size()]), Vector3(0.0, -0.9, 0.0), randf() * 360.0, 3.6)
	elif kind == "gold":
		gift(n, Vector3(1.7, 1.7, 1.7), Vector3.ZERO, Color(1.0, 0.76, 0.12), Color(0.85, 0.1, 0.12))
		glow(n, Vector3.ZERO, 5.0, Color(1.0, 0.85, 0.3, 0.6))
		mark_color = Color(0.7, 0.45, 0.0, 0.2)
		trail = Color(1.0, 0.8, 0.2)
	elif kind == "candy":
		model(n, "candy-cane-red", Vector3(0.0, -1.35, 0.0), 0.0, 6.0)
		glow(n, Vector3.ZERO, 4.2, Color(0.5, 0.85, 1.0, 0.5))
		mark_color = Color(0.0, 0.4, 0.8, 0.2)
		trail = Color(0.6, 0.9, 1.0)
	else:
		sphere(n, 0.72, Vector3.ZERO, coal_mat)
		sphere(n, 0.5, Vector3(0.5, 0.28, 0.1), coal_mat)
		sphere(n, 0.46, Vector3(-0.45, -0.22, 0.2), coal_mat)
		var ember := shared_mat(Color(1.0, 0.3, 0.05), 5.0)
		sphere(n, 0.15, Vector3(0.2, 0.3, 0.6), ember)
		sphere(n, 0.12, Vector3(-0.35, 0.1, 0.62), ember)
		sphere(n, 0.1, Vector3(0.3, -0.35, 0.55), ember)
		glow(n, Vector3.ZERO, 3.6, Color(1.0, 0.25, 0.08, 0.55))
		mark_color = Color(0.85, 0.05, 0.05, 0.2)
		trail = Color(1.0, 0.4, 0.1)
	# 뒤에 남는 반짝이 꼬리
	var p := CPUParticles3D.new()
	p.mesh = _bit(trail, 0.13)
	p.amount = 10
	p.lifetime = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0.0, 2.0, 0.0)
	n.add_child(p)
	_no_shadow(n)
	# 떨어질 자리를 알려 주는 바닥 그림자
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = mark_color
	var mark := cylinder(self, 1.1, 0.02, Vector3(tx, 0.04, 0.0), mm)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	items.append({"node": n, "kind": kind, "x0": x0, "tx": tx, "mark": mark, "mat": mm,
		"speed": lerpf(5.5, 11.0, level) * randf_range(0.93, 1.07),
		"spin": randf_range(1.5, 3.5) * (1.0 if randf() < 0.5 else -1.0)})
	sfx("drop", randf_range(0.9, 1.25), -15.0)


## 떨어진 정도(0 = 썰매, 1 = 자루 높이).
func _fall_k(n: Node3D) -> float:
	return clampf((DROP_Y - n.position.y) / (DROP_Y - CATCH_Y), 0.0, 1.0)


func _move_items(delta: float) -> void:
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		var n: Node3D = it["node"]
		var kind: String = it["kind"]
		var x0: float = it["x0"]
		var tx: float = it["tx"]
		var spin: float = it["spin"]
		var speed: float = it["speed"]
		# 천천히 떨어지기 시작해 점점 빨라진다. 옆으로 던져진 뒤에는 곧게 떨어진다
		n.position.y -= speed * lerpf(0.6, 1.4, _fall_k(n)) * delta
		var k := _fall_k(n)
		n.position.x = lerpf(x0, tx, 1.0 - (1.0 - k) * (1.0 - k))
		if kind == "candy":
			n.rotate_z(spin * delta)
		else:
			n.rotate_y(spin * delta)
		var mark: MeshInstance3D = it["mark"]
		var mm: StandardMaterial3D = it["mat"]
		mm.albedo_color.a = lerpf(0.2, 0.62, k)
		var ms := lerpf(1.8, 1.0, k)
		mark.scale = Vector3(ms, 1.0, ms)

		# 자루 테두리를 조금 지난 것도 받아 준다. 석탄은 반대로 좁고 짧게(억울하게 맞지 않도록)
		var y := n.position.y
		var reach := CATCH_R
		var window := 1.3
		if kind == "coal":
			reach = COAL_R
			window = 0.7
		if y <= CATCH_Y and y > CATCH_Y - window and absf(n.position.x - px) <= reach:
			_remove(i, "" if kind == "coal" else "sack")
			_catch(kind)
		elif y <= 0.6:
			var at := Vector3(n.position.x, 0.4, 0.0)
			_remove(i, "" if kind == "coal" else "flat")
			_land(kind, at)
		if phase != Phase.PLAYING:
			return


## 물건을 목록에서 빼고 치운다. mode "sack": 자루 속으로 쏙 · "flat": 눈밭에 눌리며 사라짐 · "": 바로.
func _remove(i: int, mode := "") -> void:
	var it: Dictionary = items[i]
	var n: Node3D = it["node"]
	(it["mark"] as Node3D).queue_free()
	items.remove_at(i)
	if mode == "":
		n.queue_free()
		return
	var tw := create_tween()
	if mode == "sack":
		n.reparent(sack)
		tw.tween_property(n, "position", Vector3(0.0, 1.0, 0.0), 0.12)
		tw.parallel().tween_property(n, "scale", Vector3(0.25, 0.25, 0.25), 0.12)
	else:
		tw.tween_property(n, "scale", Vector3(1.3, 0.12, 1.3), 0.14)
		tw.parallel().tween_property(n, "position:y", 0.15, 0.14)
	tw.tween_callback(n.queue_free)


func _catch(kind: String) -> void:
	var at := Vector3(px, CATCH_Y + 0.4, 0.0)
	# 자루가 출렁
	if sack_tw:
		sack_tw.kill()
	sack.scale = Vector3(1.25, 0.75, 1.25)
	sack_tw = create_tween()
	sack_tw.tween_property(sack, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if kind == "coal":
		lives -= 1
		combo = 0
		flash()
		shake(0.5)
		sfx("bad")
		burst(at, Color(0.12, 0.12, 0.15), 26, 7.0)
		_pop("앗, 석탄!", RED, 84)
		if lives <= 0:
			_end("석탄을 너무 많이 받았어요!")
		return
	combo += 1
	best_combo = maxi(best_combo, combo)
	var bonus := mini(combo - 1, 10) * 2
	if kind == "gift":
		caught += 1
		score += 10 + bonus
		_pop("+%d" % (10 + bonus), WHITE)
		sfx("coin", 1.0 + 0.03 * mini(combo, 12))
		burst(at, GREEN, 16, 6.0)
	elif kind == "gold":
		caught += 1
		score += 50 + bonus
		_pop("+%d" % (50 + bonus), GOLD, 96)
		sfx("deliver_gold")
		burst(at, GOLD, 40, 9.0)
		shake(0.15)
	else:
		time_left += 3.0
		_pop("+3초", ICE, 84)
		flash(Color(0.4, 0.8, 1.0), 0.16)
		sfx("power")
		burst(at, ICE, 24, 7.0)
	for i in peek.size():
		if caught >= int(PEEK_AT[i]) and not peek[i].visible:
			peek[i].visible = true
			peek[i].scale = Vector3(0.05, 0.05, 0.05)
			create_tween().tween_property(peek[i], "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if combo == 10 or combo == 20 or combo == 30 or combo == 50:
		banner("%d 콤보!" % combo, GOLD)
		sfx("jingle")


## 자루 위에 뜨는 글자. 연달아 받아도 겹치지 않게 좌우로 번갈아 띄운다.
func _pop(text: String, color: Color, size := 72) -> void:
	pop_side = -pop_side
	popup(Vector3(px + pop_side * 1.4, CATCH_Y + 1.5, 0.0), text, color, size)


func _land(kind: String, at: Vector3) -> void:
	if kind == "coal":
		burst(at, Color(0.12, 0.12, 0.15), 10, 3.0)
		sfx("thud", 1.3, -10.0)
		return
	burst(at, Color(1, 1, 1), 12, 4.0)
	if kind == "candy":
		return
	missed += 1
	if combo > 1:
		popup(at + Vector3(0.0, 1.0, 0.0), "콤보 끊김", Color(0.8, 0.85, 1.0), 64)
	combo = 0
	sfx("miss", 1.0, -6.0)


func _end(headline: String) -> void:
	# 산타는 멈춰 서서 앞을 본다
	pvx = 0.0
	moving = false
	play_anim(player, "Idle")
	create_tween().tween_property(player, "rotation:y", 0.0, 0.25)
	var lines := ["받은 선물  %d개" % caught, "최대 콤보  x%d" % best_combo, "놓친 선물  %d개" % missed]
	if lives > 0:
		# 끝까지 버텼으면 남은 목숨만큼 덤
		score += lives * 50
		lines.append("남은 목숨 보너스  +%d" % (lives * 50))
	finish(lines, headline)


## 봇: 닿을 수 있는 것 중 가장 먼저 떨어지는 '받을 것' 아래로 간다. 석탄이 머리 위로 오면 비키고,
## 가는 길목에 떨어지면 그 앞에서 기다린다. 열에 하나는 못 보고 지나친다(실수).
func _auto_play(delta: float) -> void:
	bot_think -= delta
	if bot_think > 0.0:
		return
	bot_think = 0.08
	var best_eta := 999.0
	var target_x := px
	var have := false
	var coals: Array[float] = []   # 곧 자루 높이를 지날 석탄들의 x
	for it in items:
		var n: Node3D = it["node"]
		var coal: bool = it["kind"] == "coal"
		if n.position.y < CATCH_Y - (0.7 if coal else 0.4):
			continue
		if not it.has("bot_ok"):
			it["bot_ok"] = randf() > 0.1
		if not it["bot_ok"]:
			continue
		var tx: float = it["tx"]
		var speed: float = it["speed"]
		# 남은 시간: 속도가 0.6배 → 1.4배로 빨라지는 것을 감안한다
		var eta := (DROP_Y - CATCH_Y) / speed * 1.25 * log(1.4 / (0.6 + 0.8 * _fall_k(n)))
		if coal:
			if eta < 0.5:
				coals.append(tx)
			continue
		if absf(tx - px) - CATCH_R * 0.5 > MAX_SPEED * eta + 5.0:
			continue
		if eta < best_eta:
			best_eta = eta
			target_x = tx
			have = true
	var dx := target_x - px
	bot_x = clampf(dx * 0.6, -1.0, 1.0) if have else 0.0
	var dash := have and absf(dx) > 6.0 and best_eta < 0.55
	var safe := COAL_R + 0.35
	for cx in coals:
		if absf(cx - px) < safe:
			# 머리 위로 온다: 가까운 쪽으로 비킨다(막다른 쪽이면 반대로)
			var go := cx + safe + 0.2 if px >= cx else cx - safe - 0.2
			if absf(go) > FIELD_X:
				go = 2.0 * cx - go
			bot_x = signf(go - px)
			dash = false
			break
		if have and (cx - px) * dx > 0.0 and absf(cx - px) < absf(dx) + safe:
			# 가는 길목에 떨어진다: 지나갈 때까지 그 앞에서 기다린다
			bot_x = clampf((cx - signf(dx) * (safe + 0.4) - px) * 0.6, -1.0, 1.0)
			dash = false
	if dash:
		want_dash = true
