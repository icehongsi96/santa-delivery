extends SceneTree
# 자동 플레이 검증: 제목·진행·결과 화면을 찍고 RESULT 줄을 찍는다.
# 사용: godot --path C:/santa/arcade (공통 옵션) --script tools/at.gd -- <게임 id|menu> <출력 폴더> [최대 프레임] [진행 중 촬영 프레임들]
var n := 0
var m: Node
var gid := ""
var out := ""
var max_frames := 2400
var play_shots: Array[int] = [150, 450, 900]
var over_at := -1
var started_at := -1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	gid = a[0]
	out = a[1]
	if a.size() > 2:
		max_frames = int(a[2])
	if a.size() > 3:
		play_shots.clear()
		for s in a[3].split(","):
			play_shots.append(int(s))
	var s = load("res://main.gd")
	s.test_mode = OS.get_environment("ARCADE_REAL") != "1"   # ARCADE_REAL=1 이면 실제 저장 경로까지 탄다
	s.boot_game = "" if gid == "menu" else gid
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, gid, tag])
	print("SHOT ", gid, "_", tag)

func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)

func _process(_d: float) -> bool:
	n += 1
	if gid == "menu":
		if n == 90:
			_shot("a")
		if n == 100:
			_key(KEY_RIGHT)
		if n == 104:
			_key(KEY_DOWN)
		if n == 150:
			_shot("b")
		return n > 155
	var g = m.game
	if g == null:
		if n > 10:
			print("RESULT ", gid, " NO GAME")
			return true
		return false
	if n == 45:
		_shot("title")
	if n == 50:
		g.auto = true
		g.start()
		started_at = n
	if started_at > 0 and int(g.phase) == 1 and play_shots.has(n - started_at):
		_shot("play%d" % (n - started_at))
	if int(g.phase) == 2 and over_at < 0:
		over_at = n
	if over_at > 0 and n == over_at + 90:
		_shot("over")
		print("RESULT ", gid, " score=", g.score, " t=", snappedf(g.t, 0.1), " frames=", n)
		return true
	if n > max_frames:
		_shot("timeout")
		print("RESULT ", gid, " TIMEOUT score=", g.score, " t=", snappedf(g.t, 0.1), " phase=", g.phase)
		return true
	return false
