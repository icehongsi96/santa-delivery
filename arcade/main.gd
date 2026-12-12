extends Node
## 산타의 겨울 오락실 - 게임 12개를 한데 모은 껍데기.
## 메뉴를 보여 주고, 고른 게임을 띄우고, 최고 기록·소리·설정을 맡는다.
## 게임 하나만 바로 띄우기: godot --path . -- --game=g01_snowball
##
## 게임 쪽 약속(games/<id>/game.gd, 어떤 Node 든 됨):
##   껍데기가 넣어 주는 값  shell, id, info, quick(제목 화면 건너뛰기)
##   검증 도구가 쓰는 값    auto, phase(0 제목 · 1 진행 · 2 결과), score, t, paused, start()
##   M(소리)·F11(전체 화면)은 껍데기가 맡으니 게임에서 다시 처리하지 않는다.
##   끝내기·다시 시작은 show_menu() · restart_game(), 기록은 submit_score() 로 넘긴다.

# music: 그 게임에서 흐르는 배경음악(assets/audio). bgm_ 로 시작하는 곡은 tools/make_music.gd 가 합성한 캐럴.
const GAMES := [
	{"id": "g01_snowball", "name": "눈싸움 대작전", "tag": "눈사람이 방어선에 닿기 전에 쓰러뜨려라. 스킬 진화 · 강화 · 방치형",
		"keys": "마을: WASD 이동 · Space 점프 · E 가게 들어가기   싸움: A/D 이동 · 1 2 3 카드 · B 작업실 · F 빠르기", "model": "snowman-hat", "music": "bgm_godrest.wav"},
	{"id": "g02_catch", "name": "선물 받기", "tag": "하늘에서 떨어지는 선물을 자루에 담아라",
		"keys": "A/D 이동 · Space 대시", "model": "present-a-round", "music": "bgm_deck.wav"},
	{"id": "g03_runner", "name": "루돌프 달리기", "tag": "장애물을 피해 눈길을 끝없이 달려라",
		"keys": "A/D 줄 바꾸기 · Space 점프 · S 빨리 내려오기", "model": "reindeer", "music": "bgm_jingle.wav"},
	{"id": "g04_stack", "name": "선물 탑 쌓기", "tag": "딱 맞춰 떨어뜨려 하늘까지 쌓아라",
		"keys": "Space 또는 클릭으로 떨어뜨리기", "model": "@stack", "music": "bgm_angels.wav"},
	{"id": "g05_jump", "name": "선물 징검다리", "tag": "힘을 모아 다음 선물 상자로 폴짝",
		"keys": "Space(또는 클릭) 꾹 눌러 힘 모으기 · 떼면 점프", "model": "santa-claus", "music": "bgm_jolly.wav"},
	{"id": "g06_whack", "name": "눈사람 잡기", "tag": "튀어나오는 장난꾸러기 눈사람을 톡톡",
		"keys": "QWE · ASD · ZXC 또는 마우스 클릭", "model": "snowman", "music": "bgm_wewish.wav"},
	{"id": "g07_breakout", "name": "선물 벽돌깨기", "tag": "눈덩이를 튕겨 선물 벽을 무너뜨려라",
		"keys": "A/D 또는 마우스 이동 · Space(또는 클릭) 발사", "model": "@wall", "music": "bgm_dingdong.wav"},
	{"id": "g08_ice", "name": "얼음 호수 퍼즐", "tag": "미끄러운 얼음 위에서 썰매까지 가는 길 찾기",
		"keys": "방향키 미끄러지기 · Z 되돌리기 · R 이 단계 다시 · H 힌트", "model": "sled-long", "music": "bgm_silent.wav"},
	{"id": "g09_memory", "name": "카드 짝 맞추기", "tag": "같은 그림 두 장을 기억해서 찾아라",
		"keys": "방향키 + Space 또는 마우스 클릭", "model": "@cards", "music": "bgm_tannenbaum.wav"},
	{"id": "g10_sort", "name": "선물 분류 공장", "tag": "밀려오는 선물을 색깔별 자루에 쏙쏙",
		"keys": "← ↓ → 같은 색 자루로 · ↑ 석탄은 난로로 (A S D W · 클릭도 됨)", "model": "@rgb", "music": "bgm_wenceslas.wav"},
	{"id": "g11_delivery", "name": "산타의 선물 배달", "tag": "썰매를 몰아 굴뚝마다 선물을 떨어뜨려라",
		"keys": "A/D 좌우 · W/S 고도 · Space 선물 · C 시점 · N 음악 · V 꾸밈", "model": "@sleigh", "music": "music_game.mp3"},
	{"id": "g12_workshop", "name": "산타의 선물 공방", "tag": "떨어지는 블록을 맞춰 줄을 지우는 크리스마스 퍼즐",
		"keys": "← → 이동 · ↑ 회전 · ↓ 내리기 · Space 떨어뜨리기 · C 보관 · F 산타 타임", "model": "@blocks", "music": "bgm_bells.wav"},
]
const SAVE_PATH := "user://arcade.cfg"
const FALLBACK_MUSIC := "music_game.mp3"
const AUDIO_DIR := "res://assets/audio/"
const WAVS := ["deliver", "deliver_gold", "drop", "miss", "jingle", "start", "timeup", "tick"]
# 직접 만들어 내는 효과음: [파형(0 사인·1 세모·2 잡음), 시작 Hz, 끝 Hz, 길이, 감쇠, 크기, 지연]
const SYNTH := {
	"jump": [[0, 330.0, 660.0, 0.16, 1.2, 0.4, 0.0]],
	"pop": [[0, 760.0, 320.0, 0.09, 1.5, 0.45, 0.0]],
	"hit": [[2, 2500.0, 600.0, 0.12, 2.0, 0.6, 0.0], [0, 200.0, 90.0, 0.12, 1.5, 0.4, 0.0]],
	"thud": [[0, 150.0, 55.0, 0.2, 1.6, 0.6, 0.0], [2, 900.0, 300.0, 0.07, 2.0, 0.35, 0.0]],
	"coin": [[0, 988.0, 988.0, 0.07, 0.6, 0.32, 0.0], [0, 1319.0, 1319.0, 0.22, 1.6, 0.32, 0.07]],
	"click": [[1, 900.0, 900.0, 0.035, 1.0, 0.3, 0.0]],
	"tap": [[0, 520.0, 470.0, 0.05, 1.5, 0.35, 0.0]],
	"whoosh": [[2, 600.0, 4000.0, 0.22, 0.8, 0.4, 0.0]],
	"bounce": [[0, 420.0, 720.0, 0.08, 1.2, 0.4, 0.0]],
	"flip": [[2, 5000.0, 2000.0, 0.05, 1.5, 0.3, 0.0], [0, 640.0, 900.0, 0.06, 1.2, 0.2, 0.01]],
	"win": [[1, 523.0, 523.0, 0.12, 0.8, 0.3, 0.0], [1, 659.0, 659.0, 0.12, 0.8, 0.3, 0.12],
		[1, 784.0, 784.0, 0.12, 0.8, 0.3, 0.24], [1, 1047.0, 1047.0, 0.45, 1.4, 0.32, 0.36]],
	"lose": [[1, 392.0, 392.0, 0.18, 0.8, 0.3, 0.0], [1, 330.0, 330.0, 0.18, 0.8, 0.3, 0.18],
		[1, 262.0, 247.0, 0.4, 1.2, 0.3, 0.36]],
	"bad": [[1, 220.0, 160.0, 0.22, 0.9, 0.4, 0.0], [2, 800.0, 300.0, 0.1, 2.0, 0.25, 0.0]],
	"power": [[0, 440.0, 1320.0, 0.32, 0.9, 0.3, 0.0], [0, 660.0, 1980.0, 0.32, 0.9, 0.15, 0.03]],
	"slide": [[2, 3000.0, 800.0, 0.3, 1.2, 0.3, 0.0]],
	"crack": [[2, 8000.0, 3000.0, 0.06, 2.5, 0.5, 0.0], [2, 2000.0, 500.0, 0.15, 2.0, 0.3, 0.02]],
}

static var boot_game := ""      # 메뉴를 건너뛰고 바로 띄울 게임(검증용)
static var test_mode := false   # 검증 중에는 기록을 읽지도 쓰지도 않는다

var font: SystemFont
var cfg := ConfigFile.new()
var muted := false
var game: Node
var menu: Control
var backdrop: Node3D
var current := ""
var last_index := 0
var _music: AudioStreamPlayer
var _music_file := ""
var _music_bus := -1
const SYNTH_MUSIC_DB := -10.0   # 합성한 캐럴의 재생 크기(녹음된 곡 -11dB 과 실제 크기가 비슷해지는 값)
# 합성한 곡에 얹는 울림 [젖은 소리 양, 방 크기]. 느린 곡은 넉넉히, 빠른 곡은 가락이 뭉개지지 않게 적게.
const ROOM_DEFAULT := [0.2, 0.55]
const ROOM := {
	"bgm_silent.wav": [0.3, 0.7], "bgm_angels.wav": [0.27, 0.66], "bgm_tannenbaum.wav": [0.26, 0.64],
	"bgm_dingdong.wav": [0.23, 0.6],
	"bgm_jingle.wav": [0.15, 0.5], "bgm_wewish.wav": [0.15, 0.5], "bgm_godrest.wav": [0.16, 0.52],
	"bgm_bells.wav": [0.17, 0.55],
}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _streams := {}
var _toast: Label
var _toast_t := 0.0


func _ready() -> void:
	randomize()
	Engine.time_scale = 1.0
	DisplayServer.window_set_title("산타의 겨울 오락실")
	font = SystemFont.new()
	font.font_names = PackedStringArray([
		"Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
	if not test_mode:
		cfg.load(SAVE_PATH)
	muted = bool(cfg.get_value("audio", "muted", false))
	AudioServer.set_bus_mute(0, muted)
	_build_audio()
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_toast = preload("res://common/ui.gd").label(font, 22)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast.offset_left = -24.0
	_toast.offset_right = -24.0
	_toast.offset_top = -50.0
	_toast.offset_bottom = -16.0
	_toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.visible = false
	layer.add_child(_toast)

	var want := boot_game
	boot_game = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="):
			want = a.substr(7)
	if want != "" and has_game(want):
		start_game(want)
	else:
		show_menu()


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		# 일시정지 중(시간 배율 0)에도 사라지도록 실제 시간으로 센다
		_toast_t -= maxf(delta, 0.016)
		_toast.visible = _toast_t > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M:
			muted = not muted
			AudioServer.set_bus_mute(0, muted)
			cfg.set_value("audio", "muted", muted)
			_save()
			toast("소리 끔" if muted else "소리 켬")
		elif event.physical_keycode == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func toast(text: String) -> void:
	_toast.text = text
	_toast_t = 1.6
	_toast.visible = true


# ---------------------------------------------------------------- 게임 바꾸기

func game_info(game_id: String) -> Dictionary:
	for g: Dictionary in GAMES:
		if g["id"] == game_id:
			return g
	return {}


func has_game(game_id: String) -> bool:
	return ResourceLoader.exists("res://games/%s/game.gd" % game_id)


func _clear() -> void:
	Engine.time_scale = 1.0
	_music.stream_paused = false
	_music.pitch_scale = 1.0
	for n: Node in [game, menu, backdrop]:
		if n and is_instance_valid(n):
			n.queue_free()
	game = null
	menu = null
	backdrop = null


func start_game(game_id: String, quick := false) -> void:
	_clear()
	current = game_id
	for i in GAMES.size():
		if GAMES[i]["id"] == game_id:
			last_index = i
	var script := load("res://games/%s/game.gd" % game_id) as GDScript
	if script == null or not script.can_instantiate():
		# 게임 파일이 깨졌을 때 멈추지 않고 메뉴로 돌아간다
		current = ""
		toast("이 게임을 불러오지 못했어요")
		_show_menu.call_deferred()
		return
	game = script.new() as Node
	if game == null:
		current = ""
		toast("이 게임을 불러오지 못했어요")
		_show_menu.call_deferred()
		return
	game.set("shell", self)
	game.set("id", game_id)
	game.set("info", game_info(game_id))
	game.set("quick", quick)
	add_child(game)


## 같은 게임을 처음부터 다시(제목 화면 없이).
func restart_game() -> void:
	start_game.call_deferred(current, true)


func show_menu() -> void:
	_show_menu.call_deferred()


func _show_menu() -> void:
	_clear()
	current = ""
	backdrop = (load("res://common/backdrop.gd") as GDScript).new() as Node3D
	backdrop.set("shell", self)
	backdrop.set("backdrop", true)
	add_child(backdrop)
	menu = (load("res://common/menu.gd") as GDScript).new() as Control
	menu.set("shell", self)
	add_child(menu)
	play_music("music_title.mp3")


# ---------------------------------------------------------------- 기록

func best(game_id: String) -> int:
	return int(cfg.get_value("best", game_id, 0))


## 점수를 기록하고, 신기록이면 true.
## count_play 를 끄면 판 수는 세지 않는다(같은 판의 점수를 고쳐 넣을 때).
func submit_score(game_id: String, value: int, count_play := true) -> bool:
	if count_play:
		cfg.set_value("plays", game_id, int(cfg.get_value("plays", game_id, 0)) + 1)
	var is_new := value > best(game_id)
	if is_new:
		cfg.set_value("best", game_id, value)
	_save()
	return is_new


func _save() -> void:
	if not test_mode:
		cfg.save(SAVE_PATH)


## 게임마다 따로 두는 설정(시점, 고른 음악 등). 같은 저장 파일의 "opt.<게임 id>" 칸에 들어간다.
func opt(game_id: String, key: String, fallback: Variant) -> Variant:
	return cfg.get_value("opt." + game_id, key, fallback)


func set_opt(game_id: String, key: String, value: Variant, save_now := true) -> void:
	cfg.set_value("opt." + game_id, key, value)
	if save_now:
		_save()


func save_opts() -> void:
	_save()


## 자동 검증 중인지(기록을 읽고 쓰지 않는 상태).
func is_testing() -> bool:
	return test_mode


# ---------------------------------------------------------------- 소리

func _build_audio() -> void:
	# 음악만 지나가는 길(Music)을 따로 둔다. 합성한 곡을 틀 때만 여기에 울림을 끼운다(_set_room).
	_music_bus = AudioServer.get_bus_index("Music")
	if _music_bus < 0:
		_music_bus = AudioServer.bus_count
		AudioServer.add_bus(_music_bus)
		AudioServer.set_bus_name(_music_bus, "Music")
		AudioServer.set_bus_send(_music_bus, "Master")
	_music = AudioStreamPlayer.new()
	_music.volume_db = -11.0
	_music.bus = "Music"
	add_child(_music)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for n: String in WAVS:
		var path := AUDIO_DIR + n + ".wav"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for n: String in SYNTH:
		_streams[n] = _tone(SYNTH[n])


## 간단한 소리 합성: 여러 겹의 음을 더해 짧은 효과음을 만든다.
func _tone(layers: Array) -> AudioStreamWAV:
	var rate := 22050.0
	var total := 0.0
	for l: Array in layers:
		total = maxf(total, float(l[6]) + float(l[3]))
	var n := int(total * rate) + 2
	var buf := PackedFloat32Array()
	buf.resize(n)
	for l: Array in layers:
		var wave: int = l[0]
		var f0: float = l[1]
		var f1: float = l[2]
		var count := int(float(l[3]) * rate)
		var decay: float = l[4]
		var vol: float = l[5]
		var first := int(float(l[6]) * rate)
		var ph := 0.0
		var lp := 0.0
		for i in count:
			var k := float(i) / float(count)
			var f := lerpf(f0, f1, k)
			var s := 0.0
			if wave == 2:
				# 잡음: 주파수 값은 거름 세기(낮을수록 둔탁)
				lp = lerpf(lp, randf_range(-1.0, 1.0), clampf(f / 8000.0, 0.02, 1.0))
				s = lp
			else:
				ph += f / rate
				s = sin(TAU * ph) if wave == 0 else 2.0 * absf(2.0 * fposmod(ph, 1.0) - 1.0) - 1.0
			var e := pow(1.0 - k, decay) * minf(float(i) / (rate * 0.004), 1.0)
			buf[first + i] += s * e * vol
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(rate)
	w.stereo = false
	w.data = data
	return w


func sfx(sfx_name: String, pitch := 1.0, vol_db := 0.0) -> void:
	if not _streams.has(sfx_name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.pitch_scale = pitch
	p.volume_db = vol_db - 3.0
	p.play()


## 게임 목록 표에 적힌 그 게임의 배경음악을 튼다.
func play_game_music(game_id: String, fallback := FALLBACK_MUSIC) -> void:
	play_music(str(game_info(game_id).get("music", fallback)))


func play_music(file: String) -> void:
	if not ResourceLoader.exists(AUDIO_DIR + file):
		file = FALLBACK_MUSIC   # 곡 파일이 없으면 기본 곡으로
	if file == _music_file and _music.playing:
		return
	var path := AUDIO_DIR + file
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_begin = 0
			w.loop_end = int(round(w.get_length() * w.mix_rate))
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	# 합성한 캐럴(모노)은 울림을 얹어 넓게, 녹음된 곡은 그대로
	var synth := file.begins_with("bgm_")
	_set_room(file if synth else "")
	_music.volume_db = SYNTH_MUSIC_DB if synth else -11.0
	_music_file = file
	_music.stream = stream
	_music.pitch_scale = 1.0
	_music.stream_paused = false
	_music.play()


## 음악 길의 울림을 곡에 맞춰 새로 끼운다(file 이 비면 뺀다).
## 켜고 끄는 대신 매번 새것으로 갈아서, 앞 곡의 잔향이 새 곡 첫머리에 섞이지 않게 한다.
func _set_room(file: String) -> void:
	if _music_bus < 0:
		return
	for i in range(AudioServer.get_bus_effect_count(_music_bus) - 1, -1, -1):
		if AudioServer.get_bus_effect(_music_bus, i) is AudioEffectReverb:
			AudioServer.remove_bus_effect(_music_bus, i)
	if file == "":
		return
	var amount: Array = ROOM.get(file, ROOM_DEFAULT)
	var room := AudioEffectReverb.new()
	room.wet = amount[0]
	room.room_size = amount[1]
	room.dry = 1.0
	room.damping = 0.5
	room.spread = 1.0
	room.predelay_msec = 35.0
	room.predelay_feedback = 0.1
	room.hipass = 0.2
	AudioServer.add_bus_effect(_music_bus, room, 0)


func stop_music() -> void:
	_music.stop()
	_music_file = ""


func pause_music(on: bool) -> void:
	_music.stream_paused = on


## 음악 빠르기(1.0 = 원래). 콤보에 따라 살짝 빨라지는 연출 등에 쓴다.
func set_music_pitch(pitch: float) -> void:
	_music.pitch_scale = clampf(pitch, 0.5, 2.0)


func music_pitch() -> float:
	return _music.pitch_scale
