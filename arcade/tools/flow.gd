extends SceneTree
# 껍데기 흐름 검증: 메뉴 → 게임 → 일시정지 → 다시 시작 → 메뉴 → 다른 게임을 키 입력으로 따라가 본다.
# 사용: godot --path C:/santa/arcade --script tools/flow.gd -- <출력 폴더>
var n := 0
var m: Node
var out := ""
var steps: Array = []
var at := 0


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	var s = load("res://main.gd")
	s.test_mode = true
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	steps = [
		[60, "shot", "f1_menu"],
		[70, "key", KEY_ENTER],      # 게임 1 제목 화면
		[130, "shot", "f2_title"],
		[140, "key", KEY_ENTER],     # 판 시작(1번 게임은 대기 마을의 출격 문에서 Enter)
		[260, "state", "playing"],
		[270, "key", KEY_ESCAPE],    # 일시정지
		[300, "shot", "f3_pause"],
		[305, "state", "paused"],
		[310, "key", KEY_ESCAPE],    # 계속
		[360, "state", "resumed"],
		[370, "key", KEY_P],         # 다시 정지
		[380, "key", KEY_R],         # 처음부터
		[440, "state", "restarted"],
		[450, "key", KEY_P],
		[460, "key", KEY_Q],         # 메뉴로
		[520, "shot", "f4_menu_again"],
		[525, "state", "menu"],
		[530, "key", KEY_RIGHT],
		[540, "key", KEY_ENTER],     # 게임 2 제목
		[600, "shot", "f5_title2"],
		[610, "key", KEY_ESCAPE],    # 제목에서 Esc → 메뉴
		[670, "state", "menu2"],
		[680, "key", KEY_0],         # 숫자 0 → 게임 10
		[740, "shot", "f6_title10"],
		[745, "state", "game10"],
		[750, "key", KEY_ESCAPE],
		[800, "key", KEY_M],         # 소리 끄기 알림
		[830, "shot", "f7_mute_toast"],
		[835, "key", KEY_M],
		[860, "state", "menu3"],
		# 따로 만든 게임을 끼운 두 칸(11·12번)도 같은 흐름을 탄다
		[870, "key", KEY_MINUS],     # - → 게임 11 제목
		[930, "state", "game11_title"],
		[935, "key", KEY_SPACE],     # 시작
		[1000, "state", "game11_playing"],
		[1005, "key", KEY_P],        # 일시정지
		[1020, "shot", "f8_pause11"],
		[1025, "state", "game11_paused"],
		[1030, "key", KEY_R],        # 처음부터
		[1090, "state", "game11_restarted"],
		[1095, "key", KEY_ESCAPE],
		[1100, "key", KEY_Q],        # 메뉴로
		[1160, "state", "menu4"],
		[1165, "key", KEY_EQUAL],    # = → 게임 12 제목
		[1225, "state", "game12_title"],
		[1230, "key", KEY_ENTER],    # 시작
		[1290, "state", "game12_playing"],
		[1295, "key", KEY_P],        # 일시정지
		[1310, "shot", "f9_pause12"],
		[1315, "state", "game12_paused"],
		[1320, "key", KEY_ESCAPE],   # 계속
		[1330, "state", "game12_resumed"],
		[1335, "key", KEY_P],
		[1340, "key", KEY_R],        # 처음부터
		[1350, "state", "game12_restarted"],
		[1355, "key", KEY_P],
		[1360, "key", KEY_Q],        # 메뉴로
		[1420, "state", "menu5"],
		[1425, "key", KEY_EQUAL],
		[1485, "key", KEY_ESCAPE],   # 제목에서 Esc → 메뉴
		[1545, "state", "end"],
	]


func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png("%s/flow_%s.png" % [out, tag])
	print("SHOT flow_", tag)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _state(tag: String) -> void:
	var g = m.game
	var desc := "menu=%s" % str(m.menu != null and is_instance_valid(m.menu))
	if g != null and is_instance_valid(g):
		desc += " game=%s phase=%d paused=%s t=%.2f score=%d" % [g.id, int(g.phase), str(g.paused), g.t, g.score]
	print("STATE ", tag, " frame=", n, " ", desc, " time_scale=", Engine.time_scale, " muted=", m.muted)


func _process(_d: float) -> bool:
	n += 1
	while at < steps.size() and int(steps[at][0]) <= n:
		var st: Array = steps[at]
		at += 1
		match str(st[1]):
			"shot":
				_shot(str(st[2]))
			"key":
				_key(st[2])
			"state":
				_state(str(st[2]))
	return at >= steps.size()
