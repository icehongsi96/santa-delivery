extends Control
## 게임 고르기 화면: 카드 12장(6 × 2)과 아래쪽 설명.

const UI := preload("res://common/ui.gd")
const MODEL_DIR := "res://assets/models/"
const COLS := 6
const CARD := Vector2(190.0, 196.0)
const GAP := 12.0
# 숫자 줄의 키로 바로 시작: 1~9, 0(10번), -(11번), =(12번)
const QUICK_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
const TOP := 150.0

var shell: Node
var sel := 0
var cards: Array[Panel] = []
var spinners: Array[Node3D] = []
var info_name: Label
var info_tag: Label
var info_keys: Label
var _style_off: StyleBoxFlat
var _style_on: StyleBoxFlat
var _clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font: Font = shell.font
	sel = shell.last_index
	_style_off = UI.style(Color(0.04, 0.07, 0.2, 0.74), 20, Color(0.66, 0.9, 1.0, 0.25), 2, 0)
	_style_on = UI.style(Color(0.1, 0.16, 0.38, 0.92), 20, UI.GOLD, 4, 0)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(0.0, 0.02, 0.1, 0.3)
	add_child(dim)

	var title := UI.label(font, 54, UI.GOLD, 14)
	title.text = "산타의 겨울 오락실"
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 22.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var sub := UI.label(font, 22, UI.ICE, 8)
	sub.text = "게임 열두 가지  ·  골라서 즐기세요"
	sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 100.0
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var games: Array = shell.GAMES
	var total_w := COLS * CARD.x + (COLS - 1) * GAP
	var x0 := (1280.0 - total_w) * 0.5
	for i in games.size():
		var g: Dictionary = games[i]
		var card := Panel.new()
		card.position = Vector2(x0 + (i % COLS) * (CARD.x + GAP), TOP + int(i / COLS) * (CARD.y + GAP))
		card.size = CARD
		card.pivot_offset = CARD * 0.5
		card.add_theme_stylebox_override("panel", _style_off)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_entered.connect(_select.bind(i, false))
		card.gui_input.connect(_card_input.bind(i))
		add_child(card)
		cards.append(card)

		var ready_game: bool = shell.has_game(str(g["id"]))
		card.add_child(_preview(str(g["model"])))
		var num := UI.label(font, 20, UI.ICE, 6)
		num.text = "%02d" % (i + 1)
		num.position = Vector2(14.0, 8.0)
		card.add_child(num)
		var name_l := UI.label(font, 20, Color(1, 1, 1), 6)
		name_l.text = str(g["name"])
		name_l.position = Vector2(0.0, 128.0)
		name_l.size = Vector2(CARD.x, 30.0)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(name_l)
		var best_l := UI.label(font, 16, UI.GOLD, 4)
		var b: int = shell.best(str(g["id"]))
		if not ready_game:
			best_l.text = "준비 중"
			best_l.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
		elif b > 0:
			best_l.text = "최고 %d" % b
		else:
			best_l.text = "첫 도전!"
			best_l.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
		best_l.position = Vector2(0.0, 162.0)
		best_l.size = Vector2(CARD.x, 24.0)
		best_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(best_l)

	var info := PanelContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_stylebox_override("panel", UI.style(Color(0.03, 0.06, 0.18, 0.8), 22, Color(0.66, 0.9, 1.0, 0.35), 2, 16))
	info.position = Vector2(x0, TOP + 2.0 * (CARD.y + GAP) + 4.0)
	info.custom_minimum_size = Vector2(total_w, 92.0)
	add_child(info)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	info.add_child(v)
	info_name = UI.label(font, 28, UI.GOLD, 8)
	info_tag = UI.label(font, 21, Color(1, 1, 1), 6)
	info_keys = UI.label(font, 19, UI.ICE, 6)
	for l: Label in [info_name, info_tag, info_keys]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)

	var foot := UI.label(font, 17, Color(0.85, 0.9, 1.0), 6)
	foot.text = "방향키 고르기   ·   Enter 시작   ·   숫자 키 바로 시작   ·   M 소리   ·   F11 전체 화면   ·   Esc 끝내기"
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -34.0
	foot.offset_bottom = -8.0
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(foot)
	_select(sel, false)


## 카드 위쪽에 들어가는 작은 3D 미리보기(천천히 도는 모델).
func _preview(model_name: String) -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.position = Vector2(14.0, 10.0)
	holder.size = Vector2(CARD.x - 28.0, 116.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var spin := Node3D.new()
	root.add_child(spin)
	spinners.append(spin)
	var path := MODEL_DIR + model_name + ".glb"
	var center := Vector3(0.0, 0.5, 0.0)
	var radius := 1.0
	if model_name.begins_with("@"):
		var made := _custom(model_name)
		spin.add_child(made)
		var mb := _bounds(made)
		center = mb.get_center()
		radius = maxf(mb.size.length() * 0.5, 0.2)
	elif ResourceLoader.exists(path):
		var node := (load(path) as PackedScene).instantiate() as Node3D
		spin.add_child(node)
		if model_name == "santa-claus":
			# 뼈대 모델은 덩어리 크기가 실제와 달라 직접 맞춘다(키 약 2.4, 발이 원점)
			center = Vector3(0.0, 1.2, 0.0)
			radius = 1.55
			var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap and ap.has_animation("Armature|Idle"):
				ap.get_animation("Armature|Idle").loop_mode = Animation.LOOP_LINEAR
				ap.play("Armature|Idle")
		else:
			var bb := _bounds(node)
			center = bb.get_center()
			radius = maxf(bb.size.length() * 0.5, 0.2)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
	light.light_energy = 1.4
	root.add_child(light)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.86, 1.0)
	e.ambient_light_energy = 0.75
	var c := Camera3D.new()
	c.environment = e
	c.fov = 32.0
	root.add_child(c)
	var dist := radius / tan(deg_to_rad(16.0)) * 1.05
	c.look_at_from_position(center + Vector3(0.0, 0.32, 1.0).normalized() * dist, center, Vector3.UP)
	return holder


## 모델 파일 대신 코드로 만드는 미리보기("@이름"): 게임 내용을 닮은 작은 장면.
func _custom(kind: String) -> Node3D:
	var n := Node3D.new()
	var red := Color(0.86, 0.13, 0.15)
	var green := Color(0.1, 0.58, 0.28)
	var blue := Color(0.16, 0.42, 0.92)
	var gold := Color(1.0, 0.8, 0.22)
	var white := Color(1.0, 1.0, 1.0)
	match kind:
		"@stack":   # 선물 탑 쌓기: 점점 작아지는 상자 세 층
			_gift(n, Vector3(1.7, 0.6, 1.7), Vector3(0.0, 0.3, 0.0), red, white)
			_gift(n, Vector3(1.4, 0.6, 1.4), Vector3(0.12, 0.9, 0.05), green, gold)
			_gift(n, Vector3(1.1, 0.6, 1.1), Vector3(-0.05, 1.5, -0.06), blue, white)
		"@wall":    # 벽돌깨기: 선물 벽, 눈덩이, 받침
			var cols: Array[Color] = [red, gold, green, blue]
			for r in 3:
				for c in 3:
					var col := cols[(r + c) % 4]
					_gift(n, Vector3(0.92, 0.5, 0.6), Vector3((c - 1) * 1.0, 2.05 - r * 0.58, 0.0), col, red if col == gold else white)
			_ball(n, 0.26, Vector3(0.35, 0.62, 0.0), _m(white, 0.4))
			_box(n, Vector3(1.5, 0.2, 0.6), Vector3(0.0, 0.1, 0.0), _m(red))
			_box(n, Vector3(1.56, 0.07, 0.66), Vector3(0.0, 0.23, 0.0), _m(white))
		"@rgb":     # 분류 공장: 세 가지 색 선물
			var cols3: Array[Color] = [red, green, blue]
			for i in 3:
				var ang := i * TAU / 3.0
				_gift(n, Vector3(1.0, 1.0, 1.0), Vector3(cos(ang) * 0.85, 0.5, sin(ang) * 0.85), cols3[i], gold)
		"@cards":   # 짝 맞추기: 바깥을 보고 기대선 카드 석 장(한 장만 앞면)
			for i in 3:
				var hold := Node3D.new()
				hold.rotation.y = i * TAU / 3.0
				n.add_child(hold)
				var card := Node3D.new()
				card.position = Vector3(0.0, 0.85, 0.5)
				card.rotation.x = deg_to_rad(-12.0)
				hold.add_child(card)
				if i == 0:
					_box(card, Vector3(1.15, 1.6, 0.08), Vector3.ZERO, _m(Color(1.0, 0.96, 0.86)))
					_ball(card, 0.36, Vector3(0.0, -0.08, 0.05), _m(red, 0.15)).scale = Vector3(1.0, 1.0, 0.3)
					_box(card, Vector3(0.16, 0.16, 0.1), Vector3(0.0, 0.34, 0.03), _m(gold, 0.3))
				else:
					_box(card, Vector3(1.15, 1.6, 0.08), Vector3.ZERO, _m(red if i == 1 else green))
					_box(card, Vector3(0.18, 1.62, 0.1), Vector3.ZERO, _m(gold, 0.3))
					_box(card, Vector3(1.17, 0.18, 0.1), Vector3.ZERO, _m(gold, 0.3))
		"@sleigh":  # 선물 배달: 썰매와 그 아래로 떨어지는 선물
			var sleigh_path := MODEL_DIR + "sleigh-ai.glb"
			if ResourceLoader.exists(sleigh_path):
				var sl := (load(sleigh_path) as PackedScene).instantiate() as Node3D
				n.add_child(sl)
				var bb := _bounds(sl)
				var k := 2.6 / maxf(maxf(bb.size.x, bb.size.z), 0.01)
				sl.scale = Vector3.ONE * k
				sl.position = Vector3(-bb.get_center().x * k, 1.0 - bb.position.y * k, -bb.get_center().z * k)
			else:
				_box(n, Vector3(1.2, 0.6, 2.2), Vector3(0.0, 1.4, 0.0), _m(red))
				_box(n, Vector3(1.3, 0.1, 2.5), Vector3(0.0, 1.0, 0.0), _m(gold, 0.3))
			_gift(n, Vector3(0.5, 0.5, 0.5), Vector3(0.1, 0.25, 0.2), green, gold).rotation_degrees = Vector3(18.0, 30.0, 12.0)
		"@blocks":  # 선물 공방: 쌓인 블록과 내려오는 블록
			var cell := 0.6
			var kinds := [
				[Color("f2b632"), [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]],
				[Color("2f7fc4"), [Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(3, 2)]],
				[Color("2e9d5a"), [Vector2(2, 1), Vector2(2, 2), Vector2(1, 2), Vector2(2, 3)]],
				[Color("d93a3a"), [Vector2(0, 4.6), Vector2(1, 4.6), Vector2(2, 4.6), Vector2(1, 3.6)]],
			]
			for kind_i in kinds.size():
				var col: Color = kinds[kind_i][0]
				var cells: Array = kinds[kind_i][1]
				for ci in cells.size():
					var p: Vector2 = cells[ci]
					var pos := Vector3((p.x - 1.5) * cell, (p.y + 0.5) * cell, 0.0)
					if ci == 0 and kind_i % 2 == 1:
						_gift(n, Vector3(cell * 0.92, cell * 0.92, cell * 0.92), pos, col, gold)
					else:
						_box(n, Vector3(cell * 0.92, cell * 0.92, cell * 0.92), pos, _m(col))
						_box(n, Vector3(cell * 0.6, cell * 0.6, cell * 0.96), pos, _m(col.lightened(0.25)))
	return n


func _m(color: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.55
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _part(parent, bm, pos, material)


func _ball(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	return _part(parent, sm, pos, material)


## 리본 달린 선물 상자(common/game.gd 의 gift 와 같은 모양).
func _gift(parent: Node3D, size: Vector3, pos: Vector3, color: Color, ribbon: Color) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	_box(n, size, Vector3.ZERO, _m(color))
	var rm := _m(ribbon, 0.3)
	_box(n, Vector3(size.x * 1.02, size.y * 1.02, minf(size.z * 0.18, 0.5)), Vector3.ZERO, rm)
	_box(n, Vector3(minf(size.x * 0.18, 0.5), size.y * 1.02, size.z * 1.02), Vector3.ZERO, rm)
	var k := minf(minf(size.x, size.z) * 0.16, 0.4)
	for sgn: float in [-1.0, 1.0]:
		var loop := _ball(n, k, Vector3(sgn * k * 0.9, size.y * 0.5 + k * 0.5, 0.0), rm)
		loop.scale = Vector3(1.0, 0.7, 0.6)
	return n


func _bounds(node: Node3D) -> AABB:
	var bb := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var x := Transform3D()
		var cur: Node = mi
		while cur != node and cur != null:
			if cur is Node3D:
				x = (cur as Node3D).transform * x
			cur = cur.get_parent()
		var a: AABB = x * mi.get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	return bb


func _select(i: int, sound := true) -> void:
	if i < 0 or i >= cards.size():
		return
	if sound and i != sel:
		shell.sfx("click")
	sel = i
	shell.last_index = i
	for k in cards.size():
		cards[k].add_theme_stylebox_override("panel", _style_on if k == sel else _style_off)
		cards[k].z_index = 1 if k == sel else 0
	var g: Dictionary = shell.GAMES[sel]
	info_name.text = "%02d  %s" % [sel + 1, str(g["name"])]
	info_tag.text = str(g["tag"])
	info_keys.text = str(g["keys"])


func _go(i: int) -> void:
	var g: Dictionary = shell.GAMES[i]
	if not shell.has_game(str(g["id"])):
		shell.sfx("bad")
		shell.toast("아직 준비 중인 게임이에요")
		return
	shell.sfx("coin")
	shell.start_game.call_deferred(str(g["id"]))


func _card_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select(i, false)
		_go(i)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	var key: Key = event.physical_keycode
	var n := cards.size()
	if key == KEY_RIGHT or key == KEY_D:
		_select((sel + 1) % n)
	elif key == KEY_LEFT or key == KEY_A:
		_select((sel + n - 1) % n)
	elif key == KEY_DOWN or key == KEY_S or key == KEY_UP or key == KEY_W:
		_select((sel + COLS) % n)
	elif event.echo:
		return
	elif key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
		_go(sel)
	elif key == KEY_ESCAPE:
		get_tree().quit()
	else:
		var i := QUICK_KEYS.find(key)
		if i >= 0 and i < n:
			_select(i, false)
			_go(i)


func _process(delta: float) -> void:
	_clock += delta
	for k in cards.size():
		var on := k == sel
		var target := 1.07 if on else 1.0
		var s := lerpf(cards[k].scale.x, target, minf(delta * 12.0, 1.0))
		cards[k].scale = Vector2(s, s)
		if k < spinners.size():
			spinners[k].rotation.y += delta * (1.8 if on else 0.5)
			spinners[k].position.y = (sin(_clock * 4.0) * 0.06) if on else 0.0
