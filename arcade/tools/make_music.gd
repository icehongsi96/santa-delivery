extends SceneTree
## 오락실 배경음악 렌더러. 퍼블릭 도메인 캐럴을 코드로 합성해 루프 WAV(16비트 모노 32kHz)로 굽는다.
## 악보는 tools/music_scores.gd 에 있다.
##   godot --headless --path C:/santa/arcade --script tools/make_music.gd -- [키...] [--dump] [--install]
##   키 생략 = 전부. --dump = 마디별 음이름 출력. --install = assets/audio/bgm_<키>.wav 로도 복사.
## 결과는 tools/music_out/<키>.wav. 끝의 여운을 처음으로 감아 넣어서 이음매 없이 반복된다.

const SR := 32000
const OUT_DIR := "res://tools/music_out/"
const TARGET_RMS := 0.1          # -20 dBFS
const NOTE_PC := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const NAMES := ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
const QUAL := {
	"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10],
	"maj7": [0, 4, 7, 11], "dim": [0, 3, 6], "sus4": [0, 5, 7], "6": [0, 4, 7, 9],
}
## 두드리거나 뜯는 악기: [A4 에서의 감쇠(1/초), 음높이에 따른 감쇠 기울기, 음이 끝난 뒤 더 울리는 시간(초),
##   그 뒤 감쇠 배수, 배음 목록 [주파수 비, 크기, 감쇠 배수]]
const INST := {
	"mbox": [3.4, 0.55, 0.30, 2.5, [[1.0, 1.0, 1.0], [2.0, 0.26, 1.8], [3.0, 0.09, 2.6], [5.42, 0.06, 6.0], [8.9, 0.025, 10.0]]],
	"cel": [2.6, 0.50, 0.25, 2.5, [[1.0, 1.0, 1.0], [2.0, 0.36, 1.5], [4.0, 0.09, 3.0], [6.27, 0.03, 7.0]]],
	"glock": [3.2, 0.45, 0.35, 2.0, [[1.0, 1.0, 1.0], [2.76, 0.17, 3.0], [5.40, 0.07, 5.0], [8.93, 0.025, 8.0]]],
	"xylo": [9.5, 0.40, 0.0, 1.0, [[1.0, 1.0, 1.0], [3.0, 0.26, 2.0], [6.0, 0.07, 3.5], [9.3, 0.025, 5.0]]],
	"bell": [1.9, 0.45, 0.5, 2.0, [[0.5, 0.14, 0.7], [1.0, 1.0, 1.0], [2.0, 0.42, 1.6], [3.0, 0.22, 2.3], [4.2, 0.09, 4.0], [5.4, 0.04, 6.0]]],
	"pizz": [7.5, 0.35, 0.0, 1.0, [[1.0, 1.0, 1.0], [2.0, 0.48, 1.6], [3.0, 0.26, 2.3], [4.0, 0.12, 3.0], [5.0, 0.06, 3.8]]],
	"harp": [3.0, 0.40, 0.2, 2.5, [[1.0, 1.0, 1.0], [2.0, 0.36, 1.7], [3.0, 0.15, 2.6], [4.0, 0.06, 3.6]]],
	"bass": [3.0, 0.20, 0.0, 6.0, [[1.0, 1.0, 1.0], [2.0, 0.46, 1.4], [3.0, 0.17, 2.2], [4.0, 0.05, 3.0]]],
}
## 길게 끄는 악기: [어택(초), 릴리스(초), 디튠(비율), 배음 목록 [비, 크기]]
const SUS := {
	"pad": [0.14, 0.40, 0.0022, [[1.0, 1.0], [2.0, 0.22], [3.0, 0.06]]],
	"flute": [0.045, 0.12, 0.0012, [[1.0, 1.0], [2.0, 0.16], [3.0, 0.05]]],
}

var buf := PackedFloat32Array()
var L := 1
var spb := 0.5
var ring := 1.0
var tr := 0
var rng := RandomNumberGenerator.new()
var perc := {}
var failed := false
var warns := 0


func _init() -> void:
	var keys: Array = []
	var dump := false
	var install := false
	for a in OS.get_cmdline_user_args():
		if a == "--dump":
			dump = true
		elif a == "--install":
			install = true
		else:
			keys.append(a)
	var scores: Dictionary = load("res://tools/music_scores.gd").new().songs()
	if keys.is_empty():
		keys = scores.keys()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_build_perc()
	for key: String in keys:
		if not scores.has(key):
			printerr("모르는 곡: ", key)
			continue
		_render(key, scores[key], dump, install)
	print("DONE warns=%d failed=%s" % [warns, failed])
	quit(1 if failed else 0)


# ------------------------------------------------------------------ 악보 읽기

func _midi(tok: String) -> int:
	var pc: int = NOTE_PC[tok[0]]
	var i := 1
	while i < tok.length() and (tok[i] == "#" or tok[i] == "b"):
		pc += 1 if tok[i] == "#" else -1
		i += 1
	return pc + 12 * (int(tok.substr(i)) + 1)


func _name(m: int) -> String:
	return "%s%d" % [NAMES[posmod(m, 12)], m / 12 - 1]


## "E4 B4:1.5 r:.5 | ..." → [[박, 길이, 미디], ...]. 마디 길이가 박자와 다르면 오류.
func _parse(src: String, ts: float, what: String) -> Array:
	var out: Array = []
	var bars := src.replace("\n", " ").replace("\t", " ").split("|")
	for bi in bars.size():
		var sum := 0.0
		for tok in bars[bi].split(" ", false):
			var p := tok.split(":")
			var d := float(p[1]) if p.size() > 1 else 1.0
			if p[0] != "r":
				out.append([bi * ts + sum, d, _midi(p[0])])
			sum += d
		if absf(sum - ts) > 0.001:
			printerr("마디 길이 오류 %s 마디 %d: %.3f박 (기대 %.1f) [%s]" % [what, bi + 1, sum, ts, bars[bi].strip_edges()])
			failed = true
	return out


func _bars(src: String) -> int:
	return src.split("|").size()


## "C | G:2 C:2 | F G7" → [[박, 길이, 근음 pc, 구성음 간격, 베이스 pc], ...]
func _parse_chords(src: String, ts: float, what: String) -> Array:
	var out: Array = []
	var bars := src.replace("\n", " ").replace("\t", " ").split("|")
	for bi in bars.size():
		var toks := bars[bi].split(" ", false)
		var fixed := 0.0
		var free := 0
		for tok in toks:
			if tok.contains(":"):
				fixed += float(tok.split(":")[1])
			else:
				free += 1
		var each := (ts - fixed) / maxf(1.0, free)
		var sum := 0.0
		for tok in toks:
			var p := tok.split(":")
			var d := float(p[1]) if p.size() > 1 else each
			var nm := p[0]
			var bass := -1
			if nm.contains("/"):
				var sp := nm.split("/")
				nm = sp[0]
				bass = posmod(_midi(sp[1] + "0"), 12)
			var i := 1
			while i < nm.length() and (nm[i] == "#" or nm[i] == "b"):
				i += 1
			var root := posmod(_midi(nm.substr(0, i) + "0"), 12)
			var q := nm.substr(i)
			if not QUAL.has(q):
				printerr("모르는 화음 %s (%s 마디 %d)" % [tok, what, bi + 1])
				failed = true
				q = ""
			out.append([bi * ts + sum, d, root, QUAL[q], bass if bass >= 0 else root])
			sum += d
		if absf(sum - ts) > 0.001:
			printerr("화음 마디 길이 오류 %s 마디 %d: %.3f" % [what, bi + 1, sum])
			failed = true
	return out


func _chord_at(ch: Array, beat: float) -> Array:
	var best: Array = ch[0]
	for c: Array in ch:
		if c[0] <= beat + 0.001:
			best = c
		else:
			break
	return best


func _in_chord(c: Array, midi: int) -> bool:
	var rel := posmod(midi - int(c[2]), 12)
	return (c[3] as Array).has(rel)


## pc 를 [lo, lo+12) 안의 미디 음으로
func _place(pc: int, lo: int) -> int:
	return lo + posmod(pc - lo, 12)


func _voice(c: Array, lo: int) -> Array:
	var iv: Array = c[3]
	var tones: Array = [iv[0], iv[1], iv[3] if iv.size() > 3 else iv[2]]
	var out: Array = []
	for t: int in tones:
		out.append(_place(int(c[2]) + t, lo))
	out.sort()
	return out


# ------------------------------------------------------------------ 소리 만들기

## 감쇠하는 사인파 하나(점화식). hold 초 뒤에는 rel 배 빠르게 줄어든다. 끝을 넘으면 처음으로 감긴다.
func _partial(start: int, freq: float, amp: float, decay: float, hold: float, rel: float) -> void:
	if freq > SR * 0.44 or amp < 0.0008:
		return
	var thr := 0.0005
	var w := TAU * freq / SR
	var cw := cos(w)
	var r := exp(-decay / SR)
	var k := 2.0 * r * cw
	var r2 := r * r
	var y1 := 0.0
	var y2 := -amp * sin(w) / r
	var i := posmod(start, L)
	var t_end := log(amp / thr) / decay
	var n1 := int(minf(hold, t_end) * SR)
	for _j in n1:
		var y := k * y1 - r2 * y2
		y2 = y1
		y1 = y
		buf[i] += y
		i += 1
		if i >= L:
			i = 0
	if hold >= t_end:
		return
	var cur := amp * exp(-decay * hold)
	if cur <= thr:
		return
	var d2 := decay * rel
	r = exp(-d2 / SR)
	k = 2.0 * r * cw
	r2 = r * r
	var n2 := int(log(cur / thr) / d2 * SR)
	for _j in n2:
		var y := k * y1 - r2 * y2
		y2 = y1
		y1 = y
		buf[i] += y
		i += 1
		if i >= L:
			i = 0


## 길게 끄는 사인파 하나(어택-유지-릴리스)
func _sustain(start: int, freq: float, amp: float, atk: float, hold: float, rel: float) -> void:
	if freq > SR * 0.44:
		return
	var w := TAU * freq / SR
	var k := 2.0 * cos(w)
	var y1 := 0.0
	var y2 := -sin(w)
	var i := posmod(start, L)
	var na := maxi(1, int(atk * SR))
	var nh := maxi(0, int(hold * SR))
	var nr := maxi(1, int(rel * SR))
	var env := 0.0
	var de := amp / na
	for _j in na:
		var y := k * y1 - y2
		y2 = y1
		y1 = y
		env += de
		buf[i] += y * env
		i += 1
		if i >= L:
			i = 0
	for _j in nh:
		var y := k * y1 - y2
		y2 = y1
		y1 = y
		buf[i] += y * amp
		i += 1
		if i >= L:
			i = 0
	de = amp / nr
	for _j in nr:
		var y := k * y1 - y2
		y2 = y1
		y1 = y
		env -= de
		buf[i] += y * env
		i += 1
		if i >= L:
			i = 0


## 음 하나. beat 는 곡 처음부터의 박, dur 는 박 단위.
func _note(inst: String, midi: float, beat: float, dur: float, vel: float) -> void:
	var start := maxi(0, int((beat * spb + rng.randf_range(-0.003, 0.003)) * SR))
	var f := 440.0 * pow(2.0, (midi + tr - 69.0) / 12.0)
	var v := vel * rng.randf_range(0.93, 1.07) * clampf(pow(523.0 / f, 0.3), 0.55, 1.4)
	if inst == "bass":
		v *= 0.6
	if SUS.has(inst):
		var s: Array = SUS[inst]
		var atk: float = s[0]
		var hold := maxf(0.0, dur * spb - atk)
		for p: Array in s[3]:
			_sustain(start, f * p[0] * (1.0 + s[2]), v * p[1] * 0.5, atk, hold, s[1])
			_sustain(start, f * p[0] * (1.0 - s[2]), v * p[1] * 0.5, atk * 1.3, hold, s[1])
		return
	var d: Array = INST[inst]
	var dec: float = d[0] * pow(f / 440.0, d[1]) / ring
	for p: Array in d[4]:
		_partial(start, f * p[0], v * p[1], dec * p[2], dur * spb + float(d[2]), d[3])


func _build_perc() -> void:
	var prng := RandomNumberGenerator.new()
	prng.seed = 1225
	# 썰매 방울 네 가지: 높은 비화성 사인 묶음 + 잡음 조금
	for vi in 4:
		var n := int(0.16 * SR)
		var a := PackedFloat32Array()
		a.resize(n)
		var fr: Array = []
		for j in 7:
			fr.append(prng.randf_range(2900.0, 9800.0))
		var lp := 0.0
		for i in n:
			var t := float(i) / SR
			var s := 0.0
			for j in 7:
				s += sin(TAU * float(fr[j]) * t) * exp(-t * (38.0 + j * 9.0))
			var nz := prng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, nz, 0.5)
			a[i] = (s / 7.0 + (nz - lp) * 0.35 * exp(-t * 70.0)) * minf(1.0, i / 24.0)
		perc["sl%d" % vi] = a
	# 우드블록 높은 것/낮은 것
	for nm: String in ["tick", "tock"]:
		var f := 1560.0 if nm == "tick" else 1040.0
		var n := int(0.09 * SR)
		var a := PackedFloat32Array()
		a.resize(n)
		for i in n:
			var t := float(i) / SR
			a[i] = (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.41 * t) * exp(-t * 60.0)) * exp(-t * 75.0) * minf(1.0, i / 6.0)
		perc[nm] = a
	# 부드러운 큰북
	var nk := int(0.22 * SR)
	var kick := PackedFloat32Array()
	kick.resize(nk)
	var ph := 0.0
	for i in nk:
		var t := float(i) / SR
		ph += TAU * (52.0 + 70.0 * exp(-t * 38.0)) / SR
		kick[i] = sin(ph) * exp(-t * 17.0) * minf(1.0, i / 40.0)
	perc["kick"] = kick
	# 붓으로 치는 작은북
	var nb := int(0.13 * SR)
	var br := PackedFloat32Array()
	br.resize(nb)
	var l1 := 0.0
	var l2 := 0.0
	for i in nb:
		var t := float(i) / SR
		var nz := prng.randf_range(-1.0, 1.0)
		l1 = lerpf(l1, nz, 0.55)
		l2 = lerpf(l2, nz, 0.12)
		br[i] = (l1 - l2) * exp(-t * 34.0) * minf(1.0, i / 30.0)
	perc["brush"] = br
	# 트라이앵글
	var nt := int(0.9 * SR)
	var tri := PackedFloat32Array()
	tri.resize(nt)
	for i in nt:
		var t := float(i) / SR
		tri[i] = (sin(TAU * 4310.0 * t) + 0.6 * sin(TAU * 6120.0 * t) + 0.35 * sin(TAU * 8770.0 * t)) * exp(-t * 6.5) * minf(1.0, i / 12.0) / 1.95
	perc["tri"] = tri


func _hit(nm: String, beat: float, gain: float) -> void:
	var a: PackedFloat32Array = perc[nm]
	var i := posmod(maxi(0, int((beat * spb + rng.randf_range(-0.002, 0.002)) * SR)), L)
	for j in a.size():
		buf[i] += a[j] * gain
		i += 1
		if i >= L:
			i = 0


# ------------------------------------------------------------------ 편곡

func _bass(pat: String, inst: String, vel: float, ch: Array, b0: float, nbars: int, ts: float, lo: int) -> void:
	for bar in nbars:
		var bb := b0 + bar * ts
		match pat:
			"two":
				_bn(inst, ch, bb, 0, 1.7, vel, lo)
				if ts >= 4.0:
					_bn(inst, ch, bb + 2.0, 1, 1.5, vel * 0.85, lo)
			"waltz":
				_bn(inst, ch, bb, 0, 2.4, vel, lo)
			"hold":
				_bn(inst, ch, bb, 0, ts * 0.95, vel, lo)
				if ts >= 4.0 and _chord_at(ch, bb + 2.0) != _chord_at(ch, bb):
					_bn(inst, ch, bb + 2.0, 0, 1.9, vel * 0.9, lo)
			"march":
				for q in int(ts):
					_bn(inst, ch, bb + q, q % 2, 0.62, vel * (1.0 if q % 2 == 0 else 0.8), lo)
			"walk":
				for q in int(ts):
					_bn(inst, ch, bb + q, [0, 3, 1, 3][q % 4], 0.9, vel * (1.0 if q == 0 else 0.82), lo)
			"run8":
				for e in int(ts * 2.0):
					_bn(inst, ch, bb + e * 0.5, [0, 2, 1, 2][e % 4], 0.42, vel * (1.0 if e % 2 == 0 else 0.7), lo)
			"drive8":
				for e in int(ts * 2.0):
					_bn(inst, ch, bb + e * 0.5, 0 if e % 2 == 0 else 2, 0.4, vel * (1.0 if e % 4 == 0 else 0.72), lo)


## which: 0 베이스음, 1 5도, 2 한 옥타브 위 근음, 3 3도
func _bn(inst: String, ch: Array, beat: float, which: int, dur: float, vel: float, lo: int) -> void:
	var c := _chord_at(ch, beat)
	var m := _place(int(c[4]), lo)
	match which:
		1:
			m = _place(int(c[2]) + int((c[3] as Array)[2]), lo)
		2:
			m = _place(int(c[2]), lo) + 12
		3:
			m = _place(int(c[2]) + int((c[3] as Array)[1]), lo)
	_note(inst, m, beat, dur, vel)


func _comp(pat: String, inst: String, vel: float, ch: Array, b0: float, nbars: int, ts: float, lo: int) -> void:
	if pat == "pad" or pat == "roll":
		for c: Array in ch:
			var v := _voice(c, lo)
			for vi in v.size():
				if pat == "pad":
					_note(inst, v[vi], b0 + float(c[0]), float(c[1]), vel)
				else:
					_note(inst, v[vi], b0 + float(c[0]) + vi * 0.045 / spb, float(c[1]), vel * (0.9 + 0.1 * vi))
		return
	for bar in nbars:
		var bb := bar * ts
		match pat:
			"off":
				var beats: Array = [1.0, 3.0] if ts >= 4.0 else [1.0, 2.0]
				for q: float in beats:
					for m: int in _voice(_chord_at(ch, bb + q), lo):
						_note(inst, m, b0 + bb + q, 0.5, vel)
			"off8":
				for q in int(ts):
					for m: int in _voice(_chord_at(ch, bb + q + 0.5), lo):
						_note(inst, m, b0 + bb + q + 0.5, 0.4, vel)
			"arp8":
				for e in int(ts * 2.0):
					var v := _voice(_chord_at(ch, bb + e * 0.5), lo)
					v.append(int(v[0]) + 12)
					var order: Array = [0, 1, 2, 3, 2, 1, 2, 1] if ts >= 4.0 else [0, 1, 2, 3, 2, 1]
					_note(inst, v[order[e % order.size()]], b0 + bb + e * 0.5, 1.0, vel * (1.0 if e % 2 == 0 else 0.8))
			"arp4":
				for q in int(ts):
					var v := _voice(_chord_at(ch, bb + q), lo)
					v.append(int(v[0]) + 12)
					_note(inst, v[[0, 2, 1, 3][q % 4] if ts >= 4.0 else [0, 1, 2][q % 3]], b0 + bb + q, 1.5, vel)


func _perc(pat: String, vel: float, b0: float, nbars: int, ts: float) -> void:
	for bar in nbars:
		var bb := b0 + bar * ts
		match pat:
			"sl8":
				for e in int(ts * 2.0):
					_hit("sl%d" % rng.randi_range(0, 3), bb + e * 0.5, vel * (1.0 if e % 2 == 0 else 0.5))
			"sl4":
				for q in int(ts):
					_hit("sl%d" % rng.randi_range(0, 3), bb + q, vel * (1.0 if q == 0 else 0.75))
			"sl24":
				for q in int(ts):
					if q % 2 == 1 or (ts < 4.0 and q > 0):
						_hit("sl%d" % rng.randi_range(0, 3), bb + q, vel)
			"tick":
				for q in int(ts):
					_hit("tick" if q % 2 == 0 else "tock", bb + q, vel * (1.0 if q == 0 else 0.8))
			"tick8":
				for e in int(ts * 2.0):
					_hit("tick" if e % 2 == 0 else "tock", bb + e * 0.5, vel * (1.0 if e % 2 == 0 else 0.55))
			"kick":
				_hit("kick", bb, vel)
				if ts >= 4.0:
					_hit("kick", bb + 2.0, vel * 0.85)
			"kick4":
				for q in int(ts):
					_hit("kick", bb + q, vel * (1.0 if q % 2 == 0 else 0.7))
			"brush":
				for q in int(ts):
					if q % 2 == 1 or (ts < 4.0 and q > 0):
						_hit("brush", bb + q, vel)
			"tri":
				_hit("tri", bb, vel)


func _render(key: String, song: Dictionary, dump: bool, install: bool) -> void:
	var t0 := Time.get_ticks_msec()
	var ts: float = song["ts"]
	spb = 60.0 / float(song["bpm"])
	ring = song.get("ring", 1.0)
	tr = song.get("tr", 0)
	rng.seed = hash(key)
	var secs: Array = song["sec"]
	var starts: Array = []
	var total := 0.0
	for s: Dictionary in secs:
		starts.append(total)
		total += _bars(s["ch"]) * ts
	L = int(round(total * spb * SR))
	buf = PackedFloat32Array()
	buf.resize(L)
	buf.fill(0.0)
	var parsed: Array = []
	# 1) 가락(리드·겹침·화음 붙이기)
	for si in secs.size():
		var s: Dictionary = secs[si]
		var what := "%s#%d" % [key, si + 1]
		var ch := _parse_chords(s["ch"], ts, what)
		var mel: Array = _parse(s["mel"], ts, what) if s.has("mel") else []
		parsed.append([ch, mel])
		if s.has("mel") and _bars(s["mel"]) != _bars(s["ch"]):
			printerr("가락과 화음의 마디 수가 다름: %s (%d / %d)" % [what, _bars(s["mel"]), _bars(s["ch"])])
			failed = true
		var b0: float = starts[si]
		var gate: float = s.get("gate", 1.0)
		for n: Array in mel:
			var beat: float = n[0]
			var c := _chord_at(ch, beat)
			var strong := is_zero_approx(fmod(beat, ts)) or is_equal_approx(beat, float(c[0]))
			if strong and not _in_chord(c, n[2]) and si == _first_use(secs, si):
				warns += 1
				print("  경고 %s 마디 %d 박 %.1f: 가락 %s 이(가) 화음 구성음이 아님" % [what, int(beat / ts) + 1, fmod(beat, ts) + 1.0, _name(n[2])])
			if s.has("lead"):
				var ld: Array = s["lead"]
				_note(ld[0], int(n[2]) + int(ld[1]), b0 + beat, float(n[1]) * gate, float(ld[2]) * (1.06 if strong else 1.0))
			if s.has("dbl"):
				var db: Array = s["dbl"]
				_note(db[0], int(n[2]) + int(db[1]), b0 + beat, float(n[1]) * gate, db[2])
			if s.has("harm") and float(n[1]) >= 0.75 and _in_chord(c, n[2]):
				var hm: Array = s["harm"]
				var low := int(n[2]) - 3
				while not _in_chord(c, low):
					low -= 1
				_note(hm[0], low + int(hm[1]), b0 + beat, float(n[1]) * gate, hm[2])
		if dump and s.has("mel") and si == _first_use(secs, si):
			_dump(what, mel, ts)
	var lead_only := buf.duplicate()
	# 2) 반주
	for si in secs.size():
		var s: Dictionary = secs[si]
		var ch: Array = parsed[si][0]
		var b0: float = starts[si]
		var nb := _bars(s["ch"])
		for x: Array in s.get("x", []):
			for n: Array in _parse(x[1], ts, "%s#%d/%s" % [key, si + 1, x[0]]):
				_note(x[0], int(n[2]) + int(x[2]), b0 + float(n[0]), float(n[1]) * (float(x[4]) if x.size() > 4 else 1.0), x[3])
		if s.has("bass"):
			var bs: Array = s["bass"]
			_bass(bs[0], bs[1], bs[2], ch, b0, nb, ts, bs[3] if bs.size() > 3 else 40)
		for cp: Array in s.get("comp", []):
			_comp(cp[0], cp[1], cp[2], ch, b0, nb, ts, cp[3] if cp.size() > 3 else 55)
		for pc: Array in s.get("perc", []):
			_perc(pc[0], pc[1], b0, nb, ts)
	_master(key, lead_only, Time.get_ticks_msec() - t0, install)


## 같은 가락 문자열을 처음 쓰는 구간 번호(경고·덤프를 한 번만 내려고)
func _first_use(secs: Array, si: int) -> int:
	for j in si:
		if secs[j].get("mel", "") == secs[si].get("mel", "") and secs[j]["ch"] == secs[si]["ch"]:
			return j
	return si


func _dump(what: String, mel: Array, ts: float) -> void:
	var line := ""
	var bar := -1
	for n: Array in mel:
		var b := int(float(n[0]) / ts + 0.0001)
		if b != bar:
			if bar >= 0:
				print("    ", line)
			bar = b
			line = "%s 마디 %2d:" % [what, b + 1]
		line += " %s(%s)" % [_name(n[2]), String.num(n[1], 2)]
	print("    ", line)


func _master(key: String, lead_only: PackedFloat32Array, ms: int, install: bool) -> void:
	var sum := 0.0
	var sum_lead := 0.0
	var sum_acc := 0.0
	for i in L:
		var x := buf[i]
		var l := lead_only[i]
		sum += x * x
		sum_lead += l * l
		sum_acc += (x - l) * (x - l)
	var rms := sqrt(sum / L)
	var g := TARGET_RMS / maxf(rms, 0.000001)
	# 음량 맞추고, 0.6 을 넘는 봉우리만 부드럽게 눌러 0.8 아래로
	var peak := 0.0
	var pressed := 0
	sum = 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var a1 := 1.0 - exp(-TAU * 250.0 / SR)
	var a2 := 1.0 - exp(-TAU * 2000.0 / SR)
	var e_lo := 0.0
	var e_mid := 0.0
	var e_hi := 0.0
	var win := 0.0
	var quiet := 0
	var wn := SR / 2
	for i in L:
		var x := buf[i] * g
		var ax := absf(x)
		if ax > 0.6:
			x = signf(x) * (0.6 + 0.19 * tanh((ax - 0.6) / 0.19))
			pressed += 1
		buf[i] = x
		peak = maxf(peak, absf(x))
		sum += x * x
		lp1 += a1 * (x - lp1)
		lp2 += a2 * (x - lp2)
		e_lo += lp1 * lp1
		e_mid += (lp2 - lp1) * (lp2 - lp1)
		e_hi += (x - lp2) * (x - lp2)
		win += x * x
		if i % wn == wn - 1:
			if sqrt(win / wn) < 0.003:
				quiet += 1
			win = 0.0
	rms = sqrt(sum / L)
	var e_all := e_lo + e_mid + e_hi
	var seam := absf(buf[0] - buf[L - 1])
	var step := 0.0
	for i in range(1, 2000):
		step = maxf(step, absf(buf[i] - buf[i - 1]))
	var bytes := PackedByteArray()
	bytes.resize(L * 2)
	var clipped := 0
	for i in L:
		var s := int(round(buf[i] * 32767.0))
		if absi(s) >= 32767:
			clipped += 1
		bytes.encode_s16(i * 2, clampi(s, -32767, 32767))
	var path := OUT_DIR + key + ".wav"
	_write_wav(path, bytes)
	if install:
		_write_wav("res://assets/audio/bgm_%s.wav" % key, bytes)
	print("STAT %-10s len=%5.1fs peak=%.3f rms=%.1fdB lead/acc=%+.1fdB seam=%.4f(step %.4f) clip=%d pressed=%d quiet=%d lo/mid/hi=%2.0f/%2.0f/%2.0f%% render=%.1fs" % [
		key, float(L) / SR, peak, 20.0 * log(rms) / log(10.0),
		10.0 * log(maxf(sum_lead, 1e-9) / maxf(sum_acc, 1e-9)) / log(10.0),
		seam, step, clipped, pressed, quiet,
		100.0 * e_lo / e_all, 100.0 * e_mid / e_all, 100.0 * e_hi / e_all, ms / 1000.0])


func _write_wav(path: String, data: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("쓰기 실패: ", path)
		failed = true
		return
	f.store_string("RIFF")
	f.store_32(4 + 24 + 8 + data.size() + 8 + 60)
	f.store_string("WAVEfmt ")
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(SR)
	f.store_32(SR * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_string("data")
	f.store_32(data.size())
	f.store_buffer(data)
	# 반복 구간 정보(Godot 가 가져올 때 "WAV 에서 감지"로 루프를 켠다)
	f.store_string("smpl")
	f.store_32(60)
	for v: int in [0, 0, 1000000000 / SR, 60, 0, 0, 0, 1, 0, 0, 0, 0, data.size() / 2, 0, 0]:
		f.store_32(v)
	f.close()
