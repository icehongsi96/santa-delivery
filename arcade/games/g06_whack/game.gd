extends "res://common/game.gd"
## 06 눈사람 잡기
## 눈 구덩이 9개(3 × 3)에서 불쑥 올라오는 눈사람을 사탕 지팡이로 톡톡 때린다.
## 산타는 때리면 안 된다. 45초 동안 최대한 많이 잡는다.

const COLS_X := [-7.2, 0.0, 7.2]
const ROWS_Z := [-4.75, 0.0, 4.75]
# 구덩이 번호 0~8 = 먼 줄 Q W E / 가운데 줄 A S D / 가까운 줄 Z X C
const KEYS := [KEY_Q, KEY_W, KEY_E, KEY_A, KEY_S, KEY_D, KEY_Z, KEY_X, KEY_C]
const KEY_NAMES := ["Q", "W", "E", "A", "S", "D", "Z", "X", "C"]
const GAME_TIME := 45.0
const RISE := 0.2          # 솟아오르는 데 걸리는 시간
const SINK := 0.22         # 내려가는 데 걸리는 시간
const PEEK := 0.55         # 다 올라와서도 발치는 이만큼 구덩이에 잠겨 있다
const FEVER := 10          # 이 콤보부터 점수 2배
const HOLE_R := 1.5
const KEY_OFF := Vector3(2.0, 0.0, 1.8)     # 구덩이 앞 모퉁이에 놓는 글쇠의 자리(x 는 열에 따라 좌우가 바뀐다)
const KEY_TOP := Color(0.2, 0.29, 0.62)
const KEY_INK := Color(0.16, 0.1, 0.02)
const HAMMER_TILT := -25.0                  # 망치가 휘둘리는 면을 카메라 쪽으로 눕힌 각도
# 구덩이 상태
enum { H_IDLE, H_RISING, H_UP, H_SINKING, H_GONE }

# {pos, state, who, actor, t, stay, height, cool, gone, bot_at, key, key_y, plate, letter, lit}
var holes: Array[Dictionary] = []
var hammer: Node3D
var hammer_tw: Tween
var fever_light: OmniLight3D
var lives := 3
var combo := 0
var best_combo := 0
var caught := 0
var whacks := 0
var spawn_t := 0.7
var last_tick := 11
var attract_t := 0.4
# 자동 플레이가 '이 칸을 친다'고 정한 번호들 (실제 입력과 똑같이 _whack 으로 들어간다)
var bot_queue: Array[int] = []


func _setup() -> void:
	how = "Q  W  E\nA  S  D\nZ  X  C\n\n구덩이와 같은 자리의 키를 눌러 눈사람을 톡! (마우스 클릭도 돼요)\n눈사람 +10  ·  모자 눈사람 +20  ·  콤보 10부터 점수 2배\n산타는 때리면 안 돼요. 목숨이 줄어요!\n45초 동안 최대한 많이 잡으세요"
	make_world("dusk", {"shadow_dist": 80.0})
	# 노을빛은 그대로 두고 해만 조금 높여서, 그림자가 옆 구덩이를 덮지 않게 한다
	sun.rotation_degrees = Vector3(-46.0, -38.0, 0.0)
	make_ground()
	make_snow(420, Vector3(24.0, 1.0, 18.0), Vector3(0.0, 12.0, -3.0))
	make_cam(Vector3(0.0, 17.2, 13.6), Vector3(0.0, 0.0, -0.9), 42.0)

	# 구덩이 9개: 눈 테두리 + 어두운 구멍 + 앞 모퉁이의 글쇠
	var hole_mat := mat(Color(0.05, 0.06, 0.14), 0.0, 1.0)
	var rim_mat := snow_material(Color(0.97, 0.98, 1.0))
	for r in 3:
		for c in 3:
			var i := r * 3 + c
			var pos := Vector3(float(COLS_X[c]), 0.0, float(ROWS_Z[r]))
			var rim := ring(self, HOLE_R + 0.36, pos + Vector3(0.0, 0.04, 0.0), rim_mat, 0.42)
			rim.scale = Vector3(1.0, 0.95, 1.0)
			cylinder(self, HOLE_R + 0.05, 0.06, pos + Vector3(0.0, 0.05, 0.0), hole_mat)
			var h := {"pos": pos, "state": H_IDLE, "who": "", "actor": null, "t": 0.0,
				"stay": 1.0, "height": 3.0, "cool": 0.0, "gone": 0.2, "bot_at": -1.0, "lit": false}
			# 왼쪽 열만 글쇠를 오른쪽 앞에 둔다: 왼쪽 앞에 두면 앞줄 눈사람 머리에 가려진다
			var side := 1.0 if c == 0 else -1.0
			_make_key(h, str(KEY_NAMES[i]), pos + Vector3(KEY_OFF.x * side, 0.0, KEY_OFF.z))
			holes.append(h)

	# 사탕 지팡이 망치: 손잡이 끝이 원점, 굽은 머리는 -X 쪽.
	# 구덩이 오른쪽에서 왼쪽으로 내려치면 굽은 머리가 아래를 향한다
	hammer = Node3D.new()
	add_child(hammer)
	model(hammer, "candy-cane-red", Vector3.ZERO, 0.0, 9.0)
	hammer.visible = false
	fever_light = omni(self, Vector3(0.0, 8.0, 0.0), GOLD, 0.0, 30.0)

	# 배경: 양옆 오두막, 뒤쪽과 옆의 숲, 소품
	for sgn: float in [-1.0, 1.0]:
		var hs := house(self, Vector3(sgn * 15.2, 0.0, -3.0))
		hs.rotation.y = -sgn * PI * 0.5
		model(self, "lantern", Vector3(sgn * 11.2, 0.0, -9.6), 0.0, 2.2)
		glow(self, Vector3(sgn * 11.2, 3.2, -9.6), 2.8, Color(1.0, 0.7, 0.35, 0.6))
		omni(self, Vector3(sgn * 11.2, 3.4, -9.6), Color(1.0, 0.72, 0.4), 2.2, 9.0)
		model(self, str(PRESENTS[0 if sgn < 0.0 else 3]), Vector3(sgn * 11.2, 0.0, 5.6), 30.0 * sgn, 2.8)
		model(self, str(PRESENTS[1 if sgn < 0.0 else 4]), Vector3(sgn * 11.9, 0.0, 7.6), -20.0 * sgn, 2.4)
	for i in 34:
		tree(self, Vector3(randf_range(-30.0, 30.0), 0.0, randf_range(-30.0, -12.5)), randf_range(0.6, 1.1))
	for i in 16:
		var sgn := -1.0 if i % 2 == 0 else 1.0
		tree(self, Vector3(sgn * randf_range(20.5, 30.0), 0.0, randf_range(-12.0, 9.0)), randf_range(0.7, 1.2))


## 구덩이 앞의 글쇠(키 모양 단추). 누가 올라오면 금빛으로 켜진다.
func _make_key(h: Dictionary, letter: String, at: Vector3) -> void:
	var key := Node3D.new()
	key.position = at + Vector3(0.0, 0.3, 0.0)
	key.rotation.x = deg_to_rad(24.0)      # 카메라 쪽으로 살짝 기울인다
	add_child(key)
	box(key, Vector3(1.6, 0.6, 1.6), Vector3.ZERO, shared_mat(Color(0.07, 0.1, 0.27), 0.0, 0.5))
	var plate_mat := mat(KEY_TOP, 0.0, 0.45)
	box(key, Vector3(1.32, 0.14, 1.32), Vector3(0.0, 0.32, 0.0), plate_mat)
	var l := label3d(key, letter, Vector3(0.0, 0.41, 0.03), 62, WHITE)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation.x = -PI * 0.5
	l.outline_size = 6
	h["key"] = key
	h["key_y"] = key.position.y
	h["plate"] = plate_mat
	h["letter"] = l


func _begin() -> void:
	# 제목 화면에서 구경시켜 주던 눈사람들을 치우고 시작한다
	for h in holes:
		_clear(h)


func _tick(delta: float) -> void:
	var level := clampf(t / 38.0, 0.0, 1.0)
	var left := GAME_TIME - t

	for i in bot_queue:
		_whack(i)
		if phase != Phase.PLAYING:
			return
	bot_queue.clear()

	if left <= 0.0:
		_end("시간 끝!")
		return
	var sec := int(ceil(left))
	if sec <= 10 and sec != last_tick:
		last_tick = sec
		sfx("tick")
		if sec == 10:
			banner("마지막 10초!", GOLD, 1.2)

	# 갈수록 자주, 짧게 올라온다
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = lerpf(0.9, 0.35, level) * randf_range(0.85, 1.15)
		_pop(level, (0.12 + 0.06 * level) if t > 4.0 else 0.0)

	var fever := combo >= FEVER
	var right := hearts(lives, 3)
	if combo > 1:
		right += "   콤보 x%d" % combo
	set_hud(("점수 %d   피버 x2" if fever else "점수 %d") % score, "%d" % sec, right)
	lbl_left.add_theme_color_override("font_color", GOLD if fever else WHITE)
	lbl_center.add_theme_color_override("font_color", RED if left <= 10.0 else WHITE)
	lbl_right.add_theme_color_override("font_color", RED)
	fever_light.light_energy = lerpf(fever_light.light_energy, 3.0 if fever else 0.0, minf(delta * 6.0, 1.0))


func _idle(delta: float) -> void:
	# 제목 화면에서는 점수 없이 눈사람이 올라왔다 내려가는 모습만 보여 준다
	if phase == Phase.TITLE:
		attract_t -= delta
		if attract_t <= 0.0:
			attract_t = randf_range(0.5, 0.9)
			_pop(0.3, 0.15)
	_update_holes(delta)


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var i := KEYS.find(event.physical_keycode)
		if i >= 0:
			_whack(i)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _hole_at(event.position)
		if i >= 0:
			_whack(i)


## 화면의 한 점(마우스)이 가리키는 구덩이 번호. 아무 데도 아니면 -1.
func _hole_at(screen_pos: Vector2) -> int:
	# 올라와 있는 눈사람·산타의 몸을 눌렀으면 그 칸. 앞줄이 뒷줄을 가리므로 앞줄부터 본다
	for i in range(holes.size() - 1, -1, -1):
		var h: Dictionary = holes[i]
		if not _hittable(h):
			continue
		var actor: Node3D = h["actor"]
		var pos: Vector3 = h["pos"]
		var top := maxf(actor.position.y + float(h["height"]), 0.4)
		var a := cam.unproject_position(pos + Vector3(0.0, 0.3, 0.0))
		var b := cam.unproject_position(pos + Vector3(0.0, top, 0.0))
		var half_w := absf(cam.unproject_position(pos + Vector3(1.5, 0.3, 0.0)).x - a.x)
		if Geometry2D.get_closest_point_to_segment(screen_pos, a, b).distance_to(screen_pos) <= half_w:
			return i
	# 아니면 가장 가까운 구덩이
	var best := -1
	var best_d := 1.25
	for i in holes.size():
		var pos: Vector3 = holes[i]["pos"]
		var c := cam.unproject_position(pos)
		var r_px := absf(cam.unproject_position(pos + Vector3(HOLE_R + 0.8, 0.0, 0.0)).x - c.x)
		var d := c.distance_to(screen_pos) / maxf(r_px, 1.0)
		if d < best_d:
			best_d = d
			best = i
	return best


# ---------------------------------------------------------------- 올라오고 내려가기

## 빈 구덩이 하나에서 누군가 올라온다. santa_p: 산타일 확률.
func _pop(level: float, santa_p: float) -> void:
	var free_ids: Array[int] = []
	var active := 0
	var santas := 0
	for i in holes.size():
		var hd: Dictionary = holes[i]
		if int(hd["state"]) != H_IDLE:
			active += 1
			if str(hd["who"]) == "santa":
				santas += 1
		elif float(hd["cool"]) <= 0.0:
			free_ids.append(i)
	var max_active := 2 if t < 8.0 else 3
	if free_ids.is_empty() or active >= max_active:
		return
	var h: Dictionary = holes[free_ids[randi() % free_ids.size()]]
	var pos: Vector3 = h["pos"]

	var roll := randf()
	var who := "snowman"
	if roll < santa_p and santas == 0:
		who = "santa"
	elif roll < santa_p + 0.22 + 0.15 * level:
		who = "hat"
	var actor := Node3D.new()
	add_child(actor)
	var body: Node3D
	var height := 4.15
	var stay := lerpf(1.4, 0.7, level)
	if who == "snowman":
		body = model(actor, "snowman", Vector3.ZERO, 0.0, 3.9)
	elif who == "hat":
		# 모자 눈사람은 몸집이 작고, 더 빨리 숨는다
		body = model(actor, "snowman-hat", Vector3.ZERO, 0.0, 3.05)
		stay *= 0.75
	else:
		body = santa(actor, Vector3.ZERO, 0.0, 1.65)
		height = 3.95
		stay = lerpf(1.3, 0.9, level)
	body.rotation.x = deg_to_rad(-7.0)     # 얼굴이 카메라를 보도록 살짝 젖힌다
	actor.position = pos + Vector3(0.0, -height - 0.3, 0.0)
	h["state"] = H_RISING
	h["who"] = who
	h["actor"] = actor
	h["t"] = 0.0
	h["stay"] = stay
	h["height"] = height
	h["bot_at"] = -1.0
	_light_key(h, true)
	if phase == Phase.PLAYING:
		sfx("whoosh", randf_range(1.3, 1.6), -14.0)


func _update_holes(delta: float) -> void:
	for i in holes.size():
		var h: Dictionary = holes[i]
		var state: int = h["state"]
		# 눌렸던 글쇠가 제자리로 올라온다
		var key: Node3D = h["key"]
		key.position.y = move_toward(key.position.y, float(h["key_y"]), delta * 1.6)
		if state == H_IDLE:
			h["cool"] = maxf(float(h["cool"]) - delta, 0.0)
			continue
		var actor: Node3D = h["actor"]
		var hidden_y: float = -float(h["height"]) - 0.3
		var ht: float = float(h["t"]) + delta
		h["t"] = ht
		if state == H_RISING:
			# 빠르게 솟았다가 살짝 넘치고 제자리로
			var k := minf(ht / RISE, 1.0)
			actor.position.y = lerpf(hidden_y, -PEEK, 1.0 - (1.0 - k) * (1.0 - k)) + sin(k * PI) * 0.35
			if k >= 1.0:
				h["state"] = H_UP
				h["t"] = 0.0
		elif state == H_UP:
			# 머무는 동안 까딱까딱
			actor.rotation.z = sin(clock * 9.0 + i) * 0.07
			actor.position.y = -PEEK + absf(sin(clock * 7.0 + i)) * 0.14
			if ht >= float(h["stay"]):
				h["state"] = H_SINKING
				h["t"] = 0.0
		elif state == H_SINKING:
			var k := minf(ht / SINK, 1.0)
			actor.position.y = lerpf(-PEEK, hidden_y, k * k)
			if k >= 1.0:
				if phase == Phase.PLAYING and str(h["who"]) == "santa":
					# 산타를 그냥 보내 주면 작은 덤
					add_score(5)
					_hole_text(i, "+5", GREEN, 52)
				_clear(h)
		elif ht >= float(h["gone"]):
			_clear(h)


func _clear(h: Dictionary) -> void:
	var actor: Node3D = h["actor"]
	if actor and is_instance_valid(actor):
		actor.queue_free()
	h["actor"] = null
	h["who"] = ""
	h["state"] = H_IDLE
	h["cool"] = 0.3
	h["bot_at"] = -1.0
	_light_key(h, false)


## 글쇠 불을 켜고 끈다.
func _light_key(h: Dictionary, on: bool) -> void:
	if bool(h["lit"]) == on:
		return
	h["lit"] = on
	var plate: StandardMaterial3D = h["plate"]
	var letter: Label3D = h["letter"]
	plate.albedo_color = GOLD if on else KEY_TOP
	plate.emission_enabled = on
	plate.emission = GOLD
	plate.emission_energy_multiplier = 0.9
	letter.modulate = KEY_INK if on else WHITE
	letter.outline_modulate = Color(1.0, 0.95, 0.7, 0.0) if on else Color(0.0, 0.0, 0.0, 1.0)


## 지금 때리면 맞는가: 반쯤 올라온 뒤부터, 거의 다 내려가기 전까지.
func _hittable(h: Dictionary) -> bool:
	var state: int = h["state"]
	var ht: float = h["t"]
	if state == H_UP:
		return true
	if state == H_RISING:
		return ht >= RISE * 0.3
	if state == H_SINKING:
		return ht <= SINK * 0.75
	return false


# ---------------------------------------------------------------- 때리기

## i 번 구덩이를 내려친다. 키·마우스·자동 플레이가 모두 여기로 들어온다.
func _whack(i: int) -> void:
	if phase != Phase.PLAYING or i < 0 or i >= holes.size():
		return
	var h: Dictionary = holes[i]
	var pos: Vector3 = h["pos"]
	var key: Node3D = h["key"]
	key.position.y = float(h["key_y"]) - 0.22
	if int(h["state"]) == H_GONE:
		# 방금 맞힌 칸을 한 번 더 누른 것은 실수로 치지 않는다
		_swing(pos, 0.5)
		return
	whacks += 1
	if not _hittable(h):
		# 헛손질: 콤보가 끊긴다
		_swing(pos, 0.5)
		if combo >= FEVER:
			banner("피버 끝!", ICE, 1.0)
		combo = 0
		sfx("tap", randf_range(0.9, 1.1))
		burst(pos + Vector3(0.0, 0.4, 0.0), WHITE, 8, 3.0)
		return

	var who: String = h["who"]
	var actor: Node3D = h["actor"]
	var height: float = h["height"]
	var top := height - PEEK
	_swing(pos, top, who != "santa")
	h["state"] = H_GONE
	h["t"] = 0.0
	_light_key(h, false)
	if who == "santa":
		h["gone"] = 0.55
		lives -= 1
		combo = 0
		flash()
		shake(0.5)
		sfx("bad")
		banner("산타는 때리면 안 돼요!", RED)
		_hole_text(i, "♥ -1", RED)
		# 어질어질 돌면서 쏙 들어간다
		var tw := create_tween()
		tw.tween_property(actor, "rotation:y", TAU, 0.3)
		tw.tween_property(actor, "position:y", -height - 0.3, 0.2)
		if lives <= 0:
			_end("산타를 너무 많이 때렸어요!")
		return

	h["gone"] = 0.27
	caught += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	var fever := combo >= FEVER
	var pts := (20 if who == "hat" else 10) * (2 if fever else 1)
	add_score(pts)
	_hole_text(i, "+%d" % pts, GOLD if fever else WHITE)
	burst(pos + Vector3(0.0, top * 0.6, 0.0), WHITE, 22, 6.0)
	_spark(pos + Vector3(0.0, top * 0.8, 0.0))
	sfx("pop", 1.0 + 0.04 * mini(combo, 14))
	if who == "hat":
		sfx("coin", 1.0, -8.0)
	shake(0.12)
	if combo == FEVER:
		banner("피버! 점수 2배", GOLD)
		sfx("jingle")
	elif combo > FEVER and combo % 10 == 0:
		banner("%d 콤보!" % combo, GOLD)
		sfx("jingle")
	# 망치에 눌려 납작하게 찌부러졌다가 구덩이 속으로 쏙 빨려 들어간다
	var squash := create_tween()
	squash.tween_interval(0.04)
	squash.tween_property(actor, "scale", Vector3(1.4, 0.07, 1.4), 0.07)
	squash.parallel().tween_property(actor, "position:y", 0.08, 0.07)
	squash.tween_property(actor, "scale", Vector3(0.25, 0.03, 0.25), 0.14).set_ease(Tween.EASE_IN)


## 맞은 자리에서 번쩍 하는 빛.
func _spark(pos: Vector3) -> void:
	var g := glow(self, pos, 3.2, Color(1.0, 0.95, 0.7, 0.95))
	var gm := g.material_override as StandardMaterial3D
	gm.no_depth_test = true
	var tw := create_tween()
	tw.tween_property(g, "scale", Vector3(2.4, 2.4, 2.4), 0.18)
	tw.parallel().tween_property(gm, "albedo_color:a", 0.0, 0.18)
	tw.tween_callback(g.queue_free)


## i 번 구덩이 위로 떠오르는 글자(점수 등).
## 먼 줄은 화면 위쪽의 알림 글자와 겹치지 않게 낮게 띄운다.
func _hole_text(i: int, text: String, color: Color, px := 64) -> void:
	var pos: Vector3 = holes[i]["pos"]
	if i < 3:
		_float_text(pos + Vector3(0.0, 0.9, 0.0), text, color, px, 1.0)
	else:
		_float_text(pos + Vector3(0.0, 2.0, 0.0), text, color, px, 2.2)


## 톡 튀어나와 rise 만큼 떠오르다 사라지는 글자.
## 공용 popup 은 글자만 흐려지고 테두리가 끝까지 남아서, 테두리까지 함께 흐려지게 따로 둔다.
func _float_text(pos: Vector3, text: String, color: Color, px: int, rise: float) -> void:
	var l := label3d(self, text, pos, px, color)
	l.no_depth_test = true
	l.outline_modulate = Color(0.05, 0.04, 0.14)
	l.pixel_size = 0.011
	var tw := create_tween()
	tw.tween_property(l, "pixel_size", 0.02, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", pos.y + rise, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.45)
	tw.tween_callback(l.queue_free)


## 망치를 pos 구덩이 위에서 내려친다. top: 맞는 것의 높이(빈 구덩이는 바닥 근처).
## crush: 맞은 눈사람이 찌부러지는 데 맞춰 바닥까지 눌러 내린다.
func _swing(pos: Vector3, top: float, crush := false) -> void:
	if hammer_tw and hammer_tw.is_valid():
		hammer_tw.kill()
	hammer.visible = true
	hammer.position = Vector3(pos.x + 3.7, top + 0.9, pos.z - 0.2)
	hammer.rotation = Vector3(deg_to_rad(HAMMER_TILT), 0.0, deg_to_rad(28.0))
	hammer_tw = create_tween()
	hammer_tw.tween_property(hammer, "rotation:z", deg_to_rad(94.0), 0.05)
	if crush:
		hammer_tw.tween_property(hammer, "position:y", 1.5, 0.07)
		hammer_tw.tween_interval(0.05)
	else:
		hammer_tw.tween_interval(0.08)
	hammer_tw.tween_property(hammer, "rotation:z", deg_to_rad(28.0), 0.14)
	hammer_tw.tween_callback(hammer.hide)


func _end(headline: String) -> void:
	var acc := int(round(100.0 * caught / whacks)) if whacks > 0 else 0
	finish(["잡은 눈사람  %d" % caught, "최대 콤보  x%d" % best_combo, "명중률  %d%%" % mini(acc, 100)], headline)


# ---------------------------------------------------------------- 자동 플레이

func _auto_play(_delta: float) -> void:
	# 올라온 눈사람을 0.2~0.5초 뒤에 치고, 20번에 한 번쯤은 실수한다
	for i in holes.size():
		var h: Dictionary = holes[i]
		var state: int = h["state"]
		if state == H_IDLE or state == H_GONE:
			continue
		var at: float = h["bot_at"]
		if at < 0.0:
			h["bot_at"] = (t + randf_range(0.2, 0.5)) if str(h["who"]) != "santa" else 9999.0
		elif t >= at:
			h["bot_at"] = 9999.0
			bot_queue.append(_bot_mistake(i) if randf() < 0.05 else i)


## 실수할 칸: 산타가 올라와 있으면 산타, 아니면 빈 구덩이.
func _bot_mistake(i: int) -> int:
	var empty: Array[int] = []
	for k in holes.size():
		var h: Dictionary = holes[k]
		if str(h["who"]) == "santa" and _hittable(h):
			return k
		if int(h["state"]) == H_IDLE:
			empty.append(k)
	if empty.is_empty():
		return i
	return empty[randi() % empty.size()]
