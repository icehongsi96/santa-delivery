extends "res://common/game.gd"
## 01 눈싸움 대작전
## 몰려오는 눈사람을 눈덩이로 맞혀, 울타리(사탕 지팡이 줄)에 닿지 못하게 막는다.

const FIELD_X := 10.0      # 산타가 움직일 수 있는 좌우 범위
const LINE_Z := 5.5        # 눈사람이 여기 닿으면 목숨을 잃는다
const SPAWN_Z := -38.0
const PLAYER_Z := 8.5
const BALL_SPEED := 23.0     # 눈덩이는 포물선으로 약 32칸(z ≈ -24)까지 날아간다

var player: Node3D
var px := 0.0
var pvx := 0.0
var moving := false
var cooldown := 0.0
var lives := 3
var combo := 0
var best_combo := 0
var kills := 0
var shots := 0
var hits := 0
var spawn_t := 0.6
var boss_t := 26.0
var gift_t := 12.0
var triple_t := 0.0
var balls: Array[Dictionary] = []   # {node, vel, hit}
var foes: Array[Dictionary] = []    # {node, body, kind, hp, speed, pts, r, wob}
var gifts: Array[Dictionary] = []   # {node, vx}
var ball_mat: StandardMaterial3D
# 자동 플레이가 대신 누르는 입력
var bot_x := 0.0
var bot_fire := false


func _setup() -> void:
	how = "A / D   좌우 이동\nSpace   눈덩이 던지기 (누르고 있으면 연속)\n\n눈사람이 사탕 울타리에 닿기 전에 맞히세요.\n모자 쓴 눈사람은 두 번, 대왕 눈사람은 여러 번 맞혀야 해요.\n떠다니는 선물을 맞히면 눈덩이가 세 갈래로!"
	make_world("night")
	make_ground()
	make_snow(1100, Vector3(30.0, 1.0, 40.0), Vector3(0.0, 18.0, -14.0))
	make_cam(Vector3(0.0, 9.5, 21.0), Vector3(0.0, 1.0, -8.0), 52.0)
	ball_mat = mat(Color(1, 1, 1), 0.6)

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

	# 제목 화면에서는 안내 상자에 가리지 않게 왼쪽에 서 있다가, 시작하면 가운데로 온다
	px = -8.0
	player = santa(self, Vector3(px, 0.0, PLAYER_Z), 180.0, 1.25)


func _begin() -> void:
	create_tween().tween_property(self, "px", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	hint("눈덩이는 중간쯤까지만 날아가요. 가까이 올 때를 노리세요!", 4.5)


func _tick(delta: float) -> void:
	var level := minf(t / 90.0, 1.0)

	# 산타 이동
	var ax := bot_x if auto else axis_x()
	pvx = lerpf(pvx, ax * 13.0, minf(delta * 12.0, 1.0))
	px = clampf(px + pvx * delta, -FIELD_X, FIELD_X)
	player.position.x = px
	player.rotation.z = lerpf(player.rotation.z, pvx * 0.012, minf(delta * 10.0, 1.0))
	var now_moving := absf(pvx) > 2.0
	if now_moving != moving:
		moving = now_moving
		play_anim(player, "Walk" if moving else "Idle", "", 1.6)

	# 던지기
	cooldown -= delta
	triple_t = maxf(triple_t - delta, 0.0)
	var fire := bot_fire if auto else Input.is_physical_key_pressed(KEY_SPACE)
	if fire and cooldown <= 0.0:
		_throw()

	# 눈사람·선물 등장
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = lerpf(1.25, 0.42, level) * randf_range(0.8, 1.2)
		_spawn("hat" if randf() < 0.18 + 0.25 * level else "plain")
	boss_t -= delta
	if boss_t <= 0.0:
		boss_t = 26.0
		_spawn("boss")
		banner("대왕 눈사람 등장!", ICE)
		sfx("thud")
	gift_t -= delta
	if gift_t <= 0.0:
		gift_t = randf_range(14.0, 20.0)
		_spawn_gift()

	_move_balls(delta)
	_move_foes(delta, level)
	_move_gifts(delta)

	var right := ("콤보 x%d" % combo) if combo > 1 else ""
	if triple_t > 0.0:
		right = "세 갈래 %d초   %s" % [int(ceil(triple_t)), right]
	set_hud("점수 %d" % score, hearts(lives, 3), right.strip_edges())
	lbl_center.add_theme_color_override("font_color", RED)


func _throw() -> void:
	cooldown = 0.26
	var angles := [-0.16, 0.0, 0.16] if triple_t > 0.0 else [0.0]
	for a: float in angles:
		var n := sphere(self, 0.42, Vector3(px, 2.4, PLAYER_Z - 1.0), ball_mat)
		glow(n, Vector3.ZERO, 1.7, Color(0.75, 0.88, 1.0, 0.45))   # 멀리서도 보이게 은은한 빛
		balls.append({"node": n, "vel": Vector3(sin(a) * BALL_SPEED, 4.6, -cos(a) * BALL_SPEED), "hit": false})
	shots += 1
	sfx("tap", randf_range(0.9, 1.15), -4.0)
	# 던지는 몸짓: 앞으로 살짝 숙였다 돌아온다
	var tw := create_tween()
	tw.tween_property(player, "rotation:x", 0.35, 0.06)
	tw.tween_property(player, "rotation:x", 0.0, 0.14)


func _spawn(kind: String) -> void:
	var n := Node3D.new()
	n.position = Vector3(randf_range(-FIELD_X + 1.0, FIELD_X - 1.0), 0.0, SPAWN_Z)
	add_child(n)
	var f := {"node": n, "kind": kind, "wob": randf() * 10.0}
	if kind == "plain":
		f["body"] = model(n, "snowman", Vector3.ZERO, 0.0, 3.0)
		f["hp"] = 1
		f["speed"] = randf_range(3.2, 4.2)
		f["pts"] = 10
		f["r"] = 1.6
	elif kind == "hat":
		f["body"] = model(n, "snowman-hat", Vector3.ZERO, 0.0, 3.1)
		f["hp"] = 2
		f["speed"] = randf_range(2.6, 3.2)
		f["pts"] = 25
		f["r"] = 1.7
	else:
		f["body"] = model(n, "snowman-hat", Vector3.ZERO, 0.0, 6.0)
		f["hp"] = 6
		f["speed"] = 1.8
		f["pts"] = 150
		f["r"] = 3.1
		n.position.x = randf_range(-5.0, 5.0)
	foes.append(f)


func _spawn_gift() -> void:
	var from_left := randf() < 0.5
	var n := Node3D.new()
	n.position = Vector3(-14.0 if from_left else 14.0, 3.2, randf_range(-16.0, -6.0))
	add_child(n)
	model(n, str(PRESENTS[randi() % PRESENTS.size()]), Vector3(0.0, -0.6, 0.0), 0.0, 3.0)
	glow(n, Vector3.ZERO, 5.0, Color(1.0, 0.85, 0.3, 0.55))
	gifts.append({"node": n, "vx": 4.5 if from_left else -4.5})


func _move_balls(delta: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var n: Node3D = b["node"]
		var vel: Vector3 = b["vel"]
		vel.y -= 9.0 * delta
		b["vel"] = vel
		n.position += vel * delta
		var p := n.position
		var gone := false
		for f in foes:
			var fn: Node3D = f["node"]
			var r: float = f["r"]
			if absf(p.x - fn.position.x) < r and absf(p.z - fn.position.z) < r and p.y < r * 2.4:
				_hit(f, p)
				b["hit"] = true
				gone = true
				break
		if not gone:
			for k in range(gifts.size() - 1, -1, -1):
				var gn: Node3D = gifts[k]["node"]
				if p.distance_to(gn.position) < 2.0:
					gn.queue_free()
					gifts.remove_at(k)
					triple_t = 7.0
					hits += 1
					b["hit"] = true
					gone = true
					burst(p, GOLD, 40)
					banner("세 갈래 눈덩이!", GOLD)
					sfx("power")
					break
		if gone or p.y < 0.15 or p.z < SPAWN_Z - 6.0:
			if not b["hit"]:
				combo = 0
			if not gone and p.y < 0.15:
				burst(Vector3(p.x, 0.2, p.z), Color(1, 1, 1), 8, 3.0)
			n.queue_free()
			balls.remove_at(i)


func _hit(f: Dictionary, at: Vector3) -> void:
	var fn: Node3D = f["node"]
	hits += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	f["hp"] = int(f["hp"]) - 1
	burst(at, Color(1, 1, 1), 14, 5.0)
	if int(f["hp"]) > 0:
		sfx("hit", randf_range(0.95, 1.1), -3.0)
		fn.position.z -= 1.0
		if f["kind"] == "hat":
			# 모자가 날아가고 맨 눈사람이 된다
			(f["body"] as Node3D).queue_free()
			f["body"] = model(fn, "snowman", Vector3.ZERO, 0.0, 3.0)
		return
	var bonus := mini(combo, 10) * 2
	var pts: int = int(f["pts"]) + bonus
	kills += 1
	add_score(pts, fn.position + Vector3(0.0, 4.2, 0.0), GOLD if f["kind"] == "boss" else WHITE)
	sfx("pop", 1.0 + 0.03 * mini(combo, 10))
	if combo == 10 or combo == 25 or combo == 50:
		banner("%d 콤보!" % combo, GOLD)
		sfx("jingle")
	if f["kind"] == "boss":
		burst(fn.position + Vector3(0.0, 3.0, 0.0), ICE, 60, 12.0)
		shake(0.4)
	foes.erase(f)
	var tw := create_tween()
	tw.tween_property(fn, "scale", Vector3(1.3, 0.05, 1.3), 0.14)
	tw.tween_callback(fn.queue_free)


func _move_foes(delta: float, level: float) -> void:
	for i in range(foes.size() - 1, -1, -1):
		var f: Dictionary = foes[i]
		var fn: Node3D = f["node"]
		var body: Node3D = f["body"]
		var wob: float = f["wob"]
		fn.position.z += float(f["speed"]) * (1.0 + 0.7 * level) * delta
		if f["kind"] != "boss":
			# 갈수록 좌우로 더 크게 흔들리며 다가온다(멀리서 한 방에 맞히기 어렵게)
			fn.position.x = clampf(fn.position.x + cos(clock * 1.6 + wob) * (0.5 + 1.8 * level) * delta,
				-FIELD_X + 0.5, FIELD_X - 0.5)
		body.position.y = absf(sin(clock * 6.0 + wob)) * 0.4
		body.rotation.z = sin(clock * 6.0 + wob) * 0.1
		if fn.position.z >= LINE_Z - 0.6:
			foes.remove_at(i)
			burst(fn.position + Vector3(0.0, 1.5, 0.0), RED, 30)
			fn.queue_free()
			lives -= 1
			combo = 0
			shake(0.6)
			flash()
			sfx("bad")
			if lives <= 0:
				var acc := int(round(100.0 * hits / shots)) if shots > 0 else 0
				finish(["쓰러뜨린 눈사람  %d" % kills, "최대 콤보  x%d" % best_combo, "명중률  %d%%" % mini(acc, 100)],
					"눈사람이 마을에 들어왔어요!")
				return


func _move_gifts(delta: float) -> void:
	for i in range(gifts.size() - 1, -1, -1):
		var n: Node3D = gifts[i]["node"]
		n.position.x += float(gifts[i]["vx"]) * delta
		n.position.y = 3.2 + sin(clock * 3.0) * 0.5
		n.rotate_y(delta * 2.0)
		if absf(n.position.x) > 15.0:
			n.queue_free()
			gifts.remove_at(i)


func _auto_play(_delta: float) -> void:
	# 가장 가까이 온 눈사람 앞으로 가서 던진다
	var target_x := 0.0
	var best_z := -999.0
	for f in foes:
		var fn: Node3D = f["node"]
		if fn.position.z > best_z:
			best_z = fn.position.z
			target_x = fn.position.x
	var dx := target_x - px
	bot_x = clampf(dx * 0.8, -1.0, 1.0)
	bot_fire = best_z > -26.0 and absf(dx) < 0.8
