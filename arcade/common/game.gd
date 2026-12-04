extends Node3D
## 모든 미니게임의 바탕.
## 화면 흐름(제목 → 진행 → 결과), HUD, 일시정지, 효과, 하늘과 눈밭, 모델 불러오기를 맡는다.
## 게임은 `extends "res://common/game.gd"` 로 상속하고 아래 "게임이 채우는 함수"만 만든다.

enum Phase { TITLE, PLAYING, OVER }

const UI := preload("res://common/ui.gd")
const MODEL_DIR := "res://assets/models/"
const TEX_DIR := "res://assets/textures/"
const GOLD := Color(1.0, 0.84, 0.3)
const ICE := Color(0.66, 0.9, 1.0)
const RED := Color(1.0, 0.42, 0.38)
const GREEN := Color(0.45, 1.0, 0.6)
const WHITE := Color(1, 1, 1)
## 결과 화면이 뜬 뒤 이 시간(초) 동안은 "다시 하기"를 받지 않는다(연타하다 결과를 넘겨 버리지 않게).
const OVER_WAIT := 1.2
const TREES := ["tree-snow-a", "tree-snow-b", "tree-snow-c"]
const PRESENTS := ["present-a-cube", "present-a-round", "present-a-rectangle",
	"present-b-cube", "present-b-round", "present-b-rectangle"]
const GIFT_COLORS := [Color(0.86, 0.12, 0.16), Color(0.1, 0.62, 0.3), Color(0.16, 0.42, 0.9),
	Color(0.95, 0.72, 0.15), Color(0.62, 0.25, 0.8), Color(0.95, 0.45, 0.6)]
# 오두막 부품: [모델, x, y, z, 회전(도)] - 칸 단위(1칸 = 3)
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
# 하늘·빛 프리셋. "sky" 는 common/sky.gdshader 의 값(비우면 밤하늘 기본값)
const SKIES := {
	"night": {
		"sky": {},
		"ambient": Color(0.5, 0.56, 0.85), "ambient_e": 0.6,
		"sun": Color(0.72, 0.8, 1.0), "sun_e": 1.15, "sun_rot": Vector3(-42.0, -70.0, 0.0),
		"fog": Color(0.1, 0.14, 0.3), "fog_d": 0.009, "moon": true,
	},
	"dusk": {
		"sky": {
			"top_color": Vector3(0.07, 0.06, 0.22), "horizon_color": Vector3(0.95, 0.5, 0.38),
			"below_color": Vector3(0.3, 0.2, 0.28), "star_amount": 0.5, "aurora_amount": 0.0,
			"cloud_amount": 0.55, "cloud_color": Vector3(1.0, 0.62, 0.5),
			"sun_dir": Vector3(-0.45, 0.1, -0.88), "sun_color": Vector3(1.0, 0.55, 0.25),
			"rock_far": Vector3(0.5, 0.32, 0.42), "snow_far": Vector3(0.95, 0.62, 0.55),
			"rock_mid": Vector3(0.3, 0.2, 0.36), "snow_mid": Vector3(1.0, 0.72, 0.62),
			"rock_near": Vector3(0.16, 0.12, 0.26), "snow_near": Vector3(0.55, 0.4, 0.5),
		},
		"ambient": Color(0.75, 0.6, 0.78), "ambient_e": 0.7,
		"sun": Color(1.0, 0.7, 0.5), "sun_e": 1.3, "sun_rot": Vector3(-24.0, -55.0, 0.0),
		"fog": Color(0.5, 0.3, 0.36), "fog_d": 0.006, "moon": false,
	},
	"day": {
		"sky": {
			"top_color": Vector3(0.1, 0.3, 0.72), "horizon_color": Vector3(0.6, 0.78, 0.98),
			"below_color": Vector3(0.7, 0.8, 0.92), "star_amount": 0.0, "aurora_amount": 0.0,
			"cloud_amount": 0.8, "cloud_color": Vector3(1.0, 1.0, 1.0),
			"sun_dir": Vector3(0.4, 0.55, -0.73), "sun_color": Vector3(1.0, 0.95, 0.8),
			"rock_far": Vector3(0.45, 0.55, 0.75), "snow_far": Vector3(0.85, 0.92, 1.0),
			"rock_mid": Vector3(0.3, 0.4, 0.6), "snow_mid": Vector3(0.95, 0.97, 1.0),
			"rock_near": Vector3(0.2, 0.3, 0.42), "snow_near": Vector3(0.75, 0.85, 0.95),
		},
		"ambient": Color(0.72, 0.84, 1.0), "ambient_e": 0.7,
		"sun": Color(1.0, 0.96, 0.88), "sun_e": 1.1, "sun_rot": Vector3(-48.0, -40.0, 0.0),
		"fog": Color(0.7, 0.82, 0.96), "fog_d": 0.004, "moon": false,
	},
	"indoor": {
		"bg": Color(0.05, 0.03, 0.04),
		"ambient": Color(1.0, 0.82, 0.66), "ambient_e": 0.55,
		"sun": Color(1.0, 0.9, 0.78), "sun_e": 0.9, "sun_rot": Vector3(-58.0, -25.0, 0.0),
		"fog": Color(0.1, 0.05, 0.05), "fog_d": 0.0, "moon": false,
	},
}

# ---- 껍데기(main.gd)가 넣어 주는 값
var shell: Node
var id := ""
var info := {}
var quick := false      # 제목 화면을 건너뛰고 바로 시작
var backdrop := false   # 메뉴 배경으로만 쓸 때: HUD·입력 없음
var auto := false       # 자동 플레이(검증용)

# ---- 게임이 읽고 쓰는 값
var phase := Phase.TITLE
var paused := false
var score := 0
var t := 0.0            # 진행 시간(초). 진행 중에만 흐른다
var clock := 0.0        # 화면이 뜬 뒤 계속 흐르는 시간(배경 움직임용)
var how := ""           # 제목 화면에 보일 설명(여러 줄)
var music_file := "music_game.mp3"
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var snow: CPUParticles3D
var ground: MeshInstance3D
var moon: MeshInstance3D
var moon_offset := Vector3(-90.0, 78.0, -300.0)
var snow_mat: StandardMaterial3D
var font: Font
var lbl_left: Label
var lbl_center: Label
var lbl_right: Label

var _scenes := {}
var _mats := {}
var _soft_dot: GradientTexture2D
var _shake := 0.0
var _flash_a := 0.0
var _banner_t := 0.0
var _hint_t := 0.0
var _over_clock := 0.0
var _over_ready := true
var _layer: CanvasLayer
var _flash: ColorRect
var _dim: ColorRect
var _pills: Array[Control] = []
var _banner: Label
var _hint: Label
var _box: PanelContainer
var _box_title: Label
var _box_body: Label
var _box_foot: Label


# ================================================================ 게임이 채우는 함수

## 세계를 만든다. 제목 화면 뒤에도 보인다. how(설명)와 music_file 도 여기서 정한다.
func _setup() -> void:
	pass


## 게임이 시작되는 순간 한 번.
func _begin() -> void:
	pass


## 진행 중 매 프레임.
func _tick(_delta: float) -> void:
	pass


## 제목·결과 화면을 포함해 항상 매 프레임(배경 움직임, 카메라 등).
func _idle(_delta: float) -> void:
	pass


## 진행 중 들어온 입력(키·마우스).
func _input_game(_event: InputEvent) -> void:
	pass


## 자동 플레이: auto 가 켜져 있으면 _tick 앞에서 매 프레임 불린다.
func _auto_play(_delta: float) -> void:
	pass


# ================================================================ 흐름

func _ready() -> void:
	font = shell.font if shell else SystemFont.new()
	if not backdrop:
		_build_hud()
	_setup()
	if backdrop:
		return
	if quick:
		start()
	else:
		var b: int = shell.best(id) if shell else 0
		var body := how
		if b > 0:
			body += "\n\n최고 기록  %d" % b
		_show_box(str(info.get("name", "게임")), body, "Space 시작   ·   Esc 메뉴")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## 제목 화면에서 게임을 시작한다.
func start() -> void:
	if phase == Phase.PLAYING:
		return
	phase = Phase.PLAYING
	score = 0
	t = 0.0
	_hide_box()
	sfx("start")
	if shell:
		# 곡은 껍데기의 게임 목록 표(music)에서 정한다. 표에 없으면 music_file.
		shell.play_music(str(info.get("music", music_file)))
	_begin()


## 게임을 끝내고 결과 화면을 띄운다. lines: 결과에 덧붙일 줄들.
func finish(lines: Array = [], headline := "게임 끝!", good := false) -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.OVER
	_over_clock = clock
	_hint_t = 0.0   # 진행 중에 띄운 작은 안내가 결과 화면에 남지 않게
	var new_best: bool = shell.submit_score(id, score) if shell else false
	var b: int = shell.best(id) if shell else score
	sfx("win" if (good or new_best) else "timeup")
	var body := "점수  %d%s\n최고 기록  %d" % [score, "   신기록!" if new_best else "", b]
	if lines.size() > 0:
		body += "\n"
		for line in lines:
			body += "\n" + str(line)
	_show_box(headline, body, "Space 다시 하기   ·   Esc 메뉴")
	_over_ready = false
	_box_foot.modulate.a = 0.25   # 입력을 받을 때까지는 흐리게


func set_paused(on: bool) -> void:
	paused = on
	Engine.time_scale = 0.0 if on else 1.0
	if shell:
		shell.pause_music(on)
	if on:
		_show_box("일시정지", "", "P 또는 Esc 계속하기   ·   R 처음부터   ·   Q 메뉴로", ICE)
	else:
		_hide_box()


func _unhandled_input(event: InputEvent) -> void:
	if backdrop:
		return
	var go := false
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if paused:
			if key == KEY_P or key == KEY_ESCAPE or key == KEY_SPACE:
				set_paused(false)
			elif key == KEY_R:
				shell.restart_game()
			elif key == KEY_Q:
				shell.show_menu()
			return
		if key == KEY_ESCAPE:
			if phase == Phase.PLAYING:
				set_paused(true)
			else:
				shell.show_menu()
			return
		if key == KEY_P and phase == Phase.PLAYING:
			set_paused(true)
			return
		go = key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		go = not paused
	if paused:
		return
	if phase == Phase.TITLE:
		if go:
			start()
	elif phase == Phase.OVER:
		if go and clock - _over_clock > OVER_WAIT:
			shell.restart_game()
	else:
		_input_game(event)


func _process(delta: float) -> void:
	if paused:
		return
	clock += delta
	if phase == Phase.PLAYING:
		t += delta
		if auto:
			_auto_play(delta)
		if phase == Phase.PLAYING:
			_tick(delta)
	_idle(delta)
	if cam:
		_shake = maxf(_shake - delta, 0.0)
		cam.h_offset = randf_range(-1.0, 1.0) * _shake * 0.4
		cam.v_offset = randf_range(-1.0, 1.0) * _shake * 0.4
		if moon:
			moon.global_position = cam.global_position + moon_offset
	if backdrop:
		return
	_flash_a = maxf(_flash_a - delta * 1.4, 0.0)
	_flash.color.a = _flash_a
	_banner_t = maxf(_banner_t - delta, 0.0)
	_banner.visible = _banner_t > 0.0
	_banner.modulate.a = clampf(_banner_t * 2.5, 0.0, 1.0)
	_hint_t = maxf(_hint_t - delta, 0.0)
	_hint.visible = _hint_t > 0.0
	if phase == Phase.OVER and not _over_ready and clock - _over_clock > OVER_WAIT:
		_over_ready = true
		_box_foot.modulate.a = 1.0
	var playing := phase == Phase.PLAYING
	for p in _pills:
		var l: Label = p.get_child(0)
		p.visible = playing and l.text != ""


# ================================================================ 화면 글자

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1.0, 0.15, 0.1, 0.0)
	_layer.add_child(_flash)
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = Color(0.0, 0.02, 0.1, 0.42)
	_dim.visible = false
	_layer.add_child(_dim)

	# 위쪽 알약 3개: 왼쪽(점수) · 가운데(시간 등) · 오른쪽(목숨·콤보 등)
	var a := UI.pill(font, 28)
	var b := UI.pill(font, 38)
	var c := UI.pill(font, 28)
	lbl_left = a[1]
	lbl_center = b[1]
	lbl_right = c[1]
	var pl: Control = a[0]
	var pc: Control = b[0]
	var pr: Control = c[0]
	pl.position = Vector2(20.0, 16.0)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pc.offset_top = 14.0
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pr.offset_right = -20.0
	pr.offset_left = -20.0
	pr.offset_top = 16.0
	pr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	for p: Control in [pl, pc, pr]:
		p.visible = false
		_layer.add_child(p)
		_pills.append(p)

	_banner = UI.label(font, 40, WHITE, 12)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 98.0
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.visible = false
	_layer.add_child(_banner)

	_hint = UI.label(font, 22, WHITE, 8)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 24.0
	_hint.offset_top = -50.0
	_hint.offset_bottom = -16.0
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.visible = false
	_layer.add_child(_hint)

	# 가운데 안내 상자: 제목 · 결과 · 일시정지
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel",
		UI.style(Color(0.03, 0.06, 0.18, 0.86), 30, Color(0.66, 0.9, 1.0, 0.55), 2, 34))
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 14)
	_box.add_child(v)
	_box_title = UI.label(font, 54, GOLD, 12)
	_box_body = UI.label(font, 26, WHITE, 6)
	_box_foot = UI.label(font, 22, ICE, 6)
	for l: Label in [_box_title, _box_body, _box_foot]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_box.visible = false
	_layer.add_child(_box)


func _show_box(title_text: String, body: String, foot: String, color := GOLD) -> void:
	_box_title.text = title_text
	_box_title.add_theme_color_override("font_color", color)
	_box_body.text = body
	_box_body.visible = body != ""
	_box_foot.text = foot
	_box_foot.modulate.a = 1.0
	_box.visible = true
	_dim.visible = true
	# 내용이 바뀌면 다시 가운데에 놓이도록 크기를 초기화한다
	_box.size = Vector2.ZERO
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func _hide_box() -> void:
	_box.visible = false
	_dim.visible = false


## 위쪽 표시를 한 번에 바꾼다. 빈 글자는 그 칸을 숨긴다.
func set_hud(left: String, center := "", right := "") -> void:
	lbl_left.text = left
	lbl_center.text = center
	lbl_right.text = right


func hearts(n: int, total: int) -> String:
	return "♥".repeat(maxi(n, 0)) + "♡".repeat(maxi(total - n, 0))


## 화면 위쪽에 잠깐 뜨는 큰 알림.
func banner(text: String, color := WHITE, secs := 1.6) -> void:
	if backdrop:
		return
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_t = secs


## 왼쪽 아래에 잠깐 뜨는 작은 안내.
func hint(text: String, secs := 3.0) -> void:
	if backdrop:
		return
	_hint.text = text
	_hint_t = secs


func shake(amount := 0.35) -> void:
	_shake = maxf(_shake, amount)


func flash(color := Color(1.0, 0.15, 0.1), alpha := 0.4) -> void:
	if backdrop:
		return
	_flash.color = Color(color.r, color.g, color.b, alpha)
	_flash_a = alpha


# ================================================================ 입력 도우미

func axis_x() -> float:
	return float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) \
		- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))


func axis_y() -> float:
	return float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) \
		- float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))


## 마우스가 가리키는, 높이 y 인 수평면 위의 점.
func mouse_on_plane(y := 0.0) -> Vector3:
	var mp := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(mp)
	var d := cam.project_ray_normal(mp)
	if absf(d.y) < 0.0001:
		return Vector3(o.x, y, o.z)
	return o + d * ((y - o.y) / d.y)


# ================================================================ 소리

func sfx(sfx_name: String, pitch := 1.0, vol_db := 0.0) -> void:
	if shell and not backdrop:
		shell.sfx(sfx_name, pitch, vol_db)


# ================================================================ 세계 만들기

## 하늘·빛·안개·후처리. preset: "night" | "dusk" | "day" | "indoor"
## opts: fog_d(안개 짙기), shadow_dist(그림자 거리), ssao(bool)
func make_world(preset := "night", opts := {}) -> void:
	var p: Dictionary = SKIES[preset]
	env = Environment.new()
	if p.has("bg"):
		env.background_mode = Environment.BG_COLOR
		env.background_color = p["bg"]
	else:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://common/sky.gdshader") as Shader
		var params: Dictionary = p["sky"]
		for k: String in params:
			sm.set_shader_parameter(k, params[k])
		var sky := Sky.new()
		sky.sky_material = sm
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = p["ambient"]
	env.ambient_light_energy = p["ambient_e"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var fog_d: float = opts.get("fog_d", p["fog_d"])
	if fog_d > 0.0:
		env.fog_enabled = true
		env.fog_light_color = p["fog"]
		env.fog_density = fog_d
		env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	if opts.get("ssao", true):
		env.ssao_enabled = true
		env.ssao_radius = 1.5
		env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = p["sun_rot"]
	sun.light_color = p["sun"]
	sun.light_energy = p["sun_e"]
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = float(opts.get("shadow_dist", 120.0))
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)

	if p["moon"]:
		var moon_mat := mat(Color(1.0, 0.97, 0.82), 2.2)
		moon_mat.disable_fog = true
		moon = sphere(self, 11.0, moon_offset, moon_mat)
		(moon.mesh as SphereMesh).radial_segments = 32
		(moon.mesh as SphereMesh).rings = 16
		var halo_mat := glow_mat(Color(0.75, 0.82, 1.0, 0.28))
		halo_mat.disable_fog = true
		var halo := QuadMesh.new()
		halo.size = Vector2(110.0, 110.0)
		add_mesh(moon, halo, Vector3.ZERO, halo_mat)


## 눈밭. 반환한 ground 를 움직이면 무늬는 제자리에 남는다(세계 좌표 무늬).
func make_ground(size := Vector2(1200.0, 1200.0), color := Color(0.9, 0.94, 1.0)) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	ground = add_mesh(self, pm, Vector3.ZERO, snow_material(color))
	return ground


func snow_material(color := Color(0.9, 0.94, 1.0)) -> StandardMaterial3D:
	if snow_mat and snow_mat.albedo_color == color:
		return snow_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.normal_enabled = true
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	if ResourceLoader.exists(TEX_DIR + "snow_floor_nor_gl_2k.jpg"):
		m.normal_texture = load(TEX_DIR + "snow_floor_nor_gl_2k.jpg") as Texture2D
		m.normal_scale = 0.55
		m.roughness_texture = load(TEX_DIR + "snow_floor_rough_2k.jpg") as Texture2D
		m.roughness = 0.9
		m.uv1_scale = Vector3(0.05, 0.05, 0.05)
	else:
		var bumps := FastNoiseLite.new()
		bumps.frequency = 0.02
		var bump_tex := NoiseTexture2D.new()
		bump_tex.noise = bumps
		bump_tex.seamless = true
		bump_tex.as_normal_map = true
		bump_tex.bump_strength = 5.0
		m.normal_texture = bump_tex
		m.normal_scale = 0.6
		m.roughness = 0.7
		m.uv1_scale = Vector3(0.03, 0.03, 0.03)
	if snow_mat == null:
		snow_mat = m
	return m


## 반짝이는 얼음(호수·빙판) 재질.
func ice_material(color := Color(0.16, 0.3, 0.5)) -> StandardMaterial3D:
	var m := mat(color, 0.0, 0.08)
	m.metallic = 0.5
	m.emission_enabled = true
	m.emission = Color(color.r * 0.3, color.g * 0.4, color.b * 0.5)
	return m


## 내리는 눈. 반환한 snow 의 position 을 옮기면 눈 내리는 곳이 따라온다.
func make_snow(amount := 900, extents := Vector3(28.0, 1.0, 28.0), pos := Vector3(0.0, 18.0, 0.0)) -> CPUParticles3D:
	var flake := QuadMesh.new()
	flake.size = Vector2(0.2, 0.2)
	flake.material = glow_mat(Color(1, 1, 1, 0.9))
	snow = CPUParticles3D.new()
	snow.mesh = flake
	snow.amount = amount
	snow.scale_amount_min = 0.45
	snow.scale_amount_max = 1.1
	snow.lifetime = 5.0
	snow.preprocess = 5.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = extents
	snow.direction = Vector3(0.2, -1.0, 0.0)
	snow.spread = 10.0
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 3.0
	snow.initial_velocity_max = 5.0
	snow.position = pos
	add_child(snow)
	return snow


func make_cam(pos: Vector3, look: Vector3, fov := 60.0) -> Camera3D:
	cam = Camera3D.new()
	cam.fov = fov
	cam.far = 700.0
	add_child(cam)
	cam.position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	return cam


# ================================================================ 재질과 도형

## 색 재질. emission 이 0보다 크면 그만큼 스스로 빛난다. 같은 값은 한 번만 만든다.
func mat(color: Color, emission := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


## 같은 색 재질을 여러 번 쓸 때: 한 번 만든 것을 돌려쓴다(고치면 모두 바뀐다).
func shared_mat(color: Color, emission := 0.0, rough := 0.9) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emission, rough]
	if not _mats.has(key):
		_mats[key] = mat(color, emission, rough)
	return _mats[key]


func _dot_tex() -> GradientTexture2D:
	if _soft_dot == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 1))
		grad.set_color(1, Color(1, 1, 1, 0))
		_soft_dot = GradientTexture2D.new()
		_soft_dot.gradient = grad
		_soft_dot.fill = GradientTexture2D.FILL_RADIAL
		_soft_dot.fill_from = Vector2(0.5, 0.5)
		_soft_dot.fill_to = Vector2(0.5, 0.0)
		_soft_dot.width = 64
		_soft_dot.height = 64
	return _soft_dot


## 부드럽게 번지는 빛 점(항상 카메라를 본다). 눈송이·불빛 번짐·반짝이에 쓴다.
func glow_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _dot_tex()
	m.albedo_color = color
	return m


func add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return add_mesh(parent, bm, pos, material)


func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 20
	sm.rings = 10
	return add_mesh(parent, sm, pos, material)


func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, top_radius := -1.0) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 24
	return add_mesh(parent, cm, pos, material)


func cone(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	return cylinder(parent, radius, height, pos, material, 0.0)


## 눕혀 놓은 고리(도넛).
func ring(parent: Node3D, radius: float, pos: Vector3, material: Material, thickness := 0.12) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = radius - thickness
	tm.outer_radius = radius + thickness
	tm.rings = 32
	tm.ring_segments = 8
	return add_mesh(parent, tm, pos, material)


## 빛 번짐 점 하나.
func glow(parent: Node3D, pos: Vector3, size: float, color: Color) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return add_mesh(parent, q, pos, glow_mat(color))


func omni(parent: Node3D, pos: Vector3, color: Color, energy := 2.0, reach := 8.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.position = pos
	parent.add_child(l)
	return l


func label3d(parent: Node3D, text: String, pos: Vector3, px := 64, color := WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = px
	l.outline_size = int(px * 0.25)
	l.pixel_size = 0.02
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color
	l.position = pos
	parent.add_child(l)
	return l


# ================================================================ 모델

## assets/models 의 glb 를 붙인다. 없으면 빈 노드. 대부분의 모델은 +Z 가 앞이다.
func model(parent: Node3D, model_name: String, pos := Vector3.ZERO, rot_deg := 0.0, s := 1.0) -> Node3D:
	if not _scenes.has(model_name):
		var path := MODEL_DIR + model_name + ".glb"
		_scenes[model_name] = load(path) if ResourceLoader.exists(path) else null
	var packed: PackedScene = _scenes[model_name] as PackedScene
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


## 뼈대가 있는 산타(santa-claus). s=1 일 때 어깨까지 약 2.4, 모자 끝까지 약 2.8 (발이 원점).
## 동작: "Idle" "Walk" "Sprint" "Jump" "Grounded"
func santa(parent: Node3D, pos := Vector3.ZERO, rot_deg := 0.0, s := 1.0) -> Node3D:
	var node := model(parent, "santa-claus", pos, rot_deg, s)
	play_anim(node, "Idle")
	return node


## 모델 안의 동작을 튼다. then 이 있으면 끝난 뒤 그 동작으로 이어진다(speed 는 이어지는 동작에도 남는다).
func play_anim(node: Node3D, anim: String, then := "", speed := 1.0) -> void:
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var full := "Armature|" + anim
	if not ap.has_animation(full):
		return
	if then == "":
		ap.get_animation(full).loop_mode = Animation.LOOP_LINEAR
	else:
		ap.get_animation(full).loop_mode = Animation.LOOP_NONE
	if ap.current_animation == full and then == "":
		ap.speed_scale = speed
		return
	ap.speed_scale = speed
	ap.play(full, 0.15)
	if then != "":
		ap.get_animation("Armature|" + then).loop_mode = Animation.LOOP_LINEAR
		ap.queue("Armature|" + then)


## 모델 안에서 이름이 mesh_name 인 덩어리만 보이게 한다. (santa.glb: "Santa" / "Bag")
func show_only(node: Node3D, mesh_name: String) -> void:
	for m in node.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = m.name == mesh_name


## 리본 달린 선물 상자(크기·색 자유). 원점이 상자 한가운데.
func gift(parent: Node3D, size: Vector3, pos: Vector3, color: Color, ribbon := Color(1.0, 0.86, 0.3)) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	box(n, size, Vector3.ZERO, shared_mat(color, 0.0, 0.55))
	var rm := shared_mat(ribbon, 0.3, 0.4)
	box(n, Vector3(size.x * 1.02, size.y * 1.02, minf(size.z * 0.18, 0.5)), Vector3.ZERO, rm)
	box(n, Vector3(minf(size.x * 0.18, 0.5), size.y * 1.02, size.z * 1.02), Vector3.ZERO, rm)
	var k := minf(minf(size.x, size.z) * 0.16, 0.4)
	for sgn: float in [-1.0, 1.0]:
		var loop := sphere(n, k, Vector3(sgn * k * 0.9, size.y * 0.5 + k * 0.5, 0.0), rm)
		loop.scale = Vector3(1.0, 0.7, 0.6)
	return n


## 오두막 한 채(가로 6 · 세로 약 4 · 높이 약 7.4). 굴뚝 꼭대기는 (±2.11, 6.81, 0).
func house(parent: Node3D, pos: Vector3, flip := false, lit := true) -> Node3D:
	var h := Node3D.new()
	h.position = pos
	parent.add_child(h)
	var kit := Node3D.new()
	kit.scale = Vector3(3.0, 3.0, 3.0)
	if flip:
		kit.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	h.add_child(kit)
	for part: Array in HOUSE_PARTS:
		model(kit, str(part[0]), Vector3(float(part[1]), float(part[2]), float(part[3])), float(part[4]))
	sphere(kit, 0.09, Vector3(-1.3, 1.42, 0.9), shared_mat(Color(1.0, 0.8, 0.4), 6.0))
	glow(kit, Vector3(-1.3, 1.42, 0.9), 1.1, Color(1.0, 0.7, 0.35, 0.55))
	if lit:
		var sgn := -1.0 if flip else 1.0
		omni(h, Vector3(-3.6 * sgn, 4.0, 3.2 * sgn), Color(1.0, 0.72, 0.4), 2.5, 10.0)
		omni(h, Vector3(0.0, 1.8, 4.2 * sgn), Color(1.0, 0.6, 0.3), 1.6, 7.0)
	return h


## 눈 덮인 나무 한 그루. size 1 이면 높이 약 6.
func tree(parent: Node3D, pos: Vector3, size := 1.0, decorated := false) -> Node3D:
	var tree_name: String = "tree-decorated-snow" if decorated else str(TREES[randi() % TREES.size()])
	return model(parent, tree_name, pos, randf() * 360.0, randf_range(2.6, 3.6) * size)


## 가운데를 비워 두고 둘레에 나무를 뿌린다(배경 숲).
func forest(parent: Node3D, center: Vector3, r_in: float, r_out: float, count: int, size := 1.3) -> void:
	for i in count:
		var ang := randf() * TAU
		var r := sqrt(randf_range(r_in * r_in, r_out * r_out))
		tree(parent, center + Vector3(cos(ang) * r, 0.0, sin(ang) * r), size * randf_range(0.8, 1.4))


# ================================================================ 효과

## 사방으로 튀는 빛 조각.
func burst(pos: Vector3, color: Color, amount := 30, speed := 8.0) -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3(0.16, 0.16, 0.16)
	bit.material = mat(color, 4.0)
	var p := CPUParticles3D.new()
	p.mesh = bit
	p.amount = amount
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## 떠오르며 사라지는 글자(점수 등).
func popup(pos: Vector3, text: String, color := WHITE, px := 96) -> void:
	var l := label3d(self, text, pos, px, color)
	l.no_depth_test = true
	var tw := create_tween()
	tw.tween_property(l, "position:y", pos.y + 2.5, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	# 테두리도 함께 옅어져야 글자가 회색으로 죽어 보이지 않는다
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


## 점수를 더하고, pos 를 주면 그 자리에 "+점수" 를 띄운다.
func add_score(points: int, pos = null, color := WHITE, px := 96) -> void:
	score += points
	if pos != null:
		popup(pos, "+%d" % points, color, px)
