extends Node2D
## 겨울밤 배경: 하늘, 오로라, 달, 언덕, 트리, 오두막, 눈송이.
## front = true 이면 화면 맨 앞에 큰 눈송이만 그린다.
## 오락실에 옮기면서 그리는 방법만 가볍게 바꿨다(모양은 같다): draw_circle·draw_polygon 은 하나하나가
## 따로 그려져 이 화면에서만 수백 번의 그리기 호출이 나가므로, 원은 흰 원 그림을 늘여 찍고
## 사각·삼각 조각은 draw_primitive 로 그려 한꺼번에 묶이게 했다.

const W := 1280.0
const H := 720.0

var front := false
var fever := 0.0   # 0..1 산타 타임 연출 세기
var storm := 0.0   # 0..1 눈보라 세기
var t := 0.0

var stars: Array = []
var flakes: Array = []   # [x, y, 반지름, 알파, 속도, 위상]
var trees: Array = []    # [x, 크기]
var rng := RandomNumberGenerator.new()
var disk: Texture2D
var no_uv := PackedVector2Array()

static var _disk_tex: ImageTexture

const LIGHT_COLORS := [
	Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 1.0),
	Color(0.5, 1.0, 0.5), Color(1.0, 0.5, 0.9),
]


## 흰 원 그림 한 장(가장자리는 부드럽게, 작게 찍어도 곱도록 밉맵 포함). 한 번만 만들어 함께 쓴다.
static func disk_texture() -> ImageTexture:
	if _disk_tex == null:
		var n := 128
		var c := (n - 1) * 0.5
		var r := n * 0.5 - 1.0
		var data := PackedByteArray()
		data.resize(n * n * 4)
		data.fill(255)
		for y in n:
			for x in n:
				var d := sqrt((x - c) * (x - c) + (y - c) * (y - c))
				data[(y * n + x) * 4 + 3] = int(clampf(r - d + 0.5, 0.0, 1.0) * 255.0)
		var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data)
		img.generate_mipmaps()
		_disk_tex = ImageTexture.create_from_image(img)
	return _disk_tex


## 원 하나(draw_circle 대신).
func _dot(c: Vector2, r: float, col: Color) -> void:
	var k := r * 1.016
	draw_texture_rect(disk, Rect2(c.x - k, c.y - k, k * 2.0, k * 2.0), false, col)


## 한 가지 색 세모(네 번째 점을 겹쳐 사각 조각과 같은 묶음으로 그려지게 한다).
func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c, c]), PackedColorArray([col]), no_uv)


## 한 가지 색 사각(첫 점에서 부채꼴로 나뉘어 그려진다).
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([col]), no_uv)


func _ready() -> void:
	disk = disk_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rng.seed = 2512 if front else 1225
	if front:
		for i in 26:
			flakes.append(_mk_flake(rng.randf_range(3.5, 7.0), rng.randf_range(0.10, 0.22), rng.randf_range(90.0, 150.0)))
	else:
		for i in 90:
			stars.append([Vector2(rng.randf() * W, rng.randf() * H * 0.6), rng.randf_range(0.6, 1.8), rng.randf() * TAU])
		for i in 170:
			var r := rng.randf_range(1.0, 3.2)
			flakes.append(_mk_flake(r, rng.randf_range(0.35, 0.9), 25.0 + r * 22.0))
		trees = [[42.0, 1.25], [212.0, 0.95], [1088.0, 1.1], [1172.0, 1.45], [1246.0, 0.9]]


func _mk_flake(r: float, a: float, speed: float) -> Array:
	return [rng.randf() * W, rng.randf() * H, r, a, speed, rng.randf() * TAU]


func _process(delta: float) -> void:
	t += delta
	var wind := storm * 220.0
	var boost := 1.0 + storm * 1.6
	for f: Array in flakes:
		var ph: float = f[5]
		var sp: float = f[4]
		f[1] = float(f[1]) + sp * boost * delta
		f[0] = float(f[0]) + (sin(t * 0.8 + ph) * 14.0 + wind) * delta
		if float(f[1]) > H + 10.0:
			f[1] = -10.0
			f[0] = rng.randf() * W
		if float(f[0]) > W + 10.0:
			f[0] = -10.0
		elif float(f[0]) < -10.0:
			f[0] = W + 10.0
	queue_redraw()


func _hill(x: float, base: float, amp: float, f: float, ph: float) -> float:
	return base + sin(x * f + ph) * amp + sin(x * f * 2.3 + ph * 1.7) * amp * 0.35


func _front_hill(x: float) -> float:
	return _hill(x, 632.0, 22.0, 0.006, 4.0)


func _draw() -> void:
	if front:
		_draw_flakes()
		return
	_draw_sky()
	_draw_aurora()
	_draw_moon()
	_draw_hill(564.0, 30.0, 0.004, 1.0, Color(0.30, 0.39, 0.68))
	_draw_cottage(128.0)
	_draw_hill(632.0, 22.0, 0.006, 4.0, Color(0.80, 0.87, 0.98))
	for tr: Array in trees:
		var tx: float = tr[0]
		var ts: float = tr[1]
		_draw_tree(tx, _front_hill(tx) + 8.0, ts)
	_draw_flakes()


func _draw_sky() -> void:
	var top := Color(0.03, 0.04, 0.13).lerp(Color(0.10, 0.05, 0.16), fever * 0.6)
	var bot := Color(0.12, 0.18, 0.42).lerp(Color(0.30, 0.20, 0.36), fever * 0.6)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
		PackedColorArray([top, top, bot, bot]))
	for s: Array in stars:
		var p: Vector2 = s[0]
		var r: float = s[1]
		var ph: float = s[2]
		var a := 0.45 + 0.45 * sin(t * 1.7 + ph)
		_dot(p, r, Color(1, 1, 0.92, a))


func _draw_aurora() -> void:
	var seg := 40.0
	for b in 2:
		var base_col := Color(0.25, 1.0, 0.65) if b == 0 else Color(0.35, 0.7, 1.0)
		base_col = base_col.lerp(Color(1.0, 0.82, 0.35), fever * 0.8)
		var alpha := 0.10 + fever * 0.12
		var clear := Color(base_col.r, base_col.g, base_col.b, 0.0)
		var mid := Color(base_col.r, base_col.g, base_col.b, alpha)
		var x := 0.0
		while x < W:
			var x2 := x + seg
			var y1 := 110.0 + b * 60.0 + sin(x * 0.004 + t * 0.25 + b * 2.0) * 45.0 + sin(x * 0.011 - t * 0.4) * 14.0
			var y2 := 110.0 + b * 60.0 + sin(x2 * 0.004 + t * 0.25 + b * 2.0) * 45.0 + sin(x2 * 0.011 - t * 0.4) * 14.0
			var h1 := 110.0 + sin(x * 0.02 + t * 0.9 + b) * 26.0
			var h2 := 110.0 + sin(x2 * 0.02 + t * 0.9 + b) * 26.0
			draw_primitive(
				PackedVector2Array([Vector2(x, y1 - h1 * 0.4), Vector2(x2, y2 - h2 * 0.4), Vector2(x2, y2), Vector2(x, y1)]),
				PackedColorArray([clear, clear, mid, mid]), no_uv)
			draw_primitive(
				PackedVector2Array([Vector2(x, y1), Vector2(x2, y2), Vector2(x2, y2 + h2), Vector2(x, y1 + h1)]),
				PackedColorArray([mid, mid, clear, clear]), no_uv)
			x = x2


func _draw_moon() -> void:
	var c := Vector2(1118.0, 112.0)
	for i in 5:
		_dot(c, 52.0 + i * 16.0, Color(1.0, 0.97, 0.8, 0.045))
	_dot(c, 44.0, Color(1.0, 0.97, 0.84))
	_dot(c + Vector2(-14, -10), 8.0, Color(0.93, 0.89, 0.74))
	_dot(c + Vector2(12, 14), 11.0, Color(0.93, 0.89, 0.74))
	_dot(c + Vector2(16, -18), 5.0, Color(0.93, 0.89, 0.74))


func _draw_hill(base: float, amp: float, f: float, ph: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= W:
		pts.append(Vector2(x, _hill(x, base, amp, f, ph)))
		x += 32.0
	pts.append(Vector2(W, H))
	pts.append(Vector2(0, H))
	draw_colored_polygon(pts, col)


func _draw_cottage(x: float) -> void:
	var y := _hill(x, 564.0, 30.0, 0.004, 1.0) + 14.0
	# 굴뚝과 연기
	draw_rect(Rect2(x + 16, y - 82, 13, 24), Color(0.36, 0.18, 0.14))
	draw_rect(Rect2(x + 14, y - 86, 17, 6), Color(0.95, 0.97, 1.0))
	for i in 5:
		var k := fmod(t * 0.35 + i * 0.2, 1.0)
		var sp := Vector2(x + 22 + sin(t * 0.9 + i) * 5.0 + k * 22.0, y - 90 - k * 70.0)
		_dot(sp, 5.0 + k * 9.0, Color(0.85, 0.88, 0.96, 0.22 * (1.0 - k)))
	# 몸통
	draw_rect(Rect2(x - 38, y - 46, 76, 46), Color(0.42, 0.22, 0.16))
	draw_rect(Rect2(x - 38, y - 46, 76, 4), Color(0.30, 0.15, 0.11))
	# 지붕(눈 덮임)
	_tri(Vector2(x - 50, y - 44), Vector2(x, y - 84), Vector2(x + 50, y - 44), Color(0.95, 0.97, 1.0))
	_quad(Vector2(x - 50, y - 44), Vector2(x - 40, y - 40), Vector2(x + 40, y - 40), Vector2(x + 50, y - 44), Color(0.78, 0.85, 0.96))
	# 창문 불빛
	var glow := 0.75 + 0.2 * sin(t * 3.1) * sin(t * 1.3)
	_dot(Vector2(x - 14, y - 22), 26.0, Color(1.0, 0.8, 0.3, 0.10 * glow))
	draw_rect(Rect2(x - 26, y - 33, 24, 20), Color(1.0, 0.84, 0.38, glow))
	draw_line(Vector2(x - 14, y - 33), Vector2(x - 14, y - 13), Color(0.3, 0.15, 0.1), 2.0)
	draw_line(Vector2(x - 26, y - 23), Vector2(x - 2, y - 23), Color(0.3, 0.15, 0.1), 2.0)
	# 문과 리스
	draw_rect(Rect2(x + 10, y - 30, 16, 30), Color(0.26, 0.12, 0.09))
	_dot(Vector2(x + 18, y - 21), 5.0, Color(0.12, 0.5, 0.25))
	_dot(Vector2(x + 18, y - 21), 2.2, Color(0.26, 0.12, 0.09))
	_dot(Vector2(x + 18, y - 17), 1.6, Color(0.9, 0.15, 0.15))


func _draw_tree(x: float, y: float, s: float) -> void:
	draw_rect(Rect2(x - 5 * s, y - 16 * s, 10 * s, 16 * s), Color(0.30, 0.17, 0.10))
	var top_y := y
	for i in 3:
		var hw := (36.0 - i * 9.0) * s
		var by := y - 12.0 * s - i * 24.0 * s
		var ty := by - 38.0 * s
		top_y = ty
		var g := Color(0.05, 0.28, 0.20).lightened(i * 0.06)
		_tri(Vector2(x - hw, by), Vector2(x, ty), Vector2(x + hw, by), g)
		var hh := 38.0 * s
		# 눈 덮인 윗부분: 꼭짓점에서 부채꼴로 나눈 두 조각(원래의 여섯 점 다각형과 같은 모양)
		var apex := Vector2(x, ty)
		var mid := Vector2(x + hw * 0.04, ty + hh * 0.56)
		var white := Color(0.93, 0.96, 1.0)
		_quad(apex, Vector2(x + hw * 0.50, ty + hh * 0.50), Vector2(x + hw * 0.24, ty + hh * 0.40), mid, white)
		_quad(apex, mid, Vector2(x - hw * 0.22, ty + hh * 0.40), Vector2(x - hw * 0.50, ty + hh * 0.50), white)
	# 전구
	for j in 9:
		var fy := float(j) / 8.0
		var ly := lerpf(top_y + 26.0 * s, y - 16.0 * s, fy)
		var span := lerpf(8.0, 30.0, fy) * s
		var lx := x + sin(j * 2.4 + x) * span
		var col: Color = LIGHT_COLORS[(j + int(x)) % LIGHT_COLORS.size()]
		var on := 0.5 + 0.5 * sin(t * 3.0 + j * 1.9 + x)
		_dot(Vector2(lx, ly), 5.5 * s, Color(col.r, col.g, col.b, 0.18 * on))
		_dot(Vector2(lx, ly), 2.2 * s, col.lerp(Color.WHITE, 0.3 * on))
	# 꼭대기 별
	var sc := Vector2(x, top_y - 3.0 * s)
	var sr := 8.0 * s
	_dot(sc, sr * 1.8, Color(1.0, 0.9, 0.4, 0.15 + 0.08 * sin(t * 4.0 + x)))
	# 네 갈래 별: 가운데에서 뻗은 연 모양 네 조각
	var q := sr * 0.28
	var star := Color(1.0, 0.88, 0.35)
	_quad(sc, sc + Vector2(-q, -q), sc + Vector2(0, -sr), sc + Vector2(q, -q), star)
	_quad(sc, sc + Vector2(q, -q), sc + Vector2(sr, 0), sc + Vector2(q, q), star)
	_quad(sc, sc + Vector2(q, q), sc + Vector2(0, sr), sc + Vector2(-q, q), star)
	_quad(sc, sc + Vector2(-q, q), sc + Vector2(-sr, 0), sc + Vector2(-q, -q), star)


func _draw_flakes() -> void:
	for f: Array in flakes:
		var r: float = f[2]
		var a: float = f[3]
		_dot(Vector2(float(f[0]), float(f[1])), r, Color(1, 1, 1, a))
