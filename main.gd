extends Node3D
## 산타의 선물 배달 - Godot 4.x
## 씬 전체를 코드로 생성한다. 조작: A/D(←/→) 좌우, W/S(↑/↓) 고도, Space 선물 투하.

enum State { TITLE, PLAYING, OVER }

const GRAVITY := 22.0
const GAME_TIME := 75.0
const LANES := [-12.0, -6.0, 0.0, 6.0, 12.0]
const X_LIMIT := 15.0
const Y_MIN := 9.0
const Y_MAX := 14.0
const DROP_COOLDOWN := 0.3
const PRESENT_FWD := 0.55
const MAX_COMBO := 10
const BEST_PATH := "user://best.dat"
const MODEL_DIR := "res://assets/models/"
const AUDIO_DIR := "res://assets/audio/"
const HOUSE_SCALE := 3.0
# 오두막 부품: [모델, x, y, z, 회전(도)] - 칸 단위(1칸 = HOUSE_SCALE)
const HOUSE_PARTS := [
	["cabin-door-rotate", -0.5, 0.0, 0.0, 0.0], ["cabin-window-a", 0.5, 0.0, 0.0, 0.0],
	["cabin-wall-wreath", -0.5, 0.0, 0.0, 180.0], ["cabin-window-b", 0.5, 0.0, 0.0, 180.0],
	["cabin-window-c", 0.5, 0.0, 0.0, 90.0], ["cabin-window-c", -0.5, 0.0, 0.0, -90.0],
	["cabin-corner", -0.5, 0.0, 0.0, 0.0], ["cabin-corner", 0.5, 0.0, 0.0, 90.0],
	["cabin-corner", 0.5, 0.0, 0.0, 180.0], ["cabin-corner", -0.5, 0.0, 0.0, -90.0],
	["cabin-wall-roof", 0.5, 1.0, 0.0, 0.0], ["cabin-wall-roof", -0.5, 1.0, 1.0, 180.0],
	["cabin-wall-roof", -0.5, 1.0, 0.0, 180.0], ["cabin-wall-roof", 0.5, 1.0, -1.0, 0.0],
	["cabin-roof-snow-chimney", 0.5, 1.0, 0.0, 0.0], ["cabin-roof-snow", -0.5, 1.0, 0.0, 180.0],
	["cabin-roof-top", 0.0, 2.28, 0.0, 0.0],
	["lights-colored", -0.5, 0.7, 0.68, 0.0], ["lights-colored", 0.5, 0.7, 0.87, 0.0],
	["lights-red", -0.5, 0.7, -0.79, 180.0], ["lights-green", 0.5, 0.7, -0.87, 180.0],
	["lantern", -1.3, 0.0, 0.9, 0.0],
]
const TREES := ["tree-snow-a", "tree-snow-b", "tree-snow-c", "tree-snow-a", "tree-decorated-snow"]
const PRESENTS := ["present-a-cube", "present-a-round", "present-a-rectangle",
	"present-b-cube", "present-b-round", "present-b-rectangle"]
# 소품: [모델, 크기]
const PROPS := [["snowman", 1.9], ["snowman-hat", 1.9], ["rocks-small", 1.6], ["rocks-medium", 1.5],
	["snow-pile", 2.5], ["bench", 2.0], ["candy-cane-red", 3.0], ["rocks-large", 1.3]]

const SANTA_Y := 0.6
const SANTA_ROT := 180.0
const SANTA_SCALE := 0.65
const SETTINGS_PATH := "user://settings.cfg"
# 시점: [이름, 카메라 높이, 뒤쪽 거리, 옆 거리, 바라보는 높이, 바라보는 앞쪽 거리]
const CAM_VIEWS := [
	["기본", 3.5, 11.5, 0.0, -4.0, -12.0],
	["높게", 8.0, 10.0, 0.0, -5.0, -12.0],
	["내려다보기", 15.0, 5.0, 0.0, -6.0, -8.0],
	["멀리", 7.0, 19.0, 0.0, -4.0, -12.0],
	["왼쪽 옆", 5.0, 9.0, -8.0, -4.0, -12.0],
	["오른쪽 옆", 5.0, 9.0, 8.0, -4.0, -12.0],
]

static var quick_start: bool = false

var state: State = State.TITLE
var t := 0.0
var speed := 15.0
var vx := 0.0
var time_left := GAME_TIME
var score := 0
var best := 0
var combo := 0
var delivered := 0
var cooldown := 0.0
var shake := 0.0
var spawn_z := -40.0

var houses: Array[Dictionary] = []
var presents: Array[Dictionary] = []
var scenery: Array[Node3D] = []

var sleigh: Node3D
var sleigh_model: Node3D
var cam: Camera3D
var ground: MeshInstance3D
var snow: CPUParticles3D
var moon: MeshInstance3D
var marker: MeshInstance3D
var font: SystemFont
var stars: MultiMeshInstance3D
var has_models := false
var scenes: Dictionary = {}
var reindeer: Array[Node3D] = []
var santa_anim: AnimationPlayer
var music: AudioStreamPlayer
var sfx: Dictionary = {}
var last_tick := 0

var score_label: Label
var time_label: Label
var combo_label: Label
var center_label: Label
var view_label: Label

var cam_view := 0
var cam_height := 0.0   # Q/E 로 더하는 높이
var cam_dist := 0.0     # 마우스 휠로 더하는 거리
var cam_off := Vector3(0.0, 3.5, 11.5)
var cam_look := Vector2(-4.0, -12.0)
var view_hint := 0.0


func _ready() -> void:
	randomize()
	font = SystemFont.new()
	font.font_names = PackedStringArray([
		"Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
	if FileAccess.file_exists(BEST_PATH):
		var f := FileAccess.open(BEST_PATH, FileAccess.READ)
		if f:
			best = f.get_32()
	_load_settings()
	has_models = ResourceLoader.exists(MODEL_DIR + "cabin-corner.glb")
	_build_world()
	_build_stars()
	if has_models:
		_build_sleigh()
	else:
		_build_sleigh_simple()
	_build_hud()
	_build_audio()
	if quick_start:
		quick_start = false
		_start_game()
	else:
		_play_music("music_title.mp3")
		center_label.text = "산타의 선물 배달\n\n굴뚝 위 초록 고리에 선물을 떨어뜨리세요!\n황금 집은 3배 점수 + 시간 3초\n\nA/D 좌우   W/S 고도   Space 선물\nC 시점 변경   Q/E 카메라 높이   휠 거리\n\nSpace 를 눌러 시작"


# ---------------------------------------------------------------- 만들기

func _mat(color: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, pos, mat)


func _cone(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 8
	return _add_mesh(parent, cm, pos, mat)


func _sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	return _add_mesh(parent, sm, pos, mat)


func _ring(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.12
	tm.outer_radius = radius + 0.12
	tm.rings = 24
	tm.ring_segments = 8
	return _add_mesh(parent, tm, pos, mat)


func _model(parent: Node3D, model_name: String, pos: Vector3, rot_deg := 0.0, s := 1.0) -> Node3D:
	if not scenes.has(model_name):
		var path := MODEL_DIR + model_name + ".glb"
		scenes[model_name] = load(path) if ResourceLoader.exists(path) else null
	var packed: PackedScene = scenes[model_name] as PackedScene
	var node: Node3D = null
	if packed:
		node = packed.instantiate() as Node3D
	if node == null:
		node = Node3D.new()
	node.position = pos
	node.rotation_degrees = Vector3(0.0, rot_deg, 0.0)
	node.scale = Vector3(s, s, s)
	parent.add_child(node)
	return node


func _santa_play(anim: String, then_idle := false) -> void:
	if santa_anim == null:
		return
	var full := "Armature|" + anim
	if not santa_anim.has_animation(full):
		return
	if not then_idle:
		santa_anim.get_animation(full).loop_mode = Animation.LOOP_LINEAR
	santa_anim.play(full, 0.15)
	if then_idle:
		santa_anim.queue("Armature|Idle")


func _show_only(model: Node3D, mesh_name: String) -> void:
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = m.name == mesh_name


func _build_audio() -> void:
	music = AudioStreamPlayer.new()
	music.volume_db = -9.0
	add_child(music)
	for n: String in ["deliver", "deliver_gold", "drop", "miss", "jingle", "start", "timeup", "tick"]:
		var path := AUDIO_DIR + n + ".wav"
		if ResourceLoader.exists(path):
			var p := AudioStreamPlayer.new()
			p.stream = load(path) as AudioStream
			p.max_polyphony = 4
			add_child(p)
			sfx[n] = p


func _sfx(sfx_name: String, pitch := 1.0) -> void:
	if sfx.has(sfx_name):
		var p: AudioStreamPlayer = sfx[sfx_name]
		p.pitch_scale = pitch
		p.play()


func _play_music(file: String) -> void:
	var path := AUDIO_DIR + file
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamMP3
	if stream:
		stream.loop = true
		music.stream = stream
		music.play()


func _build_stars() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	sm.radial_segments = 4
	sm.rings = 2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 1.0, 0.9)
	m.disable_fog = true
	sm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = 240
	for i in mm.instance_count:
		var a := randf_range(-1.4, 1.4)
		var e := randf_range(0.06, 0.9)
		var d := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e)) * 330.0
		var s := randf_range(0.5, 1.5)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), d))
	stars = MultiMeshInstance3D.new()
	stars.multimesh = mm
	add_child(stars)


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.8)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.1, 0.22)
	env.fog_density = 0.012
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.light_color = Color(0.75, 0.82, 1.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)

	var pm := PlaneMesh.new()
	pm.size = Vector2(500.0, 500.0)
	ground = _add_mesh(self, pm, Vector3.ZERO, _mat(Color(0.92, 0.95, 1.0)))

	var moon_mat := _mat(Color(1.0, 0.97, 0.8), 2.0)
	moon_mat.disable_fog = true
	moon = _sphere(self, 12.0, Vector3.ZERO, moon_mat)

	var flake_mat := StandardMaterial3D.new()
	flake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake_mat.albedo_color = Color(1, 1, 1)
	var flake := QuadMesh.new()
	flake.size = Vector2(0.14, 0.14)
	flake.material = flake_mat
	snow = CPUParticles3D.new()
	snow.mesh = flake
	snow.amount = 1400
	snow.lifetime = 5.0
	snow.preprocess = 5.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(35.0, 1.0, 70.0)
	snow.direction = Vector3(0.2, -1.0, 0.0)
	snow.spread = 10.0
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 3.0
	snow.initial_velocity_max = 5.0
	add_child(snow)

	var marker_mat := StandardMaterial3D.new()
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_mat.albedo_color = Color(1.0, 0.9, 0.2)
	marker_mat.no_depth_test = true
	marker = _ring(self, 0.7, Vector3.ZERO, marker_mat)

	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 400.0
	add_child(cam)
	cam.make_current()


func _build_sleigh() -> void:
	sleigh = Node3D.new()
	sleigh.position = Vector3(0.0, 11.0, 0.0)
	add_child(sleigh)
	sleigh_model = Node3D.new()
	sleigh.add_child(sleigh_model)

	var red := _mat(Color(0.8, 0.08, 0.1))
	var white := _mat(Color(1, 1, 1))
	var gold := _mat(Color(1.0, 0.8, 0.2), 0.4)

	# 썰매 (앞쪽이 -Z)
	_model(sleigh_model, "sled-long", Vector3(0, -0.6, 0.6), 180.0, 3.2)
	if ResourceLoader.exists(MODEL_DIR + "santa.glb"):
		# 산타 (MiniPoly 모델: 산타와 자루가 한 파일에 들어 있어 따로 보이게 한다)
		if ResourceLoader.exists(MODEL_DIR + "santa-claus.glb"):
			# 뼈대와 동작이 있는 산타 (J-Toastie)
			var santa := _model(sleigh_model, "santa-claus", Vector3(0, SANTA_Y, 0.2), SANTA_ROT, SANTA_SCALE)
			santa_anim = santa.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_santa_play("Idle")
		else:
			var santa := _model(sleigh_model, "santa", Vector3(0, SANTA_Y, 0.2), SANTA_ROT, 1.1)
			_show_only(santa, "Santa")
		# 선물 자루
		var bag := _model(sleigh_model, "santa", Vector3(1.17, SANTA_Y, 1.55), 0.0, 1.3)
		_show_only(bag, "Bag")
	else:
		# 산타
		_box(sleigh_model, Vector3(0.9, 0.9, 0.7), Vector3(0, 1.05, 0.3), red)
		_box(sleigh_model, Vector3(0.95, 0.14, 0.75), Vector3(0, 0.95, 0.3), _mat(Color(0.1, 0.1, 0.1)))
		_sphere(sleigh_model, 0.36, Vector3(0, 1.8, 0.3), _mat(Color(1.0, 0.8, 0.68)))
		_sphere(sleigh_model, 0.3, Vector3(0, 1.62, 0.08), white)
		_box(sleigh_model, Vector3(0.78, 0.16, 0.78), Vector3(0, 2.02, 0.3), white)
		_cone(sleigh_model, 0.36, 0.7, Vector3(0, 2.42, 0.3), red)
		_sphere(sleigh_model, 0.13, Vector3(0, 2.8, 0.3), white)
		# 선물 자루
		_sphere(sleigh_model, 0.62, Vector3(0, 1.05, 1.5), _mat(Color(0.2, 0.55, 0.25)))
		_model(sleigh_model, "present-a-cube", Vector3(0.25, 1.4, 1.5), 20.0, 1.3)
		_model(sleigh_model, "present-b-round", Vector3(-0.3, 1.35, 1.3), 0.0, 1.1)
	# 순록 두 마리
	for sx: float in [-0.75, 0.75]:
		reindeer.append(_model(sleigh_model, "reindeer", Vector3(sx, -0.9, -3.4), 180.0, 1.7))
		_box(sleigh_model, Vector3(0.05, 0.05, 2.4), Vector3(sx, 0.2, -1.9), gold)
	# 루돌프 코
	_sphere(reindeer[0], 0.06, Vector3(0, 0.69, 0.45), _mat(Color(1.0, 0.1, 0.1), 5.0))


func _build_sleigh_simple() -> void:
	sleigh = Node3D.new()
	sleigh.position = Vector3(0.0, 11.0, 0.0)
	add_child(sleigh)
	sleigh_model = Node3D.new()
	sleigh.add_child(sleigh_model)

	var red := _mat(Color(0.8, 0.08, 0.1))
	var gold := _mat(Color(1.0, 0.8, 0.2), 0.4)
	var brown := _mat(Color(0.45, 0.28, 0.14))
	var white := _mat(Color(1, 1, 1))
	var skin := _mat(Color(1.0, 0.8, 0.68))

	# 썰매 (앞쪽이 -Z)
	_box(sleigh_model, Vector3(1.8, 0.7, 3.0), Vector3(0, 0, 0.6), red)
	_box(sleigh_model, Vector3(1.8, 1.0, 0.3), Vector3(0, 0.6, 2.0), red)
	_box(sleigh_model, Vector3(1.9, 0.12, 0.3), Vector3(0, 0.4, -0.9), gold)
	_box(sleigh_model, Vector3(0.14, 0.14, 3.8), Vector3(-0.8, -0.6, 0.5), gold)
	_box(sleigh_model, Vector3(0.14, 0.14, 3.8), Vector3(0.8, -0.6, 0.5), gold)
	# 선물 자루
	_sphere(sleigh_model, 0.75, Vector3(0, 0.75, 1.3), _mat(Color(0.2, 0.55, 0.25)))
	# 산타
	_box(sleigh_model, Vector3(0.9, 0.9, 0.7), Vector3(0, 0.75, 0.1), red)
	_sphere(sleigh_model, 0.36, Vector3(0, 1.5, 0.1), skin)
	_sphere(sleigh_model, 0.3, Vector3(0, 1.32, -0.12), white)
	_cone(sleigh_model, 0.36, 0.7, Vector3(0, 2.05, 0.1), red)
	_sphere(sleigh_model, 0.13, Vector3(0, 2.42, 0.1), white)
	# 순록 두 마리
	for sx: float in [-0.6, 0.6]:
		_box(sleigh_model, Vector3(0.5, 0.6, 1.4), Vector3(sx, -0.1, -3.2), brown)
		_box(sleigh_model, Vector3(0.4, 0.45, 0.6), Vector3(sx, 0.5, -4.0), brown)
		_box(sleigh_model, Vector3(0.06, 0.5, 0.06), Vector3(sx - 0.15, 0.95, -3.9), gold)
		_box(sleigh_model, Vector3(0.06, 0.5, 0.06), Vector3(sx + 0.15, 0.95, -3.9), gold)
		for lz: float in [-3.7, -2.7]:
			_box(sleigh_model, Vector3(0.14, 0.6, 0.14), Vector3(sx, -0.65, lz), brown)
		_box(sleigh_model, Vector3(0.04, 0.04, 2.2), Vector3(sx, 0.1, -1.6), gold)
	# 루돌프 코
	_sphere(sleigh_model, 0.13, Vector3(-0.6, 0.5, -4.35), _mat(Color(1.0, 0.1, 0.1), 4.0))
	_sphere(sleigh_model, 0.1, Vector3(0.6, 0.5, -4.35), _mat(Color(0.1, 0.1, 0.1)))


func _make_label(preset: Control.LayoutPreset, align: HorizontalAlignment, size: int) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(preset)
	l.offset_left = 28.0
	l.offset_right = -28.0
	l.offset_top = 16.0
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 10)
	return l


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	score_label = _make_label(Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_LEFT, 34)
	time_label = _make_label(Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER, 48)
	combo_label = _make_label(Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_RIGHT, 34)
	center_label = _make_label(Control.PRESET_FULL_RECT, HORIZONTAL_ALIGNMENT_CENTER, 36)
	center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view_label = _make_label(Control.PRESET_BOTTOM_WIDE, HORIZONTAL_ALIGNMENT_LEFT, 22)
	view_label.offset_top = -52.0
	view_label.offset_bottom = -14.0
	for l: Label in [score_label, time_label, combo_label, center_label, view_label]:
		layer.add_child(l)


# ---------------------------------------------------------------- 시점

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		cam_view = clampi(int(cfg.get_value("camera", "view", 0)), 0, CAM_VIEWS.size() - 1)
		cam_height = clampf(float(cfg.get_value("camera", "height", 0.0)), -3.0, 12.0)
		cam_dist = clampf(float(cfg.get_value("camera", "dist", 0.0)), -5.0, 14.0)
	var v: Array = CAM_VIEWS[cam_view]
	cam_off = Vector3(float(v[3]), float(v[1]) + cam_height, float(v[2]) + cam_dist)
	cam_look = Vector2(float(v[4]), float(v[5]))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("camera", "view", cam_view)
	cfg.set_value("camera", "height", cam_height)
	cfg.set_value("camera", "dist", cam_dist)
	cfg.save(SETTINGS_PATH)


func _exit_tree() -> void:
	_save_settings()


func _show_view_hint() -> void:
	view_hint = 2.5
	var v: Array = CAM_VIEWS[cam_view]
	view_label.text = "시점: %s   (C 변경 · Q/E 높이 · 휠 거리 · R 초기화)" % str(v[0])


func _spawn_house(pos: Vector3) -> void:
	if not has_models:
		_spawn_house_simple(pos)
		return
	var gold := randf() < 0.15
	var flip := randf() < 0.5
	var sgn := -1.0 if flip else 1.0
	var house := Node3D.new()
	house.position = pos
	add_child(house)

	var kit := Node3D.new()
	kit.scale = Vector3(HOUSE_SCALE, HOUSE_SCALE, HOUSE_SCALE)
	if flip:
		kit.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	house.add_child(kit)
	for part: Array in HOUSE_PARTS:
		var part_name: String = part[0]
		var part_rot: float = part[4]
		_model(kit, part_name, Vector3(float(part[1]), float(part[2]), float(part[3])), part_rot)
	# 가로등 불빛
	_sphere(kit, 0.09, Vector3(-1.3, 1.42, 0.9), _mat(Color(1.0, 0.8, 0.4), 6.0))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.4)
	lamp.light_energy = 2.5
	lamp.omni_range = 10.0
	lamp.position = Vector3(-3.6 * sgn, 4.0, 3.2 * sgn)
	house.add_child(lamp)

	var chim_local := Vector3(2.11 * sgn, 6.81, 0.0)
	var radius := 1.25 if gold else 1.6
	var ring_color := Color(1.0, 0.8, 0.1) if gold else Color(0.2, 1.0, 0.4)
	var ring := _ring(house, radius, chim_local + Vector3(0, 0.4, 0), _mat(ring_color, 3.0))
	if gold:
		_sphere(ring, 0.35, Vector3(0, 1.5, 0), _mat(Color(1.0, 0.9, 0.3), 5.0))
		_model(house, "tree-decorated-snow", Vector3(4.6 * sgn, 0.0, 2.6), randf() * 360.0, 2.4)

	houses.append({
		"node": house,
		"ring": ring,
		"chim": pos + chim_local,
		"radius": radius,
		"gold": gold,
		"done": false,
	})


func _spawn_house_simple(pos: Vector3) -> void:
	var gold := randf() < 0.15
	var house := Node3D.new()
	house.position = pos
	add_child(house)

	var h := randf_range(3.0, 4.2)
	var w := 5.0
	var body_colors := [Color(0.75, 0.35, 0.3), Color(0.85, 0.75, 0.55), Color(0.4, 0.55, 0.7),
		Color(0.55, 0.7, 0.5), Color(0.8, 0.6, 0.4)]
	var body_color: Color = body_colors[randi() % body_colors.size()]
	if gold:
		body_color = Color(0.95, 0.75, 0.2)
	_box(house, Vector3(w, h, w), Vector3(0, h * 0.5, 0), _mat(body_color))

	var roof := PrismMesh.new()
	roof.size = Vector3(w + 0.8, 2.2, w + 0.8)
	_add_mesh(house, roof, Vector3(0, h + 1.1, 0), _mat(Color(0.96, 0.97, 1.0)))

	var light := _mat(Color(1.0, 0.85, 0.4), 2.5)
	var front := w * 0.5 + 0.03
	_box(house, Vector3(0.9, 0.9, 0.06), Vector3(-1.4, h * 0.6, front), light)
	_box(house, Vector3(0.9, 0.9, 0.06), Vector3(1.4, h * 0.6, front), light)
	_box(house, Vector3(0.9, 1.8, 0.06), Vector3(0, 0.9, front), _mat(Color(0.35, 0.2, 0.1)))

	var ox := 1.3 if randf() < 0.5 else -1.3
	var top_y := h + 2.9
	_box(house, Vector3(1.4, 2.6, 1.4), Vector3(ox, top_y - 1.3, 0), _mat(Color(0.5, 0.22, 0.18)))
	_box(house, Vector3(1.0, 0.06, 1.0), Vector3(ox, top_y + 0.01, 0), _mat(Color(0.05, 0.05, 0.05)))

	var radius := 1.25 if gold else 1.6
	var ring_color := Color(1.0, 0.8, 0.1) if gold else Color(0.2, 1.0, 0.4)
	var ring := _ring(house, radius, Vector3(ox, top_y + 0.4, 0), _mat(ring_color, 3.0))
	if gold:
		_sphere(ring, 0.3, Vector3(0, 1.4, 0), _mat(Color(1.0, 0.9, 0.3), 4.0))

	houses.append({
		"node": house,
		"ring": ring,
		"chim": pos + Vector3(ox, top_y, 0),
		"radius": radius,
		"gold": gold,
		"done": false,
	})


func _spawn_tree(pos: Vector3) -> void:
	if has_models:
		var tree_name: String = TREES[randi() % TREES.size()]
		scenery.append(_model(self, tree_name, pos, randf() * 360.0, randf_range(2.4, 4.0)))
		return
	var tree := Node3D.new()
	tree.position = pos
	var s := randf_range(0.8, 1.5)
	tree.scale = Vector3(s, s, s)
	add_child(tree)
	_box(tree, Vector3(0.4, 1.0, 0.4), Vector3(0, 0.5, 0), _mat(Color(0.35, 0.22, 0.12)))
	_cone(tree, 1.5, 2.2, Vector3(0, 2.0, 0), _mat(Color(0.1, 0.4, 0.2)))
	_cone(tree, 1.1, 1.8, Vector3(0, 3.2, 0), _mat(Color(0.12, 0.45, 0.22)))
	_cone(tree, 0.7, 1.2, Vector3(0, 4.2, 0), _mat(Color(0.95, 0.97, 1.0)))
	scenery.append(tree)


func _spawn_row(z: float) -> void:
	var lanes := LANES.duplicate()
	lanes.shuffle()
	# 집은 한 줄에 1~2채, 서로 겹치지 않게 두 칸 이상 띄운다
	var used: Array[float] = []
	var first: float = lanes[0]
	used.append(first)
	if randf() < 0.5:
		for i in range(1, lanes.size()):
			var second: float = lanes[i]
			if absf(second - first) >= 12.0:
				used.append(second)
				break
	for lx in used:
		_spawn_house(Vector3(lx + randf_range(-0.8, 0.8), 0.0, z + randf_range(-2.0, 2.0)))
	for i in lanes.size():
		var tx: float = lanes[i]
		var is_free := true
		for lx in used:
			if absf(tx - lx) < 12.0:
				is_free = false
		if is_free and randf() < 0.5:
			_spawn_tree(Vector3(tx + randf_range(-1.5, 1.5), 0.0, z + randf_range(-4.0, 4.0)))
	for side: float in [-1.0, 1.0]:
		for i in 2:
			_spawn_tree(Vector3(side * randf_range(19.0, 34.0), 0.0, z + randf_range(-7.0, 7.0)))
	# 집 줄 사이 빈 곳에 소품
	if has_models:
		for i in 2:
			if randf() < 0.6:
				var prop: Array = PROPS[randi() % PROPS.size()]
				var prop_name: String = prop[0]
				var prop_scale: float = prop[1]
				scenery.append(_model(self, prop_name,
					Vector3(randf_range(-16.0, 16.0), 0.0, z + randf_range(5.5, 7.5)), randf() * 360.0, prop_scale))


# ---------------------------------------------------------------- 진행

func _start_game() -> void:
	state = State.PLAYING
	time_left = GAME_TIME
	score = 0
	combo = 0
	delivered = 0
	t = 0.0
	last_tick = 0
	center_label.text = ""
	_sfx("start")
	_play_music("music_game.mp3")


func _end_game() -> void:
	state = State.OVER
	_sfx("timeup")
	_play_music("music_title.mp3")
	var new_best := score > best
	if new_best:
		best = score
		var f := FileAccess.open(BEST_PATH, FileAccess.WRITE)
		if f:
			f.store_32(best)
	center_label.text = "배달 끝! 메리 크리스마스!\n\n점수 %d\n배달 %d곳\n최고 기록 %d%s\n\nSpace 를 눌러 다시 시작" % [
		score, delivered, best, "  (신기록!)" if new_best else ""]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_SPACE or key == KEY_ENTER:
			match state:
				State.TITLE:
					_start_game()
				State.PLAYING:
					if key == KEY_SPACE:
						_drop_present()
				State.OVER:
					quick_start = true
					get_tree().reload_current_scene()
		elif key == KEY_C:
			cam_view = (cam_view + 1) % CAM_VIEWS.size()
			_show_view_hint()
		elif key == KEY_R:
			cam_height = 0.0
			cam_dist = 0.0
			_show_view_hint()
		elif key == KEY_ESCAPE:
			get_tree().quit()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 1.0, -5.0, 14.0)
			_show_view_hint()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 1.0, -5.0, 14.0)
			_show_view_hint()


func _drop_origin() -> Vector3:
	return sleigh.position + Vector3(0.0, -0.9, 0.0)


func _drop_velocity() -> Vector3:
	return Vector3(vx * 0.5, 0.0, -speed * PRESENT_FWD)


func _predict(target_y: float) -> Vector3:
	var o := _drop_origin()
	var v := _drop_velocity()
	var fall := maxf(o.y - target_y, 0.1)
	var tt := sqrt(2.0 * fall / GRAVITY)
	return Vector3(o.x + v.x * tt, target_y, o.z + v.z * tt)


func _drop_present() -> void:
	if cooldown > 0.0:
		return
	cooldown = DROP_COOLDOWN
	var node := Node3D.new()
	node.position = _drop_origin()
	add_child(node)
	if has_models:
		var present_name: String = PRESENTS[randi() % PRESENTS.size()]
		_model(node, present_name, Vector3(0.0, -0.4, 0.0), 0.0, 1.7)
	else:
		var colors := [Color(0.9, 0.1, 0.15), Color(0.1, 0.6, 0.9), Color(0.15, 0.75, 0.3), Color(0.8, 0.3, 0.9)]
		var c: Color = colors[randi() % colors.size()]
		var ribbon := _mat(Color(1.0, 0.85, 0.2), 0.6)
		_box(node, Vector3(0.8, 0.8, 0.8), Vector3.ZERO, _mat(c, 0.3))
		_box(node, Vector3(0.84, 0.84, 0.2), Vector3.ZERO, ribbon)
		_box(node, Vector3(0.2, 0.84, 0.84), Vector3.ZERO, ribbon)
	_sfx("drop", randf_range(0.9, 1.15))
	presents.append({"node": node, "vel": _drop_velocity(), "landed": false, "life": 3.0})


func _deliver(h: Dictionary) -> void:
	h["done"] = true
	var ring: MeshInstance3D = h["ring"]
	ring.visible = false
	var gold: bool = h["gold"]
	combo = mini(combo + 1, MAX_COMBO)
	var pts := (300 if gold else 100) * combo
	score += pts
	delivered += 1
	if gold:
		time_left += 3.0
	shake = 0.35
	_santa_play("Jump", true)
	_sfx("deliver_gold" if gold else "deliver", 1.0 + 0.04 * (combo - 1))
	if combo >= 3:
		_sfx("jingle", 1.0 + 0.03 * combo)
	var chim: Vector3 = h["chim"]
	_burst(chim, Color(1.0, 0.85, 0.2) if gold else Color(0.3, 1.0, 0.5))
	_popup(chim + Vector3(0, 1.5, 0), ("+%d  +3초" if gold else "+%d") % pts, gold)


func _burst(pos: Vector3, color: Color) -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3(0.18, 0.18, 0.18)
	bit.material = _mat(color, 4.0)
	var p := CPUParticles3D.new()
	p.mesh = bit
	p.amount = 40
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 10.0
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _popup(pos: Vector3, text: String, gold: bool) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.02
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1.0, 0.85, 0.2) if gold else Color(1, 1, 1)
	l.position = pos
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", pos.y + 4.0, 0.9)
	tw.tween_callback(l.queue_free)


func _update_presents(delta: float) -> void:
	for i in range(presents.size() - 1, -1, -1):
		var p: Dictionary = presents[i]
		var node: Node3D = p["node"]
		if p["landed"]:
			var life: float = p["life"]
			life -= delta
			p["life"] = life
			if life <= 0.0:
				node.queue_free()
				presents.remove_at(i)
			continue
		var vel: Vector3 = p["vel"]
		vel.y -= GRAVITY * delta
		p["vel"] = vel
		var prev := node.position
		node.position += vel * delta
		node.rotate_y(delta * 4.0)
		node.rotate_x(delta * 3.0)
		var pos := node.position
		var hit := false
		for h in houses:
			if h["done"]:
				continue
			var chim: Vector3 = h["chim"]
			if prev.y >= chim.y and pos.y < chim.y:
				var radius: float = h["radius"]
				if Vector2(pos.x - chim.x, pos.z - chim.z).length() <= radius:
					_deliver(h)
					hit = true
					break
		if hit:
			node.queue_free()
			presents.remove_at(i)
		elif pos.y <= 0.4:
			node.position.y = 0.4
			p["landed"] = true
			_sfx("miss")
			if state == State.PLAYING:
				combo = 0


func _update_marker() -> void:
	marker.visible = state == State.PLAYING
	if not marker.visible:
		return
	# 가장 가까운 굴뚝 높이에 맞춰 착지점을 보여 준다
	var guess := _predict(6.5)
	var best_d := 6.0
	var target_y := 6.5
	for h in houses:
		if h["done"]:
			continue
		var chim: Vector3 = h["chim"]
		var d := Vector2(guess.x - chim.x, guess.z - chim.z).length()
		if d < best_d:
			best_d = d
			target_y = chim.y
	marker.position = _predict(target_y) + Vector3(0.0, 0.45, 0.0)
	var s := 1.0 + 0.12 * sin(t * 10.0)
	marker.scale = Vector3(s, s, s)


func _process(delta: float) -> void:
	t += delta
	cooldown = maxf(cooldown - delta, 0.0)

	var ix := 0.0
	var iy := 0.0
	if state != State.OVER:
		ix = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) \
			- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		iy = float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) \
			- float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))

	if state == State.PLAYING:
		speed = lerpf(15.0, 27.0, clampf(t / GAME_TIME, 0.0, 1.0))
		time_left -= delta
		var sec := int(ceil(time_left))
		if sec <= 10 and sec != last_tick and time_left > 0.0:
			last_tick = sec
			_sfx("tick")
		if time_left <= 0.0:
			time_left = 0.0
			_end_game()
	elif state == State.OVER:
		speed = lerpf(speed, 8.0, 2.0 * delta)
	else:
		speed = 12.0

	vx = lerpf(vx, ix * 13.0, 7.0 * delta)
	var sp := sleigh.position
	sp.x = clampf(sp.x + vx * delta, -X_LIMIT, X_LIMIT)
	sp.y = clampf(sp.y + iy * 6.0 * delta, Y_MIN, Y_MAX)
	sp.z -= speed * delta
	sleigh.position = sp
	sleigh.rotation.z = lerpf(sleigh.rotation.z, -vx * 0.03, 8.0 * delta)
	sleigh.rotation.x = lerpf(sleigh.rotation.x, iy * 0.15, 6.0 * delta)
	sleigh_model.position.y = sin(t * 3.0) * 0.15
	for i in reindeer.size():
		reindeer[i].position.y = -0.9 + absf(sin(t * 7.0 + i * 1.4)) * 0.22

	# 마을 생성 / 정리
	while spawn_z > sp.z - 150.0:
		_spawn_row(spawn_z)
		spawn_z -= randf_range(12.0, 18.0)
	for i in range(houses.size() - 1, -1, -1):
		var h: Dictionary = houses[i]
		var hn: Node3D = h["node"]
		if hn.position.z > sp.z + 25.0:
			hn.queue_free()
			houses.remove_at(i)
		elif not h["done"]:
			var ring: MeshInstance3D = h["ring"]
			var rs := 1.0 + 0.08 * sin(t * 5.0 + hn.position.z)
			ring.scale = Vector3(rs, 1.0, rs)
	for i in range(scenery.size() - 1, -1, -1):
		if scenery[i].position.z > sp.z + 25.0:
			scenery[i].queue_free()
			scenery.remove_at(i)

	_update_presents(delta)
	_update_marker()

	ground.position = Vector3(0.0, 0.0, sp.z - 100.0)
	snow.position = Vector3(sp.x, 22.0, sp.z - 45.0)
	moon.position = Vector3(-90.0, 75.0, sp.z - 300.0)
	stars.position = Vector3(0.0, 0.0, sp.z)

	# 카메라
	shake = maxf(shake - delta, 0.0)
	var jitter := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake * 0.5
	var tilt := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if tilt != 0.0:
		cam_height = clampf(cam_height + tilt * 8.0 * delta, -3.0, 12.0)
		_show_view_hint()
	var view: Array = CAM_VIEWS[cam_view]
	var k := minf(6.0 * delta, 1.0)
	cam_off = cam_off.lerp(Vector3(float(view[3]), float(view[1]) + cam_height, float(view[2]) + cam_dist), k)
	cam_look = cam_look.lerp(Vector2(float(view[4]), float(view[5])), k)
	cam.position = Vector3(sp.x * 0.85 + cam_off.x, sp.y + cam_off.y, sp.z + cam_off.z) + jitter
	cam.look_at(Vector3(sp.x * 0.9, sp.y + cam_look.x, sp.z + cam_look.y), Vector3.UP)
	view_hint = maxf(view_hint - delta, 0.0)
	view_label.visible = view_hint > 0.0

	# HUD
	var playing := state == State.PLAYING
	score_label.visible = playing
	time_label.visible = playing
	combo_label.visible = playing
	if playing:
		score_label.text = "점수 %d" % score
		time_label.text = "%d" % int(ceil(time_left))
		time_label.modulate = Color(1.0, 0.35, 0.3) if time_left <= 10.0 else Color(1, 1, 1)
		combo_label.text = ("콤보 x%d" % combo) if combo > 1 else ""
