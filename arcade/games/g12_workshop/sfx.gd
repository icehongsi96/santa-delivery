extends Node
## 효과음을 코드로 합성한다(외부 음원 파일 없음).
## 원본(C:\테트리스\scripts\sfx.gd)은 배경 음악(징글벨)도 여기서 만들었지만,
## 오락실에서는 배경음악과 소리 끄기를 껍데기가 맡으므로 효과음만 남겼다.

const RATE := 22050

var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		players.append(p)
	_build_sfx()


func play(sound: String) -> void:
	if not streams.has(sound):
		return
	var p: AudioStreamPlayer = players[_next]
	_next = (_next + 1) % players.size()
	p.stream = streams[sound]
	p.play()


# ---------------------------------------------------------------- 합성 도구

static func _hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


static func _add_bell(buf: PackedFloat32Array, start: int, freq: float, dur: float, vol: float, rate: int, wrap: bool) -> void:
	var n := int(dur * rate)
	var size := buf.size()
	var w := TAU * freq / rate
	for i in n:
		var tt := float(i) / rate
		var a := minf(1.0, i / 30.0)
		var v := (sin(w * i) + 0.45 * sin(w * 2.0 * i) * exp(-tt * 4.0) + 0.22 * sin(w * 4.2 * i) * exp(-tt * 10.0)) * exp(-tt * 5.5) * a * vol
		var idx := start + i
		if idx >= size:
			if not wrap:
				break
			idx %= size
		buf[idx] += v


static func _add_jingle(buf: PackedFloat32Array, start: int, vol: float, rate: int, wrap: bool) -> void:
	var n := int(0.07 * rate)
	var size := buf.size()
	var w1 := TAU * 4300.0 / rate
	var w2 := TAU * 5450.0 / rate
	var w3 := TAU * 6200.0 / rate
	for i in n:
		var tt := float(i) / rate
		var v := (sin(w1 * i) + sin(w2 * i) + sin(w3 * i)) * exp(-tt * 70.0) * vol
		var idx := start + i
		if idx >= size:
			if not wrap:
				break
			idx %= size
		buf[idx] += v


static func _add_noise(buf: PackedFloat32Array, start: int, dur: float, vol: float, rate: int, smooth: float, swell: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + start
	var n := int(dur * rate)
	var lp := 0.0
	for i in n:
		var idx := start + i
		if idx >= buf.size():
			break
		var k := float(i) / n
		var env := sin(k * PI) if swell else exp(-k * 9.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), smooth)
		buf[idx] += lp * env * vol


static func _to_stream(buf: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s


static func _buf(seconds: float, rate: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * rate))
	b.fill(0.0)
	return b


func _bells(notes: Array, spacing: float, dur: float, vol: float) -> AudioStreamWAV:
	var b := _buf(spacing * (notes.size() - 1) + dur, RATE)
	for i in notes.size():
		var m: float = notes[i]
		_add_bell(b, int(i * spacing * RATE), _hz(m), dur, vol, RATE, false)
	return _to_stream(b, RATE, false)


func _blip(freq: float, dur: float, vol: float, glide: float = 0.0) -> AudioStreamWAV:
	var b := _buf(dur, RATE)
	var ph := 0.0
	for i in b.size():
		var k := float(i) / b.size()
		ph += TAU * (freq + glide * k) / RATE
		b[i] = sin(ph) * exp(-k * 5.0) * minf(1.0, i / 20.0) * vol
	return _to_stream(b, RATE, false)


func _thud(freq: float, dur: float, vol: float, noise: float) -> AudioStreamWAV:
	var b := _buf(dur, RATE)
	var ph := 0.0
	for i in b.size():
		var k := float(i) / b.size()
		ph += TAU * freq * (1.0 - 0.5 * k) / RATE
		b[i] = sin(ph) * exp(-k * 6.0) * vol
	_add_noise(b, 0, dur * 0.5, noise, RATE, 0.5, false)
	return _to_stream(b, RATE, false)


func _build_sfx() -> void:
	streams["move"] = _blip(620.0, 0.035, 0.20)
	streams["rotate"] = _blip(880.0, 0.05, 0.22, 200.0)
	streams["hold"] = _blip(520.0, 0.09, 0.25, 420.0)
	streams["lock"] = _thud(140.0, 0.09, 0.45, 0.10)
	streams["drop"] = _thud(95.0, 0.16, 0.75, 0.22)
	streams["clear1"] = _bells([84.0], 0.07, 0.6, 0.38)
	streams["clear2"] = _bells([84.0, 88.0], 0.07, 0.6, 0.36)
	streams["clear3"] = _bells([84.0, 88.0, 91.0], 0.07, 0.7, 0.34)
	streams["clear4"] = _bells([84.0, 88.0, 91.0, 96.0, 100.0], 0.065, 0.9, 0.32)
	streams["gift"] = _bells([91.0, 96.0, 100.0, 103.0], 0.045, 0.5, 0.26)
	streams["level"] = _bells([79.0, 84.0, 88.0, 91.0, 96.0], 0.09, 0.8, 0.30)
	streams["over"] = _bells([76.0, 72.0, 69.0, 65.0, 60.0], 0.2, 1.0, 0.32)
	streams["freeze"] = _bells([100.0, 95.0, 100.0, 107.0], 0.06, 0.8, 0.20)
	streams["warn"] = _bells([70.0, 69.0, 70.0, 69.0], 0.11, 0.3, 0.28)
	# 눈보라: 바람 소리
	var w := _buf(0.7, RATE)
	_add_noise(w, 0, 0.7, 0.75, RATE, 0.12, true)
	streams["snow"] = _to_stream(w, RATE, false)
	# 산타 타임: 썰매 방울 + 상승 종소리
	var s := _buf(1.6, RATE)
	for i in 12:
		_add_jingle(s, int(i * 0.1 * RATE), 0.16, RATE, false)
	var up := [72.0, 76.0, 79.0, 84.0, 88.0, 91.0, 96.0]
	for i in up.size():
		var m: float = up[i]
		_add_bell(s, int((0.05 + i * 0.09) * RATE), _hz(m), 0.8, 0.22, RATE, false)
	streams["santa"] = _to_stream(s, RATE, false)


