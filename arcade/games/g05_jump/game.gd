extends "res://common/game.gd"
## 05 선물 징검다리
## 얼어붙은 호수 위에 놓인 선물 상자를 '꾹 눌렀다 떼기'로 건너뛴다.
## 오래 누를수록 멀리 뛰고, 상자 정중앙에 내리면 보너스가 붙는다.

enum St { IDLE, CHARGE, AIR, FALL, SINK }

const TOP_Y := 2.0          # 발판 윗면 높이
const DEPTH := 3.5          # 발판 깊이(z)
const MIN_DIST := 1.5       # 힘 0 일 때 뛰는 거리
const MAX_DIST := 13.0      # 힘 1 일 때 뛰는 거리
const CHARGE_TIME := 1.3    # 힘이 가득 차는 데 걸리는 시간
const AIR_TIME := 0.55      # 공중에 떠 있는 시간
const CENTER_TOL := 0.45    # 정중앙 판정 범위
const EDGE_TOL := 0.2       # 가장자리 봐주기
const SANTA_S := 1.25
const SANTA_ROT := 62.0     # +X 쪽을 보되 얼굴이 카메라에도 보이게 살짝 돌려 세운다
const NEAR_LEFT := 1.3      # 틈으로 떨어질 때 왼쪽·오른쪽 상자에서 띄우는 거리
const NEAR_RIGHT := 1.6
const HEAD_DEPTH := 0.9     # 물에 빠졌을 때 머리만 나오는 깊이
const AHEAD := 4            # 앞에 미리 놓아 두는 발판 수
const GUIDE_JUMPS := 5      # 착지 표시를 보여 주는 처음 점프 수
const GAUGE_H := 2.6        # 힘 막대 길이
const CAM_OFFSET := Vector3(5.5, 7.5, 15.0)
const LOOK_OFFSET := Vector3(5.0, 3.2, 0.0)
const SIDE_SHIFT := 5.0     # 제목·결과 화면에서는 산타가 안내 상자 왼쪽에 보이게 카메라를 민다

var player: Node3D
var st := St.IDLE
var sx := 0.0               # 산타 x
var plats: Array[Dictionary] = []   # {node, x, w}
var cur := 0                # 지금 서 있는 발판 번호(plats 안)
var made := 0               # 지금까지 만든 발판 수(많을수록 어려워진다)
var power := 0.0
var tick_step := 0          # 힘이 찰 때 '똑똑' 소리를 낸 단계
var jumps := 0
var crossed := 0
var centers := 0
var streak := 0
var best_streak := 0
var air_t := 0.0
var air_from := 0.0
var air_dist := 0.0
var air_h := 0.0
var fall_lo := 0.0
var fall_hi := 0.0
var sink_t := 0.0
var sink_clock := 0.0
var surfaced := false
var focus_x := 0.0          # 카메라가 따라가는 x
var cam_shift := 0.0
var scenery: Array[Node3D] = []
var scenery_x := -72.0
var ice: MeshInstance3D
var guide: MeshInstance3D
var guide_ok: StandardMaterial3D
var guide_bad: StandardMaterial3D
var gauge: Node3D
var gauge_fill: MeshInstance3D
var gauge_mat: StandardMaterial3D
var squash_tw: Tween
var dip_tw: Tween
var press_tw: Tween
var armed := false          # 시작(또는 일시정지 해제) 뒤 손을 한 번 뗀 다음부터 누름을 받는다
var last_frame := -1
# 자동 플레이가 대신 누르는 입력
var bot_hold := false
var bot_wait := 0.7
var bot_power := 0.0


func _setup() -> void:
	how = "Space (또는 마우스 왼쪽)를 꾹 누르면 힘이 모여요.\n손을 떼는 순간, 모은 힘만큼 멀리 폴짝!\n\n다음 선물 상자 위에 내리면 +1\n정중앙에 내리면 +3, 연속이면 보너스가 점점 커져요.\n상자 사이로 떨어지면 얼음물에 풍덩!"
	make_world("day", {"shadow_dist": 90.0})
	make_ground()
	make_snow(700, Vector3(30.0, 1.0, 22.0), Vector3(0.0, 17.0, -4.0))
	cam_shift = 0.0 if quick else SIDE_SHIFT
	var shift := Vector3(cam_shift, 0.0, 0.0)
	make_cam(CAM_OFFSET + shift, LOOK_OFFSET + shift, 50.0)

	# 얼어붙은 호수: 긴 얼음 띠. 눈밭은 그 뒤(먼 호숫가)에만 깐다
	var pm := PlaneMesh.new()
	pm.size = Vector2(600.0, 27.0)
	ice = add_mesh(self, pm, Vector3(0.0, 0.0, -1.5), ice_material(Color(0.42, 0.64, 0.84)))
	ground.position = Vector3(0.0, 0.0, -615.0)

	# 첫 발판들과 산타
	_add_plat(0.0, 4.5, false)
	while plats.size() < AHEAD + 1:
		_next_plat(false)
	player = santa(self, Vector3(0.0, TOP_Y, 0.0), SANTA_ROT, SANTA_S)

	# 예상 착지 고리(처음 몇 번만): 상자 위면 금빛, 물 위면 빨강
	guide_ok = mat(GOLD, 2.5)
	guide_bad = mat(Color(1.0, 0.25, 0.2), 2.0)
	guide = ring(self, 0.62, Vector3.ZERO, guide_ok, 0.1)
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guide.visible = false

	# 산타 옆에 서는 힘 막대(아래에서 위로 찬다)
	gauge = Node3D.new()
	add_child(gauge)
	gauge_mat = _flat(Color(0.3, 1.0, 0.4))
	var frame := box(gauge, Vector3(0.76, GAUGE_H + 0.4, 0.02), Vector3(0.0, 0.0, -0.06), _flat(Color(1, 1, 1)))
	var back := box(gauge, Vector3(0.6, GAUGE_H + 0.24, 0.02), Vector3(0.0, 0.0, -0.03), _flat(Color(0.05, 0.08, 0.22)))
	gauge_fill = box(gauge, Vector3(0.4, GAUGE_H, 0.02), Vector3.ZERO, gauge_mat)
	for m: MeshInstance3D in [frame, back, gauge_fill]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gauge.visible = false
	_grow_scenery()


func _begin() -> void:
	hint("Space 를 꾹 눌렀다 떼면 점프!   고리가 금빛일 때 떼면 안전해요", 7.0)


## 빛과 그림자를 타지 않는 단색 재질(화면 표시용).
func _flat(color: Color) -> StandardMaterial3D:
	var m := mat(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _stop(tw: Tween) -> void:
	if tw and tw.is_valid():
		tw.kill()


# ---------------------------------------------------------------- 발판

func _top(p: Dictionary) -> float:
	var n: Node3D = p["node"]
	return n.position.y + n.scale.y * TOP_Y * 0.5


func _add_plat(x: float, w: float, pop: bool) -> void:
	var color: Color = GIFT_COLORS[made % GIFT_COLORS.size()]
	# 노란 상자에는 빨간 리본, 나머지는 금색 리본
	var ribbon := Color(0.9, 0.15, 0.2) if made % GIFT_COLORS.size() == 3 else Color(1.0, 0.86, 0.3)
	var n := gift(self, Vector3(w, TOP_Y, DEPTH), Vector3(x, TOP_Y * 0.5, 0.0), color, ribbon)
	made += 1
	if pop:
		# 새 발판은 뿅 하고 솟아난다
		n.scale = Vector3(0.01, 0.01, 0.01)
		var tw := create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	plats.append({"node": n, "x": x, "w": w})


## 맨 끝 발판 뒤에 하나를 더 놓는다.
## 30개까지는 발판이 좁아지고 간격의 폭이 커지며, 그 뒤로는 넓은 발판과 짧은 간격이 점점 사라진다.
func _next_plat(pop: bool) -> void:
	var last: Dictionary = plats[plats.size() - 1]
	var lx: float = last["x"]
	var lw: float = last["w"]
	var d := clampf(float(made) / 30.0, 0.0, 1.0)
	var d2 := clampf(float(made - 30) / 40.0, 0.0, 1.0)
	var w := randf_range(lerpf(3.6, 2.2, d), lerpf(4.5, 3.4, d) - 0.8 * d2)
	var gap := randf_range(2.0 + 1.5 * d2, lerpf(4.0, 7.0, d))
	_add_plat(lx + lw * 0.5 + gap + w * 0.5, w, pop)


# ---------------------------------------------------------------- 진행

func _tick(delta: float) -> void:
	var down := bot_hold if auto else (Input.is_physical_key_pressed(KEY_SPACE) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	# 일시정지에서 돌아왔을 때: 계속 누르고 있었으면 이어서 모으고,
	# 아니면 모으던 힘을 버리고 손을 한 번 뗀 뒤부터 다시 받는다
	var frame := Engine.get_process_frames()
	if last_frame >= 0 and frame - last_frame > 1 and not (st == St.CHARGE and down):
		armed = false
		if st == St.CHARGE:
			_cancel_charge()
	last_frame = frame
	# 제목 화면에서 시작하느라 누른 키는 한 번 떼기 전까지 세지 않는다
	if not down:
		armed = true
	var hold := down and armed
	# 누르고 있으면 모으고, 떼면 뛴다. 공중에서 미리 눌러 두면 내리자마자 모으기 시작한다
	if st == St.IDLE and hold:
		_start_charge()
	elif st == St.CHARGE and not hold:
		_jump()

	match st:
		St.IDLE:
			player.position = Vector3(sx, _top(plats[cur]), 0.0)
		St.CHARGE:
			_charge(delta)
		St.AIR:
			air_t += delta
			var k := minf(air_t / AIR_TIME, 1.0)
			sx = air_from + air_dist * k
			player.position = Vector3(sx, TOP_Y + 4.0 * air_h * k * (1.0 - k), 0.0)
			if k >= 1.0:
				_land()
		St.FALL:
			# 포물선을 그대로 이어 얼음까지 떨어진다(옆 상자에 가려지지 않게 틈 안쪽으로 밀리면서)
			air_t += delta
			var k := air_t / AIR_TIME
			sx = move_toward(sx, clampf(air_from + air_dist * k, fall_lo, fall_hi), delta * 16.0)
			var y := TOP_Y + 4.0 * air_h * k * (1.0 - k)
			player.position = Vector3(sx, maxf(y, 0.2), 0.0)
			if y <= 0.2:
				_splash()
		St.SINK:
			sink_t -= delta
			if sink_t <= 0.0:
				finish(["건넌 발판  %d개" % crossed, "정중앙  %d번" % centers, "최대 연속 정중앙  x%d" % best_streak],
					"풍덩! 얼음물에 빠졌어요")
				return

	set_hud("점수 %d" % score, "발판 %d" % crossed, ("정중앙 x%d" % streak) if streak >= 2 else "")
	lbl_right.add_theme_color_override("font_color", GOLD)


func _start_charge() -> void:
	st = St.CHARGE
	power = 0.0
	tick_step = 0
	_stop(squash_tw)
	_stop(dip_tw)
	_stop(press_tw)
	gauge.visible = true


func _cancel_charge() -> void:
	st = St.IDLE
	power = 0.0
	gauge.visible = false
	guide.visible = false
	_unpress()
	player.scale = Vector3(SANTA_S, SANTA_S, SANTA_S)


## 눌려 있던 발판이 튕기듯 제 모양으로 돌아온다.
func _unpress() -> void:
	var n: Node3D = plats[cur]["node"]
	press_tw = create_tween().set_parallel(true)
	press_tw.tween_property(n, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	press_tw.tween_property(n, "position:y", TOP_Y * 0.5, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _charge(delta: float) -> void:
	power = minf(power + delta / CHARGE_TIME, 1.0)
	var p: Dictionary = plats[cur]
	var n: Node3D = p["node"]
	# 산타가 움츠러들고 발판도 살짝 눌린다
	var sy := 1.0 - 0.07 * power
	n.scale = Vector3(1.0, sy, 1.0)
	n.position.y = TOP_Y * 0.5 * sy
	var wide := SANTA_S * (1.0 + 0.16 * power)
	player.scale = Vector3(wide, SANTA_S * (1.0 - 0.32 * power), wide)
	# 힘이 가득 차면 부들부들 떤다
	var full := power >= 1.0
	var jitter := sin(clock * 60.0) * 0.03 if full else 0.0
	var top := _top(p)
	player.position = Vector3(sx + jitter, top, 0.0)

	# 힘이 찰수록 높아지는 '똑똑' 소리, 가득 차면 한 번 더 크게
	var step := int(power * 10.0)
	if step > tick_step:
		tick_step = step
		sfx("tap", 0.8 + 0.1 * step, -7.0)
		if step >= 10:
			sfx("power", 1.0, -4.0)

	# 힘 막대: 초록 → 노랑 → 빨강. 화면에서 똑바로 서 보이게 카메라와 나란히 세운다
	gauge.basis = cam.basis
	gauge.position = Vector3(sx - 1.75 + jitter, top + 0.3 + (GAUGE_H + 0.4) * 0.5, 0.5)
	gauge_fill.scale.y = maxf(power, 0.02)
	gauge_fill.position.y = -GAUGE_H * 0.5 * (1.0 - power)
	var c := Color.from_hsv(lerpf(0.33, 0.0, power), 0.85, 1.0)
	gauge_mat.albedo_color = Color(1, 1, 1) if full and sin(clock * 30.0) > 0.0 else c

	# 처음 몇 번은 내릴 자리를 고리로 보여 준다
	guide.visible = jumps < GUIDE_JUMPS
	if guide.visible:
		var gx := sx + lerpf(MIN_DIST, MAX_DIST, power)
		var spot := 0   # 0 물 위 · 1 상자 위 · 2 다음 상자들의 정중앙
		for i in plats.size():
			var qx: float = plats[i]["x"]
			var qw: float = plats[i]["w"]
			var dx := absf(gx - qx)
			if dx <= qw * 0.5 + EDGE_TOL:
				spot = 2 if (dx <= CENTER_TOL and i != cur) else 1
		guide.position = Vector3(gx, 0.12 if spot == 0 else TOP_Y + 0.14, 0.0)
		guide.material_override = guide_bad if spot == 0 else guide_ok
		# 정중앙에서는 고리가 커진다
		var gs := (1.4 if spot == 2 else 1.0) + 0.12 * sin(clock * 10.0)
		guide.scale = Vector3(gs, 1.0, gs)


func _jump() -> void:
	st = St.AIR
	jumps += 1
	air_t = 0.0
	air_from = sx
	air_dist = lerpf(MIN_DIST, MAX_DIST, power)
	air_h = 1.5 + 2.4 * power
	gauge.visible = false
	guide.visible = false
	_unpress()
	player.scale = Vector3(SANTA_S * 0.92, SANTA_S * 1.12, SANTA_S * 0.92)
	play_anim(player, "Jump", "Idle", 1.4)
	sfx("jump", 0.9 + 0.35 * power)
	burst(Vector3(sx, TOP_Y + 0.1, 0.0), Color(1, 1, 1), 8, 2.5)
	power = 0.0
	if jumps == 2:
		hint("고리가 커지는 곳이 정중앙!   정중앙에 내리면 점수가 훨씬 커요", 6.0)
	elif jumps == GUIDE_JUMPS:
		hint("이제 고리 없이!   눈대중으로 힘을 맞춰 보세요", 5.0)


func _land() -> void:
	var hit := -1
	for i in plats.size():
		var qx: float = plats[i]["x"]
		var qw: float = plats[i]["w"]
		if absf(sx - qx) <= qw * 0.5 + EDGE_TOL:
			hit = i
			break
	if hit < 0:
		_start_fall()
		return

	var p: Dictionary = plats[hit]
	var n: Node3D = p["node"]
	var px: float = p["x"]
	var pw: float = p["w"]
	var off := absf(sx - px)
	# 가장자리에 걸쳤으면 발이 상자 위에 오도록 살짝 당겨 준다
	sx = clampf(sx, px - pw * 0.5 + 0.35, px + pw * 0.5 - 0.35)
	st = St.IDLE
	player.position = Vector3(sx, TOP_Y, 0.0)
	play_anim(player, "Idle")
	# 발판이 출렁하고, 산타는 납작해졌다 펴진다
	_stop(press_tw)
	dip_tw = create_tween()
	dip_tw.tween_property(n, "position:y", TOP_Y * 0.5 - 0.2, 0.07)
	dip_tw.tween_property(n, "position:y", TOP_Y * 0.5, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	player.scale = Vector3(SANTA_S * 1.25, SANTA_S * 0.76, SANTA_S * 1.25)
	squash_tw = create_tween()
	squash_tw.tween_property(player, "scale", Vector3(SANTA_S, SANTA_S, SANTA_S), 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if hit == cur:
		# 제자리 착지: 점수 없음
		sfx("thud", 1.2, -6.0)
		return

	var skipped := hit - cur - 1
	var before := crossed
	crossed += hit - cur
	cur = hit
	var at := Vector3(sx, TOP_Y + 4.2, 0.0)
	if off <= CENTER_TOL:
		streak += 1
		centers += 1
		best_streak = maxi(best_streak, streak)
		add_score(3 + 2 * (streak - 1) + skipped, at, GOLD)
		banner("정중앙!" if streak == 1 else "정중앙 x%d!" % streak, GOLD, 0.9)
		sfx("coin", 1.0 + 0.07 * mini(streak - 1, 10))
		burst(Vector3(sx, TOP_Y + 0.2, 0.0), GOLD, 28, 6.0)
		_shine(Vector3(px, TOP_Y + 0.6, 0.0))
	else:
		streak = 0
		add_score(1 + skipped, at)
		sfx("thud")
		burst(Vector3(sx, TOP_Y + 0.15, 0.0), Color(1, 1, 1), 12, 3.5)
	shake(0.12)
	if int(crossed / 10) > int(before / 10):
		banner("발판 %d개 돌파!" % (int(crossed / 10) * 10), ICE, 1.4)
		sfx("jingle")

	# 앞쪽 발판을 채우고 지나온 발판은 치운다(바로 뒤 하나만 남긴다)
	while plats.size() - 1 - cur < AHEAD:
		_next_plat(true)
	while cur > 1:
		var old: Node3D = plats[0]["node"]
		plats.remove_at(0)
		cur -= 1
		var tw := create_tween()
		tw.tween_property(old, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
		tw.tween_callback(old.queue_free)


## 정중앙 착지 때 발판 위로 번지는 빛.
func _shine(at: Vector3) -> void:
	var g := glow(self, at, 3.0, Color(1.0, 0.85, 0.3, 0.9))
	var m := g.material_override as StandardMaterial3D
	var tw := create_tween()
	tw.tween_property(g, "scale", Vector3(3.2, 3.2, 3.2), 0.45)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(g.queue_free)


func _start_fall() -> void:
	st = St.FALL
	# 떨어질 틈의 안쪽 범위를 구해 둔다. 카메라가 오른쪽 앞에 있어서
	# 오른쪽 상자에 바짝 붙으면 가려지므로 그쪽은 더 넉넉히 띄운다
	var lo := -INF
	var hi := INF
	for q in plats:
		var qx: float = q["x"]
		var qw: float = q["w"]
		if qx < sx:
			lo = maxf(lo, qx + qw * 0.5)
		else:
			hi = minf(hi, qx - qw * 0.5)
	fall_lo = lo + NEAR_LEFT
	fall_hi = hi - NEAR_RIGHT
	if fall_lo > fall_hi:
		# 틈이 좁으면 한가운데로
		fall_lo = (lo + hi) * 0.5
		fall_hi = fall_lo


func _splash() -> void:
	st = St.SINK
	sink_t = 1.3
	sink_clock = 0.0
	play_anim(player, "Idle")
	sfx("crack")
	sfx("drop", 0.7)
	shake(0.55)
	flash(Color(0.6, 0.85, 1.0), 0.3)
	burst(Vector3(sx, 0.4, 0.0), Color(0.55, 0.82, 1.0), 60, 10.0)
	burst(Vector3(sx, 0.4, 0.0), Color(1, 1, 1), 30, 7.0)
	# 깨진 얼음 구멍과 그 둘레로 튀어나온 얼음 조각
	cylinder(self, 1.5, 0.04, Vector3(sx, 0.03, 0.0), mat(Color(0.03, 0.13, 0.3), 0.0, 0.1))
	var shard_mat := mat(Color(0.82, 0.94, 1.0), 0.3, 0.2)
	ring(self, 1.5, Vector3(sx, 0.05, 0.0), shard_mat, 0.1)
	for i in 8:
		var ang := i * TAU / 8.0 + randf_range(-0.2, 0.2)
		var r := randf_range(1.6, 2.1)
		var s := box(self, Vector3(randf_range(0.5, 0.9), 0.14, randf_range(0.3, 0.5)),
			Vector3(sx + cos(ang) * r, 0.12, sin(ang) * r), shard_mat)
		s.rotation = Vector3(randf_range(-0.5, 0.5), ang, randf_range(-0.4, 0.4))


# ---------------------------------------------------------------- 배경과 카메라

func _idle(delta: float) -> void:
	focus_x = lerpf(focus_x, sx, minf(delta * 6.0, 1.0))
	cam_shift = lerpf(cam_shift, 0.0 if phase == Phase.PLAYING else SIDE_SHIFT, minf(delta * 3.0, 1.0))
	var base := Vector3(focus_x + cam_shift, 0.0, 0.0)
	cam.position = base + CAM_OFFSET
	cam.look_at(base + LOOK_OFFSET, Vector3.UP)
	ice.position.x = focus_x
	ground.position.x = focus_x
	snow.position.x = base.x + LOOK_OFFSET.x
	_grow_scenery()

	if st == St.SINK:
		# 풍덩 가라앉았다가 머리만 내밀고 덜덜 떤다
		sink_clock += delta
		var depth := -3.3
		if sink_clock > 0.4:
			depth = -HEAD_DEPTH + sin(clock * 3.2) * 0.07
			if not surfaced:
				surfaced = true
				popup(Vector3(sx, 3.2, 0.0), "앗, 차가워!", ICE, 64)
		player.position.y = lerpf(player.position.y, depth, minf(delta * 8.0, 1.0))
		player.rotation.z = sin(clock * 22.0) * 0.05


## 카메라 앞쪽으로 먼 호숫가 풍경을 이어 붙이고, 지나간 것은 치운다.
func _grow_scenery() -> void:
	var view_x := focus_x + cam_shift
	while scenery_x < view_x + 85.0:
		var x := scenery_x
		scenery_x += 8.0
		# 호숫가 가장자리의 눈과 둔덕
		scenery.append(model(self, "snow-flat", Vector3(x + randf_range(-1.0, 1.0), 0.0, -15.4),
			randf_range(-12.0, 12.0), 5.0))
		var hill := sphere(self, randf_range(5.0, 9.0),
			Vector3(x + randf_range(-3.0, 3.0), -0.5, randf_range(-29.0, -21.0)), snow_material())
		hill.scale = Vector3(1.4, randf_range(0.2, 0.32), 1.0)
		scenery.append(hill)
		for i in 3:
			scenery.append(tree(self, Vector3(x + randf_range(-4.0, 4.0), 0.0, randf_range(-62.0, -19.0)),
				randf_range(1.0, 1.8)))
		# 가끔 오두막, 구경하는 눈사람, 바위, 사탕 지팡이
		var roll := randf()
		if roll < 0.16:
			scenery.append(house(self, Vector3(x, 0.0, -24.0), false, false))
		elif roll < 0.36:
			scenery.append(model(self, "snowman-hat" if randf() < 0.5 else "snowman",
				Vector3(x, 0.0, -17.0), randf_range(-25.0, 25.0), 2.8))
		elif roll < 0.48:
			scenery.append(model(self, "rocks-small", Vector3(x, 0.0, -17.5), randf() * 360.0, 1.6))
		elif roll < 0.6:
			scenery.append(model(self, "candy-cane-red", Vector3(x, 0.0, -16.5), randf_range(-20.0, 20.0), 5.5))
		# 얼음 위에 군데군데 쌓인 눈
		if randf() < 0.55:
			scenery.append(model(self, "snow-flat", Vector3(x + randf_range(-3.0, 3.0), 0.0, randf_range(-12.5, -5.0)),
				randf() * 360.0, randf_range(1.4, 2.6)))
	for i in range(scenery.size() - 1, -1, -1):
		if scenery[i].position.x < view_x - 75.0:
			scenery[i].queue_free()
			scenery.remove_at(i)


# ---------------------------------------------------------------- 자동 플레이

func _auto_play(delta: float) -> void:
	# 다음 발판 가운데까지 필요한 힘을 어림해 그만큼 모았다가 뗀다.
	# 어림은 조금씩 틀리고(±8%쯤), 갈수록 지쳐서 더 크게 틀린다
	if st == St.IDLE:
		bot_wait -= delta
		if bot_wait <= 0.0:
			var nx: float = plats[cur + 1]["x"]
			var want := (nx - sx) * (1.0 + randfn(0.0, 0.07 + 0.0015 * crossed))
			bot_power = clampf((want - MIN_DIST) / (MAX_DIST - MIN_DIST), 0.0, 1.0)
			bot_hold = true
	elif st == St.CHARGE and power >= bot_power:
		bot_hold = false
		bot_wait = randf_range(0.25, 0.5)
