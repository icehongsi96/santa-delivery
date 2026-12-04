extends "res://common/game.gd"
## 08 얼음 호수 퍼즐
## 얼음 위의 산타는 한 번 밀면 바위·나무·눈사람이나 눈 둔덕에 막힐 때까지 미끄러진다.
## 부딪혀 멈춰 가며 썰매 칸까지 가는 길을 찾는다.
## 단계는 그때그때 무작위로 만들고, 너비 우선 탐색으로 풀 수 있는지와 최소 이동 수를 확인한다.

const N := 8                   # 판 한 변의 칸 수(아래 비트 연산은 8칸 기준)
const CELLS := 64
const TILE := 2.0
const BOARD_Y := 0.1           # 얼음 윗면 높이
const LEVELS := 8
const PAR := [3, 3, 4, 5, 5, 6, 7, 8]           # 단계별 목표 최소 이동 수
const OBS_MIN := [6, 6, 7, 7, 8, 8, 9, 9]       # 단계별 장애물 수 범위
const OBS_MAX := [8, 9, 10, 10, 11, 12, 12, 12]
const GEN_CAP := 2500          # 이만큼 뽑아도 안 나오면 그중 가장 어려운 판을 쓴다
const DX := [1, -1, 0, 0]      # 방향: 0 오른쪽 · 1 왼쪽 · 2 아래(카메라 쪽) · 3 위
const DZ := [0, 0, 1, -1]
const DIR_TO := ["오른쪽으로", "왼쪽으로", "아래로", "위로"]
const SLIDE_SPEED := 30.0
const SANTA_S := 0.95
const GIFT_PTS := 50
const HINT_COST := 30
const SEAT := Vector3(0.0, 0.5, 0.0)     # 썰매에 올라탄 산타의 발 위치
const SLEIGH_AT := Vector3(0.0, 0.68, 0.0)
const SLEIGH_S := 2.2

# ---- 만들어 둔 단계들: {grid, start, goal, par, gifts}
var levels: Array[Dictionary] = []
var gen_tries := 0
var gen_best := {}

# ---- 지금 단계
var level := 0
var grid := PackedByteArray()
var start_cell := 0
var goal_cell := 0
var par := 0
var pos_cell := 0
var moves := 0
var gift_cells: Array[int] = []
var gift_taken: Array[bool] = []
var gift_nodes: Array[Node3D] = []
var history: Array[Dictionary] = []     # 되돌리기용: {pos, taken}
var state := "play"                     # "play" 입력 대기 · "slide" 미끄러지는 중 · "clear" 단계 완료 연출
var stuck := false
var queued := -1                        # 미끄러지는 동안 미리 눌러 둔 방향

# ---- 전체 기록
var total_moves := 0
var hints := 0
var undos := 0
var gifts_got := 0
var gifts_all := 0

# ---- 움직임과 연출
var player: Node3D
var level_root: Node3D
var goal_node: Node3D
var goal_ring: MeshInstance3D
var goal_glow: MeshInstance3D
var goal_label: Label3D
var sleigh: Node3D
var trail: CPUParticles3D
var arrow: Node3D
var arrow_mark: MeshInstance3D
var arrow_dir := 0
var arrow_t := 0.0
var guide: CanvasLayer
var move_tw: Tween
var slide_path := PackedInt32Array()
var slide_from := Vector3.ZERO
var slide_dir := Vector3.ZERO
var slide_len := 0.0
var slide_s := 0.0
var slide_v := 0.0
var slide_i := 0
var slide_picks := 0                    # 이번 미끄러짐에서 주운 선물 수
var clear_t := 0.0
var face_yaw := 0.0
var turn_t := 0.0                       # 멈춘 뒤 이만큼 지나면 다시 앞(카메라 쪽)을 본다
var lean := 0.0
var kick := 0.0

# ---- 자동 플레이
var bot_t := 0.8
var bot_did := {}
var bot_detour := PackedInt32Array()


func _setup() -> void:
	how = "방향키 / WASD   미끄러지기\nZ   한 수 되돌리기        R   이 단계 다시\nH   힌트 보기 (-30점)\n\n얼음 위에서는 무언가에 막힐 때까지 멈출 수 없어요.\n바위·나무·눈사람에 부딪혀 가며 썰매까지 가세요.\n선물을 지나가면 +50점, 적게 움직일수록 보너스!"
	make_world("night", {"fog_d": 0.004, "shadow_dist": 70.0})
	make_ground()
	make_snow(380, Vector3(24.0, 1.0, 20.0), Vector3(0.0, 16.0, 0.0))
	make_cam(Vector3(0.0, 22.0, 16.4), Vector3(0.0, 0.0, 1.0), 38.0)
	_build_board()
	_build_scenery()
	_build_guide()
	_build_helpers()
	player = santa(self, Vector3.ZERO, 0.0, SANTA_S)
	# 첫 단계는 바로 만들어 제목 화면 뒤에 보여 준다
	_build_level(0)


func _begin() -> void:
	total_moves = 0
	hints = 0
	undos = 0
	gifts_got = 0
	gifts_all = 0
	bot_t = 0.8
	_intro()


func _intro() -> void:
	banner("%d단계" % (level + 1), ICE, 1.3)
	hint("썰매까지 최소 %d번" % par, 4.0)


# ================================================================ 판과 배경

func _cell_pos(c: int) -> Vector3:
	return Vector3(((c & 7) - 3.5) * TILE, BOARD_Y, ((c >> 3) - 3.5) * TILE)


func _build_board() -> void:
	var half := N * TILE * 0.5
	# 칸 사이 틈으로 은은하게 비치는 바닥(칸 경계선 구실)
	box(self, Vector3(half * 2.0 + 0.3, 0.08, half * 2.0 + 0.3), Vector3(0.0, 0.03, 0.0), mat(Color(0.45, 0.72, 1.0), 0.3))
	var ice_a := ice_material(Color(0.14, 0.28, 0.48))
	var ice_b := ice_material(Color(0.19, 0.35, 0.58))
	var tile := BoxMesh.new()
	tile.size = Vector3(TILE - 0.08, 0.1, TILE - 0.08)
	for c in CELLS:
		var p := _cell_pos(c)
		p.y = 0.05
		add_mesh(self, tile, p, ice_a if ((c & 7) + (c >> 3)) % 2 == 0 else ice_b)

	# 둘레의 눈 둔덕: 곧은 벽 위에 납작한 눈 뭉치를 얹어 울퉁불퉁하게
	var snow_m := snow_material()
	var bank := half + 0.75
	for sgn: float in [-1.0, 1.0]:
		box(self, Vector3(half * 2.0 + 3.0, 0.7, 1.5), Vector3(0.0, 0.35, sgn * bank), snow_m)
		box(self, Vector3(1.5, 0.7, half * 2.0 + 3.0), Vector3(sgn * bank, 0.35, 0.0), snow_m)
	for i in 56:
		var along := randf_range(-half - 0.8, half + 0.8)
		var sgn := -1.0 if i % 2 == 0 else 1.0
		var off := bank + randf_range(0.2, 0.6)
		var p := Vector3(along, 0.5, sgn * off) if i % 4 < 2 else Vector3(sgn * off, 0.5, along)
		var lump := sphere(self, randf_range(0.7, 0.95), p, snow_m)
		lump.scale.y = 0.55
	# 네 귀퉁이 등불
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lp := Vector3(sx * (bank + 0.2), 0.75, sz * (bank + 0.2))
			model(self, "lantern", lp, 0.0, 1.25)
			glow(self, lp + Vector3(0.0, 1.75, 0.0), 2.2, Color(1.0, 0.7, 0.35, 0.55))
			omni(self, lp + Vector3(-sx * 0.8, 2.0, -sz * 0.8), Color(1.0, 0.72, 0.42), 2.2, 9.0)


func _build_scenery() -> void:
	# 호수를 둘러싼 숲(판 가까이는 비워 둔다)
	for i in 190:
		var p := Vector3(randf_range(-46.0, 46.0), 0.0, randf_range(-44.0, 26.0))
		if absf(p.x) < 14.8 and absf(p.z) < 12.0:
			continue
		tree(self, p, randf_range(0.55, 1.0))
	# 호숫가 소품(양옆 빈 눈밭)
	model(self, "bench", Vector3(-12.9, 0.0, 2.6), 90.0, 2.0)
	model(self, "snowman-hat", Vector3(-12.7, 0.0, -2.6), 75.0, 1.9)
	model(self, "tree-decorated-snow", Vector3(-13.4, 0.0, -7.0), 0.0, 1.7)
	for i in 5:
		model(self, str(PRESENTS[i % PRESENTS.size()]), Vector3(-12.2 - (i % 2) * 1.0, 0.0, 5.4 + i * 0.55), randf() * 360.0, 1.5)
	model(self, "sled-long", Vector3(12.7, 0.0, 1.6), 20.0, 2.0)
	model(self, "snowman", Vector3(13.0, 0.0, 5.4), -70.0, 1.8)
	model(self, "rocks-small", Vector3(12.9, 0.0, -3.4), 40.0, 1.2)
	model(self, "tree-snow-b", Vector3(13.6, 0.0, -7.2), 0.0, 1.6)


## 오른쪽 위에 늘 보이는 조작 안내.
func _build_guide() -> void:
	if backdrop:
		return
	guide = CanvasLayer.new()
	guide.layer = 0
	guide.visible = false
	add_child(guide)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",
		UI.style(Color(0.03, 0.06, 0.18, 0.66), 18, Color(0.66, 0.9, 1.0, 0.3), 2, 18))
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -20.0
	panel.offset_right = -20.0
	panel.offset_top = 86.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	guide.add_child(panel)
	var table := GridContainer.new()
	table.columns = 2
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_theme_constant_override("h_separation", 14)
	table.add_theme_constant_override("v_separation", 4)
	panel.add_child(table)
	for row: Array in [["← ↑ ↓ →", "미끄러지기"], ["Z", "되돌리기"], ["R", "단계 다시"], ["H", "힌트 (-30점)"]]:
		var k := UI.label(font, 19, GOLD, 6)
		k.text = str(row[0])
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		table.add_child(k)
		var d := UI.label(font, 19, WHITE, 6)
		d.text = str(row[1])
		table.add_child(d)


## 미끄러질 때의 눈가루와 힌트 화살표.
func _build_helpers() -> void:
	var bit := QuadMesh.new()
	bit.size = Vector2(0.3, 0.3)
	bit.material = glow_mat(Color(0.85, 0.95, 1.0, 0.8))
	trail = CPUParticles3D.new()
	trail.mesh = bit
	trail.amount = 36
	trail.lifetime = 0.5
	trail.emitting = false
	trail.direction = Vector3.UP
	trail.spread = 55.0
	trail.initial_velocity_min = 0.6
	trail.initial_velocity_max = 2.2
	trail.gravity = Vector3(0.0, -3.0, 0.0)
	trail.scale_amount_min = 0.5
	trail.scale_amount_max = 1.2
	add_child(trail)

	# 화살표는 무엇에도 가리지 않게 그린다
	var am := mat(Color(0.45, 1.0, 0.55, 0.95), 2.5)
	am.no_depth_test = true
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow = Node3D.new()
	arrow.visible = false
	add_child(arrow)
	box(arrow, Vector3(0.3, 0.06, 0.8), Vector3(0.0, 0.0, -0.3), am)
	var head_mesh := PrismMesh.new()
	head_mesh.size = Vector3(0.9, 0.7, 0.06)
	var head := add_mesh(arrow, head_mesh, Vector3(0.0, 0.0, 0.45), am)
	head.rotation_degrees.x = 90.0
	# 힌트대로 밀면 멈추게 될 칸
	var mm := mat(Color(0.45, 1.0, 0.55, 0.4), 1.5)
	arrow_mark = box(self, Vector3(TILE - 0.2, 0.02, TILE - 0.2), Vector3.ZERO, mm)
	arrow_mark.visible = false


# ================================================================ 단계 만들기(규칙과 탐색)

## 판(gr)에서 from 칸을 d 방향으로 밀었을 때 지나가는 칸들. 마지막 칸이 멈추는 곳.
## 썰매 칸(g)에 들어서면 거기서 멈춘다. 바로 막혀 있으면 빈 배열.
func _slide(gr: PackedByteArray, from: int, d: int, g: int) -> PackedInt32Array:
	var path := PackedInt32Array()
	var x := from & 7
	var z := from >> 3
	var dx: int = DX[d]
	var dz: int = DZ[d]
	while true:
		x += dx
		z += dz
		if x < 0 or x >= N or z < 0 or z >= N:
			break
		var c := z * N + x
		if gr[c] != 0:
			break
		path.append(c)
		if c == g:
			break
	return path


## from 에서 썰매(g)까지 가장 짧은 방향 목록. 갈 수 없으면 빈 배열.
func _solve(gr: PackedByteArray, from: int, g: int) -> PackedInt32Array:
	var prev := PackedInt32Array()
	prev.resize(CELLS)
	prev.fill(-1)
	var pdir := PackedInt32Array()
	pdir.resize(CELLS)
	prev[from] = from
	var queue := PackedInt32Array([from])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in 4:
			var path := _slide(gr, c, d, g)
			if path.is_empty():
				continue
			var e := path[path.size() - 1]
			if prev[e] >= 0:
				continue
			prev[e] = c
			pdir[e] = d
			if e == g:
				var out := PackedInt32Array()
				var cur := e
				while cur != from:
					out.append(pdir[cur])
					cur = prev[cur]
				out.reverse()
				return out
			queue.append(e)
	return PackedInt32Array()


## 무작위 판 하나를 뽑아, 목표 수에 가장 알맞은 썰매 자리를 고른다.
## 반환: {grid, start, goal, par}. 쓸 수 없는 판이면 par 가 -1.
func _gen_attempt(idx: int) -> Dictionary:
	var gr := PackedByteArray()
	gr.resize(CELLS)
	var n_obs := randi_range(int(OBS_MIN[idx]), int(OBS_MAX[idx]))
	var placed := 0
	while placed < n_obs:
		var c := randi() % CELLS
		if gr[c] == 0:
			gr[c] = 1
			placed += 1
	var st := randi() % CELLS
	while gr[st] != 0:
		st = randi() % CELLS
	# 썰매 없이 탐색하면서, 칸마다 "거기에 썰매가 있었다면 몇 번 만에 닿는가"(gd)를 구한다
	var dist := PackedInt32Array()
	dist.resize(CELLS)
	dist.fill(-1)
	var gd := PackedInt32Array()
	gd.resize(CELLS)
	gd.fill(999)
	dist[st] = 0
	var queue := PackedInt32Array([st])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var nd := dist[c] + 1
		for d in 4:
			var path := _slide(gr, c, d, -1)
			if path.is_empty():
				continue
			for pc in path:
				if nd < gd[pc]:
					gd[pc] = nd
			var e := path[path.size() - 1]
			if dist[e] < 0:
				dist[e] = nd
				queue.append(e)
	var want: int = PAR[idx]
	var top := want + (2 if idx == LEVELS - 1 else 1)
	var best := -1
	var picks: Array[int] = []
	for c in CELLS:
		var v := gd[c]
		if c == st or gr[c] != 0 or v > top:
			continue
		# 목표 이상이면 목표에 가까울수록, 모자라면 클수록 좋다
		var rank := (1000 - v) if v >= want else v
		if rank > best:
			best = rank
			picks.clear()
		if rank == best:
			picks.append(c)
	if picks.is_empty():
		return {"par": -1}
	var g: int = picks[randi() % picks.size()]
	return {"grid": gr, "start": st, "goal": g, "par": gd[g]}


## 썰매까지 갈 수 있는 길(막다른 곳으로 빠지지 않는 길) 위의 칸에 선물 자리를 고른다.
func _place_gifts(gr: PackedByteArray, st: int, g: int) -> Array[int]:
	var seen := PackedByteArray()
	seen.resize(CELLS)
	seen[st] = 1
	var queue := PackedInt32Array([st])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in 4:
			var path := _slide(gr, c, d, g)
			if path.is_empty():
				continue
			var e := path[path.size() - 1]
			if e != g and seen[e] == 0:
				seen[e] = 1
				queue.append(e)
	var alive := PackedByteArray()
	alive.resize(CELLS)
	for c in queue:
		if not _solve(gr, c, g).is_empty():
			alive[c] = 1
	var mark := PackedByteArray()
	mark.resize(CELLS)
	var cand: Array[int] = []
	for c in queue:
		if alive[c] == 0:
			continue
		for d in 4:
			var path := _slide(gr, c, d, g)
			if path.is_empty():
				continue
			var e := path[path.size() - 1]
			if e != g and alive[e] == 0:
				continue
			for pc in path:
				if pc != g and pc != st and mark[pc] == 0:
					mark[pc] = 1
					cand.append(pc)
	# 지름길 위에 하나, 길에서 벗어난 곳에 둘: 돌아가서 주울지 고민하게 한다
	var on_path := PackedByteArray()
	on_path.resize(CELLS)
	var cur := st
	for d in _solve(gr, st, g):
		var path := _slide(gr, cur, d, g)
		for pc in path:
			on_path[pc] = 1
		cur = path[path.size() - 1]
	cand.shuffle()
	var out: Array[int] = []
	for c in cand:
		if on_path[c] == 1:
			out.append(c)
			break
	for off_only: bool in [true, false]:
		for c in cand:
			if out.size() < 3 and not out.has(c) and not (off_only and on_path[c] == 1):
				out.append(c)
	return out


## 다음에 쓸 단계를 attempts 번만큼 뽑아 본다(매 프레임 조금씩 불러 미리 만들어 둔다).
func _gen_work(attempts: int) -> void:
	var idx := levels.size()
	if idx >= LEVELS:
		return
	for i in attempts:
		gen_tries += 1
		var a := _gen_attempt(idx)
		var p: int = a["par"]
		var ok := p >= int(PAR[idx])
		if not ok and p > int(gen_best.get("par", 0)):
			gen_best = a
		if not ok and gen_tries >= GEN_CAP and not gen_best.is_empty():
			a = gen_best
			ok = true
		if ok:
			a["gifts"] = _place_gifts(a["grid"], int(a["start"]), int(a["goal"]))
			if (a["gifts"] as Array).size() < 3 and gen_tries < GEN_CAP:
				continue   # 선물 셋을 놓을 자리가 없는 판은 버린다
			levels.append(a)
			gen_tries = 0
			gen_best = {}
			return


# ================================================================ 단계 차리기

func _build_level(idx: int) -> void:
	while levels.size() <= idx:
		_gen_work(40)
	var def: Dictionary = levels[idx]
	if level_root:
		level_root.queue_free()
	level_root = Node3D.new()
	add_child(level_root)
	level = idx
	grid = def["grid"]
	start_cell = def["start"]
	goal_cell = def["goal"]
	par = def["par"]
	var order := 0
	for c in CELLS:
		if grid[c] != 0:
			_make_obstacle(c, order)
			order += 1
	_make_goal()
	_make_gifts(def["gifts"])
	pos_cell = start_cell
	moves = 0
	history.clear()
	stuck = false
	queued = -1
	arrow_t = 0.0
	state = "play"
	if move_tw and move_tw.is_valid():
		move_tw.kill()
	player.position = _cell_pos(start_cell)
	player.rotation = Vector3.ZERO
	face_yaw = 0.0
	lean = 0.0
	kick = 0.0
	bot_t = 0.6
	# 산타도 통 하고 나타난다
	player.scale = Vector3.ONE * 0.01
	move_tw = player.create_tween()
	move_tw.tween_property(player, "scale", Vector3.ONE * SANTA_S, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_obstacle(c: int, order: int) -> void:
	var n := Node3D.new()
	n.position = _cell_pos(c)
	level_root.add_child(n)
	model(n, "snow-pile", Vector3.ZERO, randf() * 360.0, 1.65)
	var r := randf()
	if r < 0.45:
		var pick := randi() % 3
		model(n, str(["rocks-small", "rocks-medium", "rocks-large"][pick]), Vector3(0.0, 0.05, 0.0),
			randf() * 360.0, float([0.95, 0.78, 0.5][pick]))
	elif r < 0.8:
		model(n, str(TREES[randi() % TREES.size()]), Vector3(0.0, 0.05, 0.0), randf() * 360.0, randf_range(0.95, 1.1))
	else:
		model(n, "snowman-hat" if randf() < 0.5 else "snowman", Vector3(0.0, 0.05, 0.0), randf_range(-40.0, 40.0), 1.35)
	# 차례로 통통 튀어나오며 등장
	n.scale = Vector3.ONE * 0.01
	var tw := n.create_tween()
	tw.tween_interval(0.02 * order)
	tw.tween_property(n, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_goal() -> void:
	goal_node = Node3D.new()
	goal_node.position = _cell_pos(goal_cell)
	level_root.add_child(goal_node)
	box(goal_node, Vector3(TILE - 0.1, 0.02, TILE - 0.1), Vector3(0.0, 0.012, 0.0), mat(Color(1.0, 0.82, 0.3, 0.35), 1.5))
	goal_ring = ring(goal_node, 0.82, Vector3(0.0, 0.06, 0.0), mat(GOLD, 3.0), 0.05)
	sleigh = model(goal_node, "sleigh-ai", SLEIGH_AT, 0.0, SLEIGH_S)
	goal_glow = glow(goal_node, Vector3(0.0, 1.2, 0.0), 4.0, Color(1.0, 0.85, 0.35, 0.3))
	goal_label = label3d(goal_node, "도착", Vector3(0.0, 2.7, 0.0), 40, GOLD)
	omni(goal_node, Vector3(0.0, 1.8, 0.0), Color(1.0, 0.8, 0.45), 1.8, 5.5)


func _make_gifts(cells: Array) -> void:
	gift_cells.clear()
	gift_taken.clear()
	gift_nodes.clear()
	for c: int in cells:
		var n := Node3D.new()
		n.position = _cell_pos(c)
		level_root.add_child(n)
		model(n, str(PRESENTS[randi() % PRESENTS.size()]), Vector3.ZERO, randf() * 360.0, 1.8)
		glow(n, Vector3(0.0, 0.5, 0.0), 2.3, Color(1.0, 0.85, 0.35, 0.28))
		gift_cells.append(c)
		gift_taken.append(false)
		gift_nodes.append(n)


# ================================================================ 입력과 움직임

func _input_game(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_RIGHT, KEY_D:
			_try_move(0)
		KEY_LEFT, KEY_A:
			_try_move(1)
		KEY_DOWN, KEY_S:
			_try_move(2)
		KEY_UP, KEY_W:
			_try_move(3)
		KEY_Z, KEY_BACKSPACE:
			_undo()
		KEY_R:
			_reset_level()
		KEY_H:
			_show_hint()


func _try_move(d: int) -> void:
	if state == "slide":
		queued = d
		return
	if state != "play":
		return
	arrow_t = 0.0
	face_yaw = atan2(float(DX[d]), float(DZ[d]))
	var dir3 := Vector3(float(DX[d]), 0.0, float(DZ[d]))
	var here := _cell_pos(pos_cell)
	if move_tw and move_tw.is_valid():
		move_tw.kill()
	player.scale = Vector3.ONE * SANTA_S
	var path := _slide(grid, pos_cell, d, goal_cell)
	if path.is_empty():
		# 바로 앞이 막혀 있다: 살짝 들이받고 제자리로
		sfx("thud", 1.3, -8.0)
		turn_t = 0.4
		move_tw = player.create_tween()
		move_tw.tween_property(player, "position", here + dir3 * 0.28, 0.06)
		move_tw.tween_property(player, "position", here, 0.1)
		return
	history.append({"pos": pos_cell, "taken": gift_taken.duplicate()})
	moves += 1
	total_moves += 1
	slide_path = path
	slide_from = here
	slide_dir = dir3
	slide_len = path.size() * TILE
	slide_s = 0.0
	slide_v = 8.0
	slide_i = 0
	slide_picks = 0
	pos_cell = path[path.size() - 1]
	stuck = false
	state = "slide"
	trail.emitting = true
	sfx("slide", randf_range(0.95, 1.1), -4.0)


func _advance_slide(delta: float) -> void:
	slide_v = minf(slide_v + 90.0 * delta, SLIDE_SPEED)
	slide_s = minf(slide_s + slide_v * delta, slide_len)
	player.position = slide_from + slide_dir * slide_s
	trail.position = player.position + Vector3(0.0, 0.15, 0.0) - slide_dir * 0.4
	# 지나가는 칸의 선물 줍기
	while slide_i < slide_path.size() and slide_s >= (slide_i + 1) * TILE - 0.7:
		_pick_at(slide_path[slide_i])
		slide_i += 1
	if slide_s >= slide_len:
		_end_slide()


func _pick_at(c: int) -> void:
	var i := gift_cells.find(c)
	if i < 0 or gift_taken[i]:
		return
	gift_taken[i] = true
	gift_nodes[i].visible = false
	var p := _cell_pos(c)
	# 한 번 미끄러지며 여러 개를 주우면 글자가 겹치지 않게 조금씩 높여 띄운다
	score += GIFT_PTS
	popup(p + Vector3(0.0, 1.5 + 1.0 * slide_picks, 0.0), "+%d" % GIFT_PTS, GOLD, 72)
	slide_picks += 1
	burst(p + Vector3(0.0, 0.6, 0.0), GOLD, 22, 6.0)
	sfx("coin", 1.0 + 0.08 * gift_taken.count(true))


func _end_slide() -> void:
	trail.emitting = false
	player.position = _cell_pos(pos_cell)
	if pos_cell == goal_cell:
		_level_clear()
		return
	state = "play"
	kick = 0.4
	turn_t = 0.4
	shake(0.12)
	sfx("thud", randf_range(0.9, 1.1), -3.0)
	burst(player.position + slide_dir * 0.8 + Vector3(0.0, 0.5, 0.0), Color(1, 1, 1), 8, 3.0)
	stuck = _solve(grid, pos_cell, goal_cell).is_empty()
	if stuck:
		sfx("bad", 1.0, -6.0)
	if queued >= 0:
		var q := queued
		queued = -1
		_try_move(q)


## 산타와 선물을 예전 상태로 돌려놓는다(되돌리기·다시 하기 공용).
func _restore(cell: int, taken: Array) -> void:
	pos_cell = cell
	arrow_t = 0.0
	queued = -1
	if move_tw and move_tw.is_valid():
		move_tw.kill()
	player.scale = Vector3.ONE * SANTA_S
	move_tw = player.create_tween()
	move_tw.tween_property(player, "position", _cell_pos(cell), 0.12).set_ease(Tween.EASE_OUT)
	for i in gift_cells.size():
		if gift_taken[i] and not taken[i]:
			gift_taken[i] = false
			gift_nodes[i].visible = true
			score = maxi(score - GIFT_PTS, 0)
	stuck = _solve(grid, pos_cell, goal_cell).is_empty()


func _undo() -> void:
	if state != "play":
		return
	if history.is_empty():
		sfx("click", 0.8, -6.0)
		return
	var h: Dictionary = history.pop_back()
	_restore(int(h["pos"]), h["taken"])
	moves = history.size()
	undos += 1
	sfx("flip", 0.9)


func _reset_level() -> void:
	if state != "play":
		return
	if history.is_empty():
		sfx("click", 0.8, -6.0)
		return
	var blank: Array[bool] = []
	blank.resize(gift_cells.size())
	blank.fill(false)
	_restore(start_cell, blank)
	history.clear()
	moves = 0
	undos += 1
	face_yaw = 0.0
	sfx("whoosh", 1.0, -4.0)
	hint("이 단계를 처음부터 다시!", 1.6)


func _show_hint() -> void:
	if state != "play":
		return
	var sol := _solve(grid, pos_cell, goal_cell)
	if sol.is_empty():
		stuck = true
		sfx("bad", 1.0, -6.0)
		return
	var d := sol[0]
	var cost := mini(HINT_COST, score)
	score -= cost
	hints += 1
	popup(player.position + Vector3(0.0, 2.4, 0.0), ("-%d" % cost) if cost > 0 else "힌트", RED, 72)
	arrow_dir = d
	arrow_t = 3.0
	arrow.rotation.y = atan2(float(DX[d]), float(DZ[d]))
	var path := _slide(grid, pos_cell, d, goal_cell)
	arrow_mark.position = _cell_pos(path[path.size() - 1]) + Vector3(0.0, 0.02, 0.0)
	hint("힌트: %s!  (썰매까지 %d번)" % [DIR_TO[d], sol.size()], 3.0)
	sfx("tap")


# ================================================================ 진행

func _tick(delta: float) -> void:
	if state == "slide":
		_advance_slide(delta)
	elif state == "clear":
		_advance_clear(delta)
	if phase != Phase.PLAYING:
		return
	if stuck and state == "play":
		hint("막혔어요!  Z 되돌리기  ·  R 이 단계 다시", 0.5)
	# 힌트 화살표: 갈 방향으로 까딱까딱
	arrow_t = maxf(arrow_t - delta, 0.0)
	var show_arrow := arrow_t > 0.0 and state == "play"
	arrow.visible = show_arrow
	arrow_mark.visible = show_arrow
	if show_arrow:
		var d3 := Vector3(float(DX[arrow_dir]), 0.0, float(DZ[arrow_dir]))
		arrow.position = _cell_pos(pos_cell) + d3 * (1.3 + 0.22 * sin(clock * 9.0)) + Vector3(0.0, 0.35, 0.0)
	set_hud("%d / %d 단계   선물 %d/%d" % [level + 1, LEVELS, gift_taken.count(true), gift_cells.size()],
		"점수 %d" % score, "이동 %d  ·  최소 %d" % [moves, par])


func _level_clear() -> void:
	state = "clear"
	clear_t = 0.0
	queued = -1
	arrow_t = 0.0
	arrow.visible = false
	arrow_mark.visible = false
	goal_label.visible = false
	var bonus := maxi(0, 100 - 25 * (moves - par))
	gifts_got += gift_taken.count(true)
	gifts_all += gift_cells.size()
	var at := _cell_pos(goal_cell)
	add_score(100 + bonus, at + Vector3(0.0, 2.2, 0.0), GOLD)
	burst(at + Vector3(0.0, 1.0, 0.0), GOLD, 50, 9.0)
	sfx("win")
	if moves <= par:
		banner("%d단계 완료!  최소 이동 보너스!" % (level + 1), GOLD, 1.5)
	else:
		banner("%d단계 완료!" % (level + 1), WHITE, 1.5)
	face_yaw = PI * 0.5


## 썰매에 폴짝 올라탄 뒤 썰매째 날아오른다. 끝나면 다음 단계(또는 결과).
func _advance_clear(delta: float) -> void:
	clear_t += delta
	var base := _cell_pos(goal_cell)
	if clear_t < 0.35:
		var k := clear_t / 0.35
		player.position = base + Vector3(0.0, sin(k * PI) * 0.9, 0.0) + SEAT * k
	else:
		var k := clear_t - 0.35
		var off := Vector3(k * k * 16.0, k * k * 9.0, 0.0)
		sleigh.position = SLEIGH_AT + off
		sleigh.rotation.z = minf(k * 0.5, 0.35)
		player.position = base + SEAT + off
		trail.position = player.position
		trail.emitting = true
	if clear_t < 1.45:
		return
	trail.emitting = false
	if level + 1 >= LEVELS:
		player.visible = false
		var secs := int(t)
		finish([
			"총 이동  %d번" % total_moves,
			"주운 선물  %d / %d" % [gifts_got, gifts_all],
			"걸린 시간  %d분 %02d초" % [int(secs / 60.0), secs % 60],
			"힌트  %d번   ·   되돌리기  %d번" % [hints, undos],
		], "썰매 도착!", true)
		return
	_build_level(level + 1)
	_intro()
	sfx("pop", 1.1, -4.0)


func _idle(delta: float) -> void:
	# 다음 단계들을 틈틈이 미리 만들어 둔다(제목 화면에서도)
	if levels.size() < LEVELS:
		_gen_work(6)
	if guide:
		guide.visible = phase == Phase.PLAYING
	# 산타 몸짓: 가는 쪽을 보고, 미끄러질 땐 뒤로 젖히고, 멈출 땐 앞으로 쏠린다
	if turn_t > 0.0 and state == "play":
		turn_t -= delta
		if turn_t <= 0.0:
			face_yaw = 0.0
	kick = move_toward(kick, 0.0, delta * 2.6)
	# 서 있을 땐 살짝 올려다보게(카메라가 위에 있어서, 가까운 줄일수록 더) 젖힌다
	var rest := (-0.1 - 0.025 * (pos_cell >> 3)) if (state == "play" and face_yaw == 0.0) else 0.0
	lean = lerpf(lean, (-0.2 if state == "slide" else rest) + kick, minf(delta * 16.0, 1.0))
	player.rotation.x = lean
	player.rotation.y = lerp_angle(player.rotation.y, face_yaw, minf(delta * 20.0, 1.0))
	# 선물은 둥실둥실, 썰매 칸은 반짝반짝
	for i in gift_nodes.size():
		var gn := gift_nodes[i]
		if is_instance_valid(gn) and gn.visible:
			gn.position.y = BOARD_Y + 0.1 + sin(clock * 3.0 + i * 2.0) * 0.07
			gn.rotate_y(delta * 1.2)
	if is_instance_valid(goal_ring):
		var s := 1.0 + 0.08 * sin(clock * 4.0)
		goal_ring.scale = Vector3(s, 1.0, s)
		goal_glow.scale = Vector3.ONE * (1.0 + 0.15 * sin(clock * 2.5))


# ================================================================ 자동 플레이(검증용)

func _auto_play(delta: float) -> void:
	if state != "play":
		return
	bot_t -= delta
	if bot_t > 0.0:
		return
	bot_t = 0.3
	# 힌트·되돌리기·다시 하기도 한 번씩 눌러 본다
	if level == 1 and not bot_did.has("hint"):
		bot_did["hint"] = true
		_show_hint()
		bot_t = 1.5
		return
	if level == 2 and moves == 1 and not bot_did.has("undo"):
		bot_did["undo"] = true
		_undo()
		return
	if level == 3 and moves == 2 and not bot_did.has("reset"):
		bot_did["reset"] = true
		_reset_level()
		return
	# 2단계부터 한 번은 일부러 막다른 곳(있다면)에 들어가, 막힘 안내를 본 뒤 처음부터 다시 한다
	if level >= 1 and moves == 0 and not bot_did.has("dead"):
		bot_detour = _path_to_dead()
		if not bot_detour.is_empty():
			bot_did["dead"] = true
	if not bot_detour.is_empty():
		var d := bot_detour[0]
		bot_detour.remove_at(0)
		_try_move(d)
		return
	if stuck:
		if not bot_did.has("waited"):
			bot_did["waited"] = true
			bot_t = 1.5
		else:
			_reset_level()
		return
	var plan := _plan(pos_cell)
	if not plan.is_empty():
		_try_move(plan[0])


## 지금 자리에서 가장 가까운 막다른 자리(썰매에 갈 수 없게 되는 곳)까지의 방향 목록. 없으면 빈 배열.
func _path_to_dead() -> PackedInt32Array:
	var prev := PackedInt32Array()
	prev.resize(CELLS)
	prev.fill(-1)
	var pdir := PackedInt32Array()
	pdir.resize(CELLS)
	prev[pos_cell] = pos_cell
	var queue := PackedInt32Array([pos_cell])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in 4:
			var path := _slide(grid, c, d, goal_cell)
			if path.is_empty():
				continue
			var e := path[path.size() - 1]
			if e == goal_cell or prev[e] >= 0:
				continue
			prev[e] = c
			pdir[e] = d
			if _solve(grid, e, goal_cell).is_empty():
				var out := PackedInt32Array()
				var cur := e
				while cur != pos_cell:
					out.append(pdir[cur])
					cur = prev[cur]
				out.reverse()
				return out
			queue.append(e)
	return PackedInt32Array()


## 선물을 되도록 많이 주우면서(최단보다 4번까지 더 돌아감) 썰매로 가는 길.
## 상태 = 칸 × 선물 주운 조합(3개까지 → 8가지).
func _plan(from: int) -> PackedInt32Array:
	var m0 := 0
	for i in gift_cells.size():
		if gift_taken[i]:
			m0 |= 1 << i
	var total := CELLS * 8
	var prev := PackedInt32Array()
	prev.resize(total)
	var pdir := PackedInt32Array()
	pdir.resize(total)
	var dist := PackedInt32Array()
	dist.resize(total)
	dist.fill(-1)
	var s0 := from * 8 + m0
	dist[s0] = 0
	var queue := PackedInt32Array([s0])
	var head := 0
	var shortest := -1
	var best_bits := -1
	var best_from := -1
	var best_dir := -1
	while head < queue.size():
		var s := queue[head]
		head += 1
		if shortest >= 0 and dist[s] + 1 > shortest + 4:
			break
		var c := s >> 3
		var m := s & 7
		for d in 4:
			var path := _slide(grid, c, d, goal_cell)
			if path.is_empty():
				continue
			var nm := m
			for pc in path:
				var gi := gift_cells.find(pc)
				if gi >= 0:
					nm |= 1 << gi
			var e := path[path.size() - 1]
			if e == goal_cell:
				if shortest < 0:
					shortest = dist[s] + 1
				var bits := (nm & 1) + ((nm >> 1) & 1) + ((nm >> 2) & 1)
				if bits > best_bits:   # 같은 개수면 먼저 찾은 쪽이 더 짧다
					best_bits = bits
					best_from = s
					best_dir = d
				continue
			var ns := e * 8 + nm
			if dist[ns] < 0:
				dist[ns] = dist[s] + 1
				prev[ns] = s
				pdir[ns] = d
				queue.append(ns)
	if best_from < 0:
		return PackedInt32Array()
	var out := PackedInt32Array([best_dir])
	var cur := best_from
	while cur != s0:
		out.append(pdir[cur])
		cur = prev[cur]
	out.reverse()
	return out
