extends Node3D
## 산타의 선물 배달 - 오락실에 끼운 판(원본: C:\santa\main.gd).
## 씬 전체를 코드로 생성한다. 조작: A/D(←/→) 좌우, W/S(↑/↓) 고도, Space 선물 투하.
## 원본과 다른 점: 끝내기·다시 시작·소리 끄기·최고 기록·설정 저장·음악 재생을 오락실 껍데기(shell)에 맡긴다.

enum State { TITLE, PLAYING, OVER }

# ---- 오락실 껍데기와의 약속
var shell: Node
var id := "g11_delivery"
var info := {}
var quick := false      # 제목 화면을 건너뛰고 바로 시작
var auto := false       # 자동 플레이(검증용)
var phase: int:         # 0 제목 · 1 진행 · 2 결과
	get:
		return int(state)

const GRAVITY := 22.0
const GAME_TIME := 75.0
const LANES := [-12.0, -6.0, 0.0, 6.0, 12.0]
const X_LIMIT := 15.0
const Y_MIN := 9.0
const Y_MAX := 14.0
const DROP_COOLDOWN := 0.3
const PRESENT_FWD := 0.55
const MAX_COMBO := 10
const OVER_WAIT := 1.2      # 결과 화면에서 다시 시작을 받기까지 기다리는 시간(초)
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

# 게임 중 배경음악: [이름, 파일]
const MUSIC_TRACKS := [
	["It's Snowtime", "music_game.mp3"],
	["Cheerful Christmas Time", "music_cheerful.mp3"],
	["Jingle Bells", "music_title.mp3"],
]
const SKY_SHADER := "
shader_type sky;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float ridge(float x, float seed) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 6; i++) {
		v += amp * (1.0 - abs(2.0 * noise(vec2(x, seed + float(i) * 17.0)) - 1.0));
		x *= 2.07;
		amp *= 0.5;
	}
	return v;
}

// 먼 설산 한 겹: 능선 아래를 바위·눈·달빛 받는 비탈로 칠한다
vec3 range(vec3 col, float a, float e, float freq, float seed, float base, float amp,
		vec3 rock, vec3 snow, vec3 mist, float snow_line) {
	float x = a * freq;
	float h = base + amp * ridge(x, seed);
	float rel = clamp(e / max(h, 0.001), 0.0, 1.0);
	// 봉우리에서 비스듬히 내려오는 비탈 면
	float xs = x + (h - e) * freq * 1.3;
	float slope = ridge(xs + 0.05, seed) - ridge(xs - 0.05, seed);
	float lit = clamp(0.5 + slope * 4.5, 0.0, 1.0);
	float grain = noise(vec2(x * 9.0 + e * 40.0, e * 70.0 + seed));
	float sn = smoothstep(snow_line - 0.12, snow_line + 0.12, rel + (grain - 0.5) * 0.35 + (lit - 0.5) * 0.2);
	vec3 c = mix(rock * (0.75 + 0.5 * grain), snow, sn) * (0.45 + 0.85 * lit);
	c = mix(mist, c, smoothstep(0.0, 0.55, rel) * 0.85 + 0.1);
	return mix(col, c, smoothstep(h, h - 0.0025, e));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 top = vec3(0.006, 0.012, 0.06);
	vec3 horizon = vec3(0.13, 0.2, 0.46);
	vec3 col = mix(horizon, top, pow(clamp(d.y, 0.0, 1.0), 0.42));
	if (d.y < 0.0) {
		col = mix(horizon, vec3(0.04, 0.06, 0.15), clamp(-d.y * 2.0 - 0.15, 0.0, 1.0));
	}
	float a = atan(d.x, -d.z);
	// 별: 칸마다 하나씩, 크기와 깜빡임이 제각각
	vec2 g = vec2(a, asin(clamp(d.y, -1.0, 1.0))) * 70.0;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float r = hash(id);
	vec2 off = (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.7;
	float size = 0.04 + 0.09 * hash(id + 1.3);
	float tw = 0.65 + 0.35 * sin(TIME * (1.0 + r * 3.0) + r * 40.0);
	float star = step(0.8, r) * smoothstep(size, 0.0, length(f - off)) * tw;
	col += vec3(1.0, 0.97, 0.88) * star * smoothstep(0.03, 0.3, d.y) * 1.6;
	// 오로라: 진행 방향 하늘에 일렁이는 초록·보라 커튼
	float wave = sin(a * 3.0 + noise(vec2(a * 2.0, TIME * 0.05)) * 4.0 + TIME * 0.08);
	float hc = 0.33 + 0.07 * wave;
	float curtain = exp(-pow((d.y - hc) / 0.11, 2.0));
	float rays = 0.35 + 0.65 * noise(vec2(a * 30.0, TIME * 0.15));
	float front = smoothstep(1.7, 0.5, abs(a));
	vec3 aur = mix(vec3(0.1, 0.95, 0.5), vec3(0.5, 0.25, 0.9), smoothstep(-0.05, 0.14, d.y - hc));
	col += aur * curtain * rays * front * 0.38;
	// 지평선의 설산: 먼 겹일수록 옅고 푸르게, 가까운 겹은 짙은 숲 언덕
	float e = d.y / max(length(d.xz), 0.001);
	if (e > -0.03 && e < 0.4) {
		col = range(col, a, e, 2.2, 11.0, 0.035, 0.13, vec3(0.13, 0.19, 0.42), vec3(0.42, 0.52, 0.82), horizon, 0.5);
		col = range(col, a, e, 3.6, 47.0, 0.02, 0.09, vec3(0.08, 0.12, 0.3), vec3(0.6, 0.7, 0.95), horizon * 0.9, 0.58);
		col = range(col, a, e, 6.0, 83.0, 0.008, 0.04, vec3(0.06, 0.1, 0.24), vec3(0.3, 0.4, 0.68), horizon * 0.85, 0.62);
	}
	COLOR = col;
}
"
# 구간: [이름, 시작 시각(초), 안개 색, 안개 짙기, 장애물 간격(최소, 최대), 눈발 빠르기]
const STAGES := [
	["1구간 · 고요한 마을", 0.0, Color(0.1, 0.14, 0.3), 0.009, Vector2(45.0, 60.0), 1.0],
	["2구간 · 올빼미 숲", 25.0, Color(0.07, 0.17, 0.24), 0.012, Vector2(30.0, 42.0), 1.4],
	["3구간 · 눈보라 고개", 50.0, Color(0.3, 0.34, 0.46), 0.017, Vector2(20.0, 30.0), 2.4],
]
# 꾸밈 버전: [이름, 1번 실사 눈 바닥, 2번 AI 썰매, 4번 디테일(연기·등불 빛·연못)]
const STYLE_VERSIONS := [
	["전부 적용 (1+2+4)", true, true, true],
	["1번만: 실사 눈 바닥", true, false, false],
	["2번만: AI 썰매", false, true, false],
	["4번만: 연기·등불 빛·연못", false, false, true],
	["원래대로 (모두 끔)", false, false, false],
]
# 시점: [이름, 카메라 높이, 뒤쪽 거리, 옆 거리, 바라보는 높이, 바라보는 앞쪽 거리]
const CAM_VIEWS := [
	["기본", 3.5, 11.5, 0.0, -4.0, -12.0],
	["높게", 8.0, 10.0, 0.0, -5.0, -12.0],
	["내려다보기", 15.0, 5.0, 0.0, -6.0, -8.0],
	["멀리", 7.0, 19.0, 0.0, -4.0, -12.0],
	["왼쪽 옆", 5.0, 9.0, -8.0, -4.0, -12.0],
	["오른쪽 옆", 5.0, 9.0, 8.0, -4.0, -12.0],
]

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
var stage := 0
var obstacle_z := 0.0
var item_z := 0.0
var obstacles: Array[Dictionary] = []
var items: Array[Dictionary] = []
var magnet_t := 0.0
var double_t := 0.0
var hurt_t := 0.0
var flash_a := 0.0
var banner_t := 0.0
var paused := false
var drops := 0
var hits := 0
var max_combo := 0
var env_ref: Environment
var cloud_mat: StandardMaterial3D
var bird_mat: StandardMaterial3D
var win_glow: QuadMesh
var banner_label: Label
var status_label: Label
var flash: ColorRect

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
var has_models := false
var scenes: Dictionary = {}
var reindeer: Array[Node3D] = []
var santa_anim: AnimationPlayer
var snow_mat: StandardMaterial3D
var snow_noise_nor: Texture2D
var snow_photo_nor: Texture2D
var snow_photo_rough: Texture2D
var sled_old: Node3D
var sled_ai: Node3D
var santa_node: Node3D
var bag_node: Node3D
var style := 0
var opt_snow := true
var opt_sleigh := true
var opt_detail := true
var over_t := 0.0        # 결과 화면이 뜬 뒤 흐른 시간
var new_best := false    # 이번 판이 신기록인지
var sfx: Dictionary = {}
var last_tick := 0

var score_label: Label
var time_label: Label
var combo_label: Label
var center_label: Label
var view_label: Label

var music_track := 0

var soft_dot: GradientTexture2D
var smoke_mesh: QuadMesh
var glow_mesh: QuadMesh
var ice_mat: StandardMaterial3D

var cam_view := 0
var cam_height := 0.0   # Q/E 로 더하는 높이
var cam_dist := 0.0     # 마우스 휠로 더하는 거리
var cam_off := Vector3(0.0, 3.5, 11.5)
var cam_look := Vector2(-4.0, -12.0)
var view_hint := 0.0


func _ready() -> void:
	randomize()
	Engine.time_scale = 1.0
	font = SystemFont.new()
	font.font_names = PackedStringArray([
		"Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
	best = int(shell.best(id)) if shell else 0
	_load_settings()
	has_models = ResourceLoader.exists(MODEL_DIR + "cabin-corner.glb")
	_build_world()
	if has_models:
		_build_sleigh()
	else:
		_build_sleigh_simple()
	_build_hud()
	_build_audio()
	if quick:
		_start_game()
	else:
		_play_music("music_title.mp3")
		center_label.text = "산타의 선물 배달\n\n굴뚝 위 초록 고리에 선물을 떨어뜨리세요!\n황금 집은 3배 점수 + 시간 3초\n\nA/D 좌우   W/S 고도   Space 선물\nC 시점 변경   Q/E 카메라 높이   휠 거리\nN 배경음악 바꾸기   V 꾸밈 버전 바꾸기\nP 일시정지   M 소리 켜기/끄기\n\n눈구름과 올빼미는 피하고, 빛나는 구슬은 먹으세요\n%s\nSpace 시작   ·   Esc 메뉴" % (("\n최고 기록  %d\n" % best) if best > 0 else "")


## 제목 화면에서 게임을 시작한다(검증 도구도 이 함수를 부른다).
func start() -> void:
	if state == State.TITLE:
		_start_game()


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
	# 배경음악은 껍데기의 재생기를 쓴다(메뉴 음악과 끊김 없이 이어지도록). 효과음만 여기서 만든다.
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
	if shell:
		shell.play_music(file)


func _dot_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = soft_dot
	m.albedo_color = color
	return m


func _build_world() -> void:
	var env := Environment.new()
	# 밤하늘: 위는 짙은 남색, 지평선 쪽은 푸르스름하게 밝아진다
	# 별이 깜빡이고 오로라가 일렁이는 하늘은 셰이더로 그린다
	var sky_shader := Shader.new()
	sky_shader.code = SKY_SHADER
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.56, 0.85)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.14, 0.3)
	env.fog_density = 0.009
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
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
	env_ref = env
	add_child(we)

	# 달빛: 달이 있는 왼편에서 비춰 집 앞면이 밝고 그림자가 오른쪽으로 길게 떨어진다
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -70.0, 0.0)
	sun.light_color = Color(0.72, 0.8, 1.0)
	sun.light_energy = 1.15
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 170.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)

	# 부드러운 원형 점: 눈송이, 달무리, 썰매의 반짝이 가루에 함께 쓴다
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	soft_dot = GradientTexture2D.new()
	soft_dot.gradient = grad
	soft_dot.fill = GradientTexture2D.FILL_RADIAL
	soft_dot.fill_from = Vector2(0.5, 0.5)
	soft_dot.fill_to = Vector2(0.5, 0.0)
	soft_dot.width = 64
	soft_dot.height = 64

	# 눈밭: 잔잔한 굴곡이 달빛을 받도록 노이즈 법선을 입힌다
	var bumps := FastNoiseLite.new()
	bumps.frequency = 0.02
	var bump_tex := NoiseTexture2D.new()
	bump_tex.noise = bumps
	bump_tex.seamless = true
	bump_tex.as_normal_map = true
	bump_tex.bump_strength = 5.0
	snow_mat = _mat(Color(0.9, 0.94, 1.0))
	snow_mat.roughness = 0.7
	snow_mat.normal_enabled = true
	snow_mat.normal_texture = bump_tex
	snow_mat.normal_scale = 0.6
	snow_mat.uv1_triplanar = true
	snow_mat.uv1_world_triplanar = true
	snow_mat.uv1_scale = Vector3(0.03, 0.03, 0.03)
	# 실사 눈 질감(Poly Haven snow_floor)이 있으면 그것을 쓴다
	var tex_dir := "res://assets/textures/snow_floor_"
	# 색 지도는 사진 속 그늘 때문에 회색이라 쓰지 않고, 굴곡과 거칠기만 가져온다
	snow_noise_nor = bump_tex
	if ResourceLoader.exists(tex_dir + "nor_gl_2k.jpg"):
		snow_photo_nor = load(tex_dir + "nor_gl_2k.jpg") as Texture2D
		snow_photo_rough = load(tex_dir + "rough_2k.jpg") as Texture2D
	var pm := PlaneMesh.new()
	pm.size = Vector2(1100.0, 900.0)
	ground = _add_mesh(self, pm, Vector3.ZERO, snow_mat)

	var moon_mat := _mat(Color(1.0, 0.97, 0.82), 2.2)
	moon_mat.disable_fog = true
	moon = _sphere(self, 11.0, Vector3.ZERO, moon_mat)
	(moon.mesh as SphereMesh).radial_segments = 32
	(moon.mesh as SphereMesh).rings = 16
	var halo_mat := _dot_mat(Color(0.75, 0.82, 1.0, 0.28))
	halo_mat.disable_fog = true
	var halo := QuadMesh.new()
	halo.size = Vector2(110.0, 110.0)
	_add_mesh(moon, halo, Vector3.ZERO, halo_mat)

	var flake := QuadMesh.new()
	flake.size = Vector2(0.2, 0.2)
	flake.material = _dot_mat(Color(1, 1, 1, 0.9))
	snow = CPUParticles3D.new()
	snow.mesh = flake
	snow.amount = 2200
	snow.scale_amount_min = 0.45
	snow.scale_amount_max = 1.1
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
	cam.far = 650.0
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
	# 기본 썰매와 AI로 생성한 썰매를 둘 다 만들어 두고, 버전에 따라 하나만 보인다
	sled_old = _model(sleigh_model, "sled-long", Vector3(0, -0.6, 0.6), 180.0, 3.2)
	if ResourceLoader.exists(MODEL_DIR + "sleigh-ai.glb"):
		# 앞쪽이 +X 라서 90도 돌려 -Z 를 보게 한다
		sled_ai = _model(sleigh_model, "sleigh-ai", Vector3(0, 0.1, 0.6), 90.0, 4.2)
	var seat := Vector3(0.0, SANTA_Y, 0.2)
	if ResourceLoader.exists(MODEL_DIR + "santa.glb"):
		# 산타 (MiniPoly 모델: 산타와 자루가 한 파일에 들어 있어 따로 보이게 한다)
		if ResourceLoader.exists(MODEL_DIR + "santa-claus.glb"):
			# 뼈대와 동작이 있는 산타 (J-Toastie)
			santa_node = _model(sleigh_model, "santa-claus", seat, SANTA_ROT, SANTA_SCALE)
			santa_anim = santa_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_santa_play("Idle")
		else:
			var santa := _model(sleigh_model, "santa", seat, SANTA_ROT, 1.1)
			_show_only(santa, "Santa")
		# 선물 자루
		bag_node = _model(sleigh_model, "santa", Vector3(1.17, SANTA_Y, 1.55), 0.0, 1.3)
		_show_only(bag_node, "Bag")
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
	# 썰매 뒤로 흩날리는 금빛 가루
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(0.15, 0.15)
	dust_quad.material = _dot_mat(Color(2.0, 1.5, 0.6, 0.9))
	var dust := CPUParticles3D.new()
	dust.mesh = dust_quad
	dust.amount = 45
	dust.lifetime = 0.7
	dust.position = Vector3(0.0, -0.3, 2.9)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.9, 0.3, 0.2)
	dust.direction = Vector3(0.0, 0.2, 1.0)
	dust.spread = 25.0
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 2.0
	dust.gravity = Vector3(0.0, -1.2, 0.0)
	dust.scale_amount_min = 0.3
	dust.scale_amount_max = 1.0
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = fade
	sleigh_model.add_child(dust)
	# 루돌프 코
	_sphere(reindeer[0], 0.06, Vector3(0, 0.69, 0.45), _mat(Color(1.0, 0.1, 0.1), 5.0))
	_apply_style()


func _apply_style() -> void:
	# 버전: 1번(실사 눈 바닥) · 2번(AI 썰매) · 4번(디테일)을 따로 켜고 끈다
	var v: Array = STYLE_VERSIONS[style]
	opt_snow = bool(v[1]) and snow_photo_nor != null
	opt_sleigh = bool(v[2]) and sled_ai != null
	opt_detail = bool(v[3])
	if snow_mat:
		snow_mat.normal_texture = snow_photo_nor if opt_snow else snow_noise_nor
		snow_mat.normal_scale = 0.55 if opt_snow else 0.6
		snow_mat.roughness_texture = snow_photo_rough if opt_snow else null
		snow_mat.roughness = 0.9 if opt_snow else 0.7
		var uv := 0.05 if opt_snow else 0.03
		snow_mat.uv1_scale = Vector3(uv, uv, uv)
	if sled_old:
		sled_old.visible = not opt_sleigh
	if sled_ai:
		sled_ai.visible = opt_sleigh
	if santa_node:
		santa_node.position = Vector3(-0.42, -0.2, 1.15) if opt_sleigh else Vector3(0.0, SANTA_Y, 0.2)
	if bag_node:
		bag_node.position = Vector3(1.4, 0.35, 1.25) if opt_sleigh else Vector3(1.17, SANTA_Y, 1.55)
		var bs := 1.0 if opt_sleigh else 1.3
		bag_node.scale = Vector3(bs, bs, bs)
	for n in get_tree().get_nodes_in_group("detail"):
		(n as Node3D).visible = opt_detail


func _detail(n: Node3D) -> void:
	n.add_to_group("detail")
	n.visible = opt_detail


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
	banner_label = _make_label(Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER, 38)
	banner_label.offset_top = 96.0
	status_label = _make_label(Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_LEFT, 24)
	status_label.offset_top = 64.0
	# 장애물에 부딪혔을 때 화면이 붉게 번쩍인다
	flash = ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1.0, 0.15, 0.1, 0.0)
	layer.add_child(flash)
	for l: Label in [score_label, time_label, combo_label, center_label, view_label, banner_label, status_label]:
		layer.add_child(l)


# ---------------------------------------------------------------- 시점

## 시점·음악·꾸밈 설정은 오락실 저장 파일의 이 게임 칸에 둔다.
func _load_settings() -> void:
	if shell:
		cam_view = clampi(int(shell.opt(id, "cam_view", 0)), 0, CAM_VIEWS.size() - 1)
		cam_height = clampf(float(shell.opt(id, "cam_height", 0.0)), -3.0, 12.0)
		cam_dist = clampf(float(shell.opt(id, "cam_dist", 0.0)), -5.0, 14.0)
		music_track = clampi(int(shell.opt(id, "music_track", 0)), 0, MUSIC_TRACKS.size() - 1)
		style = clampi(int(shell.opt(id, "style", 0)), 0, STYLE_VERSIONS.size() - 1)
	var v: Array = CAM_VIEWS[cam_view]
	cam_off = Vector3(float(v[3]), float(v[1]) + cam_height, float(v[2]) + cam_dist)
	cam_look = Vector2(float(v[4]), float(v[5]))


func _save_settings() -> void:
	if shell == null:
		return
	shell.set_opt(id, "cam_view", cam_view, false)
	shell.set_opt(id, "cam_height", cam_height, false)
	shell.set_opt(id, "cam_dist", cam_dist, false)
	shell.set_opt(id, "music_track", music_track, false)
	shell.set_opt(id, "style", style, false)
	shell.save_opts()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_save_settings()


func _hint(text: String) -> void:
	view_hint = 2.5
	view_label.text = text


func _show_view_hint() -> void:
	var v: Array = CAM_VIEWS[cam_view]
	_hint("시점: %s   (C 변경 · Q/E 높이 · 휠 거리 · R 초기화)" % str(v[0]))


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
	# 현관 앞으로 새어 나오는 따뜻한 불빛
	var porch := OmniLight3D.new()
	porch.light_color = Color(1.0, 0.6, 0.3)
	porch.light_energy = 1.6
	porch.omni_range = 7.0
	porch.position = Vector3(0.0, 1.8, 4.2 * sgn)
	house.add_child(porch)

	var chim_local := Vector3(2.11 * sgn, 6.81, 0.0)
	var radius := 1.25 if gold else 1.6
	var ring_color := Color(1.0, 0.8, 0.1) if gold else Color(0.2, 1.0, 0.4)
	var ring := _ring(house, radius, chim_local + Vector3(0, 0.4, 0), _mat(ring_color, 3.0))
	# 굴뚝 연기와 가로등 불빛 번짐
	if smoke_mesh == null:
		smoke_mesh = QuadMesh.new()
		smoke_mesh.size = Vector2(1.5, 1.5)
		smoke_mesh.material = _dot_mat(Color(0.75, 0.8, 0.95, 0.13))
		glow_mesh = QuadMesh.new()
		glow_mesh.size = Vector2(1.1, 1.1)
		glow_mesh.material = _dot_mat(Color(1.0, 0.7, 0.35, 0.55))
	var smoke := CPUParticles3D.new()
	smoke.mesh = smoke_mesh
	smoke.amount = 9
	smoke.lifetime = 3.2
	smoke.preprocess = 3.0
	smoke.position = chim_local + Vector3(0.0, 0.9, 0.0)
	smoke.direction = Vector3(0.25, 1.0, 0.0)
	smoke.spread = 12.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.6
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.8))
	smoke.scale_amount_curve = grow
	house.add_child(smoke)
	_detail(smoke)
	_detail(_add_mesh(kit, glow_mesh, Vector3(-1.3, 1.42, 0.9), null))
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


func _spawn_tree(pos: Vector3, size := 1.0) -> void:
	if has_models:
		# 숲(size > 1)에는 장식 없는 나무만 써서 차분하게 보이게 한다
		var count := TREES.size() if size <= 1.0 else 3
		var tree_name: String = TREES[randi() % count]
		scenery.append(_model(self, tree_name, pos, randf() * 360.0, randf_range(2.6, 3.6) * size))
		return
	var tree := Node3D.new()
	tree.position = pos
	var s := randf_range(0.8, 1.5) * size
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
		if is_free and randf() < 0.3:
			_spawn_tree(Vector3(tx + randf_range(-1.5, 1.5), 0.0, z + randf_range(-4.0, 4.0)))
	for side: float in [-1.0, 1.0]:
		# 가까운 곳은 성기게, 멀수록 빽빽하고 큰 숲으로 화면 가장자리를 채운다
		_spawn_tree(Vector3(side * randf_range(19.0, 24.0), 0.0, z + randf_range(-6.0, 6.0)), 1.0)
		for i in 3:
			_spawn_tree(Vector3(side * randf_range(26.0, 44.0), 0.0, z + randf_range(-7.0, 7.0)), 1.25)
		for i in 4:
			_spawn_tree(Vector3(side * randf_range(46.0, 80.0), 0.0, z + randf_range(-7.0, 7.0)), 1.7)
		for i in 3:
			_spawn_tree(Vector3(side * randf_range(82.0, 130.0), 0.0, z + randf_range(-7.0, 7.0)), 2.3)
		# 숲 사이의 완만한 눈 언덕
		if randf() < 0.5:
			_spawn_hill(Vector3(side * randf_range(34.0, 90.0), 0.0, z + randf_range(-6.0, 6.0)))
	if randf() < 0.22:
		_spawn_pond(Vector3((-1.0 if randf() < 0.5 else 1.0) * randf_range(21.0, 25.0), 0.0, z + randf_range(7.0, 9.0)))
	# 소품은 마을 가장자리에 한 줄에 하나만 둔다
	if has_models and randf() < 0.5:
		var prop: Array = PROPS[randi() % PROPS.size()]
		var prop_name: String = prop[0]
		var prop_scale: float = prop[1]
		var px := (-1.0 if randf() < 0.5 else 1.0) * randf_range(15.5, 18.0)
		scenery.append(_model(self, prop_name,
			Vector3(px, 0.0, z + randf_range(5.5, 7.5)), randf() * 360.0, prop_scale))


func _spawn_pond(pos: Vector3) -> void:
	# 달빛을 받아 반짝이는 얼어붙은 연못
	if ice_mat == null:
		ice_mat = _mat(Color(0.16, 0.3, 0.5))
		ice_mat.roughness = 0.08
		ice_mat.metallic = 0.5
		ice_mat.emission_enabled = true
		ice_mat.emission = Color(0.05, 0.12, 0.25)
	var cm := CylinderMesh.new()
	cm.top_radius = randf_range(3.5, 6.0)
	cm.bottom_radius = cm.top_radius
	cm.height = 0.08
	cm.radial_segments = 28
	var pond := _add_mesh(self, cm, pos + Vector3(0.0, 0.03, 0.0), ice_mat)
	pond.scale = Vector3(1.0, 1.0, randf_range(0.6, 0.9))
	pond.rotation.y = randf() * TAU
	scenery.append(pond)
	_detail(pond)


func _spawn_hill(pos: Vector3) -> void:
	var r := randf_range(9.0, 18.0)
	var hill := _sphere(self, r, pos + Vector3(0.0, -r * 0.08, 0.0), snow_mat)
	hill.scale = Vector3(1.0, randf_range(0.18, 0.3), randf_range(0.8, 1.3))
	scenery.append(hill)


# ---------------------------------------------------------------- 진행

func _start_game() -> void:
	state = State.PLAYING
	time_left = GAME_TIME
	score = 0
	combo = 0
	delivered = 0
	t = 0.0
	last_tick = 0
	stage = 0
	drops = 0
	hits = 0
	max_combo = 0
	obstacle_z = sleigh.position.z - 110.0
	item_z = sleigh.position.z - 70.0
	_banner(str(STAGES[0][0]), Color(0.65, 0.9, 1.0))
	center_label.text = ""
	_sfx("start")
	_play_music(str(MUSIC_TRACKS[music_track][1]))


func _end_game() -> void:
	state = State.OVER
	_sfx("timeup")
	_play_music("music_title.mp3")
	over_t = 0.0
	new_best = shell.submit_score(id, score) if shell else score > best
	best = int(shell.best(id)) if shell else maxi(best, score)
	_show_result()


## 결과 화면 글자. 끝나기 직전에 던진 선물이 뒤늦게 들어가면 다시 불려 숫자를 고쳐 쓴다.
func _show_result() -> void:
	var acc := mini(int(round(100.0 * delivered / drops)), 100) if drops > 0 else 0
	center_label.text = "배달 끝! 메리 크리스마스!\n\n점수 %d%s\n최고 기록 %d\n\n배달 %d곳   정확도 %d%%\n최대 콤보 x%d   부딪힘 %d번\n도착: %s\n\nSpace 다시 하기   ·   Esc 메뉴" % [
		score, "  (신기록!)" if new_best else "", best, delivered, acc, max_combo, hits, str(STAGES[stage][0])]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if paused:
			if key == KEY_P or key == KEY_ESCAPE or key == KEY_SPACE:
				_set_paused(false)
			elif key == KEY_R:
				_restart()
			elif key == KEY_Q or key == KEY_X:
				shell.show_menu()
			return
		if key == KEY_P or (key == KEY_ESCAPE and state == State.PLAYING):
			if state == State.PLAYING:
				_set_paused(true)
		elif key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
			match state:
				State.TITLE:
					_start_game()
				State.PLAYING:
					if key == KEY_SPACE:
						_drop_present()
				State.OVER:
					# 결과 화면이 뜨자마자 눌린 키로 넘어가 버리지 않게 잠깐 기다린다
					if over_t > OVER_WAIT:
						_restart()
		elif key == KEY_N:
			music_track = (music_track + 1) % MUSIC_TRACKS.size()
			# 진행 중일 때만 바로 바꿔 튼다(제목·결과 화면에서는 다음 판부터)
			if state == State.PLAYING:
				_play_music(str(MUSIC_TRACKS[music_track][1]))
			_hint("배경음악: %s   (N 바꾸기)" % str(MUSIC_TRACKS[music_track][0]))
		elif key == KEY_V:
			style = (style + 1) % STYLE_VERSIONS.size()
			_apply_style()
			_hint("버전: %s   (V 바꾸기)" % str(STYLE_VERSIONS[style][0]))
		elif key == KEY_C:
			cam_view = (cam_view + 1) % CAM_VIEWS.size()
			_show_view_hint()
		elif key == KEY_R:
			cam_height = 0.0
			cam_dist = 0.0
			_show_view_hint()
		elif key == KEY_ESCAPE:
			shell.show_menu()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 1.0, -5.0, 14.0)
			_show_view_hint()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 1.0, -5.0, 14.0)
			_show_view_hint()


## 자동 플레이(검증용): 앞쪽의 가장 가까운 굴뚝에 착지점을 맞추고, 겹치면 떨어뜨린다.
## 돌려주는 값은 조종 입력(x 좌우, y 고도).
func _auto_play() -> Vector2:
	var target := {}
	var near := 1e9
	for h in houses:
		if h["done"]:
			continue
		var chim: Vector3 = h["chim"]
		var ahead := _predict(chim.y).z - chim.z   # 양수면 아직 굴뚝 앞
		if ahead > -1.0 and ahead < near:
			near = ahead
			target = h
	if target.is_empty():
		return Vector2.ZERO
	var c: Vector3 = target["chim"]
	var land := _predict(c.y)
	var miss := Vector2(c.x - land.x, c.z - land.z)
	if miss.length() < float(target["radius"]) * 0.6:
		_drop_present()
	return Vector2(clampf(miss.x * 0.5, -1.0, 1.0), 0.0)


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
	drops += 1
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
	var pts := (300 if gold else 100) * combo * (2 if double_t > 0.0 else 1)
	score += pts
	if combo > max_combo:
		max_combo = combo
		if combo == 5 or combo == MAX_COMBO:
			_banner("%d 콤보!" % combo, Color(1.0, 0.8, 0.3))
			_santa_play("Wave", true)
	_light_house(h)
	# 콤보가 오를 때마다 콤보 글자가 튄다
	combo_label.pivot_offset = Vector2(combo_label.size.x - 80.0, 20.0)
	combo_label.scale = Vector2(1.5, 1.5)
	create_tween().tween_property(combo_label, "scale", Vector2.ONE, 0.25)
	delivered += 1
	if gold and state == State.PLAYING:
		time_left += 3.0
	shake = 0.35
	_santa_play("Jump", true)
	_sfx("deliver_gold" if gold else "deliver", 1.0 + 0.04 * (combo - 1))
	if combo >= 3:
		_sfx("jingle", 1.0 + 0.03 * combo)
	var chim: Vector3 = h["chim"]
	_burst(chim, Color(1.0, 0.85, 0.2) if gold else Color(0.3, 1.0, 0.5))
	_popup(chim + Vector3(0, 1.5, 0), ("+%d  +3초" if gold and state == State.PLAYING else "+%d") % pts, gold)
	if state == State.OVER:
		# 시간이 끝나기 직전에 던진 선물이 뒤늦게 들어갔다: 점수에 넣고 결과 화면을 고쳐 쓴다
		if shell:
			if shell.submit_score(id, score, false):
				new_best = true
			best = int(shell.best(id))
		else:
			best = maxi(best, score)
		_show_result()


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
		if magnet_t > 0.0:
			# 자석: 가까운 굴뚝 쪽으로 끌려간다
			var pull := Vector2.ZERO
			var near := 9.0
			for h in houses:
				if h["done"]:
					continue
				var c: Vector3 = h["chim"]
				var to := Vector2(c.x - node.position.x, c.z - node.position.z)
				if to.length() < near and c.y < node.position.y:
					near = to.length()
					pull = to
			if pull != Vector2.ZERO:
				var step := pull.limit_length(18.0 * delta)
				node.position.x += step.x
				node.position.z += step.y
				vel.x = lerpf(vel.x, 0.0, 6.0 * delta)
				vel.z = lerpf(vel.z, 0.0, 6.0 * delta)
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
	if paused:
		return
	t += delta
	cooldown = maxf(cooldown - delta, 0.0)

	var ix := 0.0
	var iy := 0.0
	if state == State.OVER:
		over_t += delta
	elif auto and state == State.PLAYING:
		var steer := _auto_play()
		ix = steer.x
		iy = steer.y
	else:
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
	if state == State.PLAYING:
		_update_hazards(delta, sp)
	# 부딪힌 직후에는 썰매가 깜빡이며 잠깐 무적
	sleigh_model.visible = hurt_t <= 0.0 or fmod(hurt_t, 0.2) < 0.1
	flash_a = maxf(flash_a - delta * 1.2, 0.0)
	flash.color.a = flash_a
	banner_t = maxf(banner_t - delta, 0.0)
	banner_label.visible = banner_t > 0.0 and state == State.PLAYING
	banner_label.modulate.a = clampf(banner_t * 2.0, 0.0, 1.0)
	# 구간마다 안개와 눈발이 달라진다
	var st: Array = STAGES[stage]
	env_ref.fog_light_color = env_ref.fog_light_color.lerp(st[2], delta)
	env_ref.fog_density = lerpf(env_ref.fog_density, float(st[3]), delta)
	snow.speed_scale = lerpf(snow.speed_scale, float(st[5]), delta)
	# 콤보가 높을수록 음악이 살짝 빨라진다
	if shell:
		shell.set_music_pitch(lerpf(shell.music_pitch(), 1.0 + 0.007 * maxf(combo - 3.0, 0.0) if state == State.PLAYING else 1.0, 2.0 * delta))

	ground.position = Vector3(0.0, 0.0, sp.z - 250.0)
	snow.position = Vector3(sp.x, 22.0, sp.z - 45.0)
	moon.position = Vector3(-90.0, 78.0, sp.z - 300.0)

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
		combo_label.modulate = Color(1.0, 0.35, 0.3) if combo >= MAX_COMBO else (
			Color(1.0, 0.6, 0.2) if combo >= 6 else (Color(1.0, 0.85, 0.3) if combo >= 3 else Color(1, 1, 1)))
		var buffs := ""
		if magnet_t > 0.0:
			buffs += "자석 %d초   " % int(ceil(magnet_t))
		if double_t > 0.0:
			buffs += "점수 2배 %d초" % int(ceil(double_t))
		status_label.text = buffs
	status_label.visible = playing


# ---------------------------------------------------------------- 장애물 · 아이템 · 구간

func _banner(text: String, color := Color(1, 1, 1)) -> void:
	banner_label.text = text
	banner_label.modulate = color
	banner_t = 2.2


func _set_paused(on: bool) -> void:
	paused = on
	Engine.time_scale = 0.0 if on else 1.0
	if shell:
		shell.pause_music(on)
	center_label.text = "일시정지\n\nP 또는 Esc  계속하기\nR  처음부터 다시\nQ  메뉴로" if on else ""


func _restart() -> void:
	Engine.time_scale = 1.0
	shell.restart_game()


func _spawn_cloud(z: float) -> void:
	# 번개가 번쩍이는 눈구름: 닿으면 시간을 잃는다
	var node := Node3D.new()
	node.position = Vector3(randf_range(-X_LIMIT, X_LIMIT), randf_range(Y_MIN + 0.5, Y_MAX - 0.5), z)
	add_child(node)
	if cloud_mat == null:
		cloud_mat = _mat(Color(0.42, 0.4, 0.6))
		cloud_mat.roughness = 1.0
		cloud_mat.emission_enabled = true
		cloud_mat.emission = Color(0.3, 0.24, 0.5)
	for i in 7:
		_sphere(node, randf_range(1.0, 1.7),
			Vector3(randf_range(-2.0, 2.0), randf_range(-0.5, 0.6), randf_range(-1.0, 1.0)), cloud_mat)
	var bolt := OmniLight3D.new()
	bolt.light_color = Color(0.7, 0.82, 1.0)
	bolt.light_energy = 0.0
	bolt.omni_range = 14.0
	bolt.position = Vector3(0.0, -1.2, 0.0)
	node.add_child(bolt)
	var spark := _box(node, Vector3(0.16, 1.6, 0.16), Vector3(0.0, -1.6, 0.0), _mat(Color(1.0, 0.95, 0.5), 6.0))
	spark.rotation_degrees = Vector3(0.0, 0.0, 18.0)
	obstacles.append({"node": node, "kind": "cloud", "ext": Vector3(3.3, 2.0, 2.6), "vx": 0.0,
		"bolt": bolt, "spark": spark, "seed": randf() * 10.0})


func _spawn_birds(z: float) -> void:
	# 좌우로 가로지르는 흰올빼미 떼
	var node := Node3D.new()
	node.position = Vector3(randf_range(-X_LIMIT, X_LIMIT), randf_range(Y_MIN + 0.5, Y_MAX - 0.5), z)
	add_child(node)
	if bird_mat == null:
		bird_mat = _mat(Color(0.95, 0.95, 1.0), 0.5)
	var wings: Array[Node3D] = []
	for i in 3:
		var bird := Node3D.new()
		bird.position = Vector3((i - 1) * 1.3, 0.3 * (i % 2), absf(i - 1) * 0.9)
		node.add_child(bird)
		_box(bird, Vector3(0.4, 0.3, 0.8), Vector3.ZERO, bird_mat)
		for sgn: float in [-1.0, 1.0]:
			var wing := Node3D.new()
			bird.add_child(wing)
			_box(wing, Vector3(0.9, 0.06, 0.5), Vector3(0.5 * sgn, 0.0, 0.0), bird_mat)
			wing.set_meta("sgn", sgn)
			wings.append(wing)
	obstacles.append({"node": node, "kind": "birds", "ext": Vector3(2.6, 1.3, 1.9),
		"vx": (-1.0 if randf() < 0.5 else 1.0) * randf_range(4.0, 7.0), "wings": wings, "seed": randf() * 10.0})


func _spawn_item(z: float) -> void:
	var kinds := ["time", "magnet", "double"]
	var kind: String = kinds[randi() % kinds.size()]
	var color := Color(0.3, 0.7, 1.0)
	var text := "+5초"
	if kind == "magnet":
		color = Color(1.0, 0.3, 0.45)
		text = "자석"
	elif kind == "double":
		color = Color(1.0, 0.8, 0.2)
		text = "x2"
	var node := Node3D.new()
	node.position = Vector3(randf_range(-X_LIMIT + 2.0, X_LIMIT - 2.0), randf_range(Y_MIN + 0.5, Y_MAX - 0.5), z)
	add_child(node)
	_sphere(node, 0.65, Vector3.ZERO, _mat(color, 3.0))
	var halo := QuadMesh.new()
	halo.size = Vector2(4.0, 4.0)
	halo.material = _dot_mat(Color(color.r, color.g, color.b, 0.5))
	_add_mesh(node, halo, Vector3.ZERO, null)
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 72
	l.outline_size = 20
	l.pixel_size = 0.02
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color.lightened(0.5)
	l.position = Vector3(0.0, 1.5, 0.0)
	node.add_child(l)
	items.append({"node": node, "kind": kind, "seed": randf() * 10.0})


func _pickup(kind: String, pos: Vector3) -> void:
	_sfx("jingle", 1.25)
	_burst(pos, Color(1.0, 1.0, 1.0))
	match kind:
		"time":
			time_left += 5.0
			_banner("시간 +5초", Color(0.5, 0.85, 1.0))
		"magnet":
			magnet_t = 8.0
			_banner("자석! 선물이 굴뚝으로 빨려 들어가요", Color(1.0, 0.5, 0.6))
		"double":
			double_t = 8.0
			_banner("점수 2배!", Color(1.0, 0.85, 0.3))


func _hurt(pos: Vector3) -> void:
	hurt_t = 1.5
	flash_a = 0.45
	shake = 0.7
	combo = 0
	hits += 1
	time_left = maxf(time_left - 3.0, 0.0)
	_sfx("miss", 0.6)
	_popup(pos + Vector3(0.0, 1.5, 0.0), "-3초", false)


func _light_house(h: Dictionary) -> void:
	# 선물을 받은 집은 창문에 불이 켜지고 살짝 들썩인다
	var house: Node3D = h["node"]
	if win_glow == null:
		win_glow = QuadMesh.new()
		win_glow.size = Vector2(6.0, 4.5)
		win_glow.material = _dot_mat(Color(1.0, 0.75, 0.35, 0.6))
	for sz: float in [-1.0, 1.0]:
		_add_mesh(house, win_glow, Vector3(0.0, 2.2, 3.3 * sz), null)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 5.0
	l.omni_range = 12.0
	l.position = Vector3(0.0, 3.0, 0.0)
	house.add_child(l)
	var tw := create_tween()
	tw.tween_property(house, "scale", Vector3(1.08, 1.12, 1.08), 0.09)
	tw.tween_property(house, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_hazards(delta: float, sp: Vector3) -> void:
	# 구간: 시간이 지나면 다음 구간으로 넘어가며 장애물이 잦아진다
	var new_stage := 0
	for i in STAGES.size():
		if t >= float(STAGES[i][1]):
			new_stage = i
	if new_stage != stage:
		stage = new_stage
		_banner(str(STAGES[stage][0]), Color(0.65, 0.9, 1.0))
		_sfx("start", 1.25)
	var gap: Vector2 = STAGES[stage][4]
	while obstacle_z > sp.z - 150.0:
		if stage >= 1 and randf() < 0.45:
			_spawn_birds(obstacle_z)
		else:
			_spawn_cloud(obstacle_z)
		obstacle_z -= randf_range(gap.x, gap.y)
	while item_z > sp.z - 150.0:
		_spawn_item(item_z)
		item_z -= randf_range(55.0, 85.0)
	magnet_t = maxf(magnet_t - delta, 0.0)
	double_t = maxf(double_t - delta, 0.0)
	hurt_t = maxf(hurt_t - delta, 0.0)

	for i in range(obstacles.size() - 1, -1, -1):
		var o: Dictionary = obstacles[i]
		var node: Node3D = o["node"]
		var seed_v: float = o["seed"]
		if o["kind"] == "cloud":
			var on := sin(t * 3.0 + seed_v) > 0.82 and sin(t * 37.0) > 0.0
			(o["bolt"] as OmniLight3D).light_energy = 7.0 if on else 0.0
			(o["spark"] as MeshInstance3D).visible = on
		else:
			var vx_o: float = o["vx"]
			node.position.x += vx_o * delta
			if absf(node.position.x) > X_LIMIT:
				o["vx"] = -vx_o
				node.position.x = clampf(node.position.x, -X_LIMIT, X_LIMIT)
			for wing: Node3D in o["wings"]:
				wing.rotation.z = sin(t * 14.0 + seed_v) * 0.7 * float(wing.get_meta("sgn"))
		var d := node.position - sp
		var ext: Vector3 = o["ext"]
		if hurt_t <= 0.0 and absf(d.x) < ext.x and absf(d.y) < ext.y and absf(d.z) < ext.z:
			_hurt(sp)
		if node.position.z > sp.z + 20.0:
			node.queue_free()
			obstacles.remove_at(i)
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		var node: Node3D = it["node"]
		node.rotate_y(delta * 2.0)
		var d := node.position - sp
		if absf(d.x) < 2.4 and absf(d.y) < 2.0 and absf(d.z) < 2.6:
			_pickup(str(it["kind"]), node.position)
			node.queue_free()
			items.remove_at(i)
		elif node.position.z > sp.z + 20.0:
			node.queue_free()
			items.remove_at(i)
