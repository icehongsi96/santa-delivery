extends SceneTree
# 실행 속도 재기: 봇으로 돌리면서 실제 프레임 시간을 잰다(수직동기 끔, 소리 없음).
# 사용: godot --path C:/santa/arcade --disable-vsync --script tools/perf.gd -- <게임 id|menu> [프레임 수]
var n := 0
var m: Node
var gid := ""
var frames := 900
var t0 := 0
var worst := 0
var last := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	gid = a[0]
	if a.size() > 1:
		frames = int(a[1])
	var s = load("res://main.gd")
	s.test_mode = true
	s.boot_game = "" if gid == "menu" else gid
	m = load("res://main.tscn").instantiate()
	root.add_child(m)


func _process(_d: float) -> bool:
	n += 1
	var g = m.game
	if n == 40 and g != null:
		g.auto = true
		g.start()
	var now := Time.get_ticks_usec()
	if n == 120:
		t0 = now
	elif n > 120:
		worst = maxi(worst, now - last)
	last = now
	if n >= 120 + frames or (g != null and n > 130 and int(g.phase) == 2):
		var count := n - 120
		var avg := float(now - t0) / float(maxi(count, 1)) / 1000.0
		print("PERF ", gid, " frames=", count, " avg_ms=", snappedf(avg, 0.01), " fps=", snappedf(1000.0 / maxf(avg, 0.001), 1.0),
			" worst_ms=", snappedf(worst / 1000.0, 0.1), " draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			" nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		return true
	return false
