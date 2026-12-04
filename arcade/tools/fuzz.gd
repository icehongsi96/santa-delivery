extends SceneTree
# 실제 입력 경로 점검: 봇 없이 키·마우스 입력을 마구 넣어 오류가 없는지 본다(끝나면 다시 시작까지).
# 사용: godot --path C:/santa/arcade --script tools/fuzz.gd -- <게임 id> <출력 폴더> [프레임 수] [씨앗]
var n := 0
var m: Node
var gid := ""
var out := ""
var frames := 1500
var rng := RandomNumberGenerator.new()
var held := {}
var restarts := 0
var last_id := 0
var max_score := 0
const KEYS := [KEY_SPACE, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S,
	KEY_Q, KEY_E, KEY_Z, KEY_X, KEY_C, KEY_H, KEY_ENTER]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	gid = a[0]
	out = a[1]
	if a.size() > 2:
		frames = int(a[2])
	rng.seed = int(a[3]) if a.size() > 3 else 7
	var s = load("res://main.gd")
	s.test_mode = true
	s.boot_game = gid
	m = load("res://main.tscn").instantiate()
	root.add_child(m)


func _send_key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _process(_d: float) -> bool:
	n += 1
	var g = m.game
	if g == null or not is_instance_valid(g):
		if n > 30 and m.menu != null:
			print("FUZZ ", gid, " BACK IN MENU at frame ", n)
			return true
		return false
	if int(g.get_instance_id()) != last_id:
		if last_id != 0:
			restarts += 1
		last_id = int(g.get_instance_id())
	max_score = maxi(max_score, int(g.score))
	if n == 50:
		_send_key(KEY_SPACE, true)
		_send_key(KEY_SPACE, false)
	if n > 60:
		# 눌린 키 떼기
		for code: Key in held.keys():
			if int(held[code]) <= n:
				_send_key(code, false)
				held.erase(code)
		if n % 5 == 0:
			var code: Key = KEYS[rng.randi() % KEYS.size()]
			if not held.has(code):
				_send_key(code, true)
				held[code] = n + rng.randi_range(1, 26)
		if n % 3 == 0:
			var mm := InputEventMouseMotion.new()
			mm.position = Vector2(rng.randf_range(80.0, 1200.0), rng.randf_range(120.0, 660.0))
			mm.global_position = mm.position
			Input.parse_input_event(mm)
			if n % 9 == 0:
				for down in [true, false]:
					var mb := InputEventMouseButton.new()
					mb.button_index = MOUSE_BUTTON_LEFT
					mb.pressed = down
					mb.position = mm.position
					mb.global_position = mm.position
					Input.parse_input_event(mb)
	if n == frames / 2 or n == frames - 5:
		root.get_texture().get_image().save_png("%s/%s_fuzz%d.png" % [out, gid, n])
	if n >= frames:
		for code: Key in held.keys():
			_send_key(code, false)
		print("FUZZ ", gid, " ok frames=", n, " restarts=", restarts, " phase=", int(g.phase),
			" score=", g.score, " max_score=", max_score, " t=", snappedf(g.t, 0.1), " paused=", g.paused)
		return true
	return false
