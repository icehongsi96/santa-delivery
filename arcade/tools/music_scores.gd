extends RefCounted
## 오락실 배경음악 악보. 모두 퍼블릭 도메인 캐럴이고, 편곡은 이 파일에서 직접 했다.
## 표기: 음이름+옥타브[:박] (기본 1박), r = 쉼표, | = 마디. 화음은 "C | G:2 C:2" 처럼 마디마다.
## 구간(sec) 하나: mel 가락, ch 화음, lead [악기, 옮김(반음), 세기], dbl 겹침, harm 아래 화음음,
##   x 따로 적은 성부 [[악기, 악보, 옮김, 세기(, 길이 배수)]], bass [꼴, 악기, 세기(, 가장 낮은 음)],
##   comp [[꼴, 악기, 세기(, 가장 낮은 음)]], perc [[꼴, 세기]], gate 가락 음 길이 배수


func songs() -> Dictionary:
	return {
		"godrest": _godrest(), "deck": _deck(), "jingle": _jingle(), "angels": _angels(),
		"jolly": _jolly(), "wewish": _wewish(), "dingdong": _dingdong(), "silent": _silent(),
		"tannenbaum": _tannenbaum(), "wenceslas": _wenceslas(), "bells": _bells(),
	}


func _s(mel: String, ch: String, opts: Dictionary) -> Dictionary:
	var d := opts.duplicate()
	d["mel"] = mel
	d["ch"] = ch
	return d


func _rep(bar: String, n: int) -> String:
	var a := PackedStringArray()
	for i in n:
		a.append(bar)
	return " | ".join(a)


# ------------------------------------------------------------ g02 선물 받기
## Deck the Halls (웨일스 전래 가락) — 다장조, 밝고 통통
func _deck() -> Dictionary:
	var a := "G4:1.5 F4:.5 E4 D4 | C4 D4 E4 C4 | D4:.5 E4:.5 F4:.5 D4:.5 E4:1.5 D4:.5 | C4 B3 C4:2"
	var b := "D4:1.5 E4:.5 F4 D4 | E4:1.5 F4:.5 G4 D4 | E4:.5 F#4:.5 G4 A4:.5 B4:.5 C5 | B4 A4 G4:2"
	var c := "G4:1.5 F4:.5 E4 D4 | C4 D4 E4 C4 | A4:.5 A4:.5 A4:.5 A4:.5 G4:1.5 F4:.5 | E4 D4 C4:2"
	var ca := "C | C | G7:2 C:2 | C:1 G:1 C:2"
	var cb := "G7 | C:3 G:1 | C:1 G:1 D7:2 | G:1 D7:1 G:2"
	var cc := "C | C | F:2 C:1 G7:1 | C:1 G7:1 C:2"
	var p1 := {
		"lead": ["glock", 12, 0.85], "bass": ["two", "bass", 0.60],
		"comp": [["off", "pizz", 0.20]], "perc": [["sl4", 0.10]],
	}
	var p2 := {
		"lead": ["glock", 12, 0.85], "dbl": ["mbox", 24, 0.22], "harm": ["cel", 12, 0.34],
		"bass": ["walk", "bass", 0.58], "comp": [["off", "pizz", 0.20], ["arp8", "harp", 0.13, 60]],
		"perc": [["sl8", 0.10], ["kick", 0.30]],
	}
	return {"bpm": 124, "ts": 4.0, "sec": [
		_s(a, ca, p1), _s(a, ca, p1), _s(b, cb, p1), _s(c, cc, p1),
		_s(a, ca, p2), _s(a, ca, p2), _s(b, cb, p2), _s(c, cc, p2),
	]}


# ------------------------------------------------------------ g03 루돌프 달리기
## Jingle Bells (J. Pierpont, 1857) — 라장조(악보는 다장조, 2반음 올림), 빠르게
func _jingle() -> Dictionary:
	var h1 := "E4 E4 E4:2 | E4 E4 E4:2 | E4 G4 C4:1.5 D4:.5 | E4:4"
	var h2 := "F4 F4 F4:1.5 F4:.5 | F4 E4 E4 E4:.5 E4:.5 | E4 D4 D4 E4 | D4:2 G4:2"
	var h4 := "F4 F4 F4:1.5 F4:.5 | F4 E4 E4 E4:.5 E4:.5 | G4 G4 F4 D4 | C4:4"
	var v1 := "G3 E4 D4 C4 | G3:3 G3:.5 G3:.5 | G3 E4 D4 C4 | A3:4"
	var v2 := "A3 F4 E4 D4 | B3:4 | G4 G4 F4 D4 | E4:4"
	var v3 := "G3 E4 D4 C4 | G3:4 | G3 E4 D4 C4 | A3:3 A3"
	var v4 := "A3 F4 E4 D4 | G4 G4 G4 G4 | A4 G4 F4 D4 | C4:2 G4:2"
	var cc := "C | C | C | C"
	var c2 := "F | F:1 C:3 | Am:1 D7:3 | G:2 G7:2"
	var c4 := "F | F:1 C:3 | G7 | C"
	var p1 := {
		"lead": ["glock", 12, 0.85], "bass": ["two", "bass", 0.58],
		"comp": [["off", "pizz", 0.20]], "perc": [["sl8", 0.11]],
	}
	var pv := {
		"lead": ["cel", 12, 0.95], "dbl": ["mbox", 24, 0.16], "bass": ["run8", "bass", 0.44],
		"comp": [["off", "pizz", 0.19]], "perc": [["sl8", 0.10], ["kick", 0.28]],
	}
	var p2 := {
		"lead": ["glock", 12, 0.85], "dbl": ["mbox", 24, 0.22], "harm": ["cel", 12, 0.34],
		"bass": ["run8", "bass", 0.46], "comp": [["off8", "pizz", 0.15], ["arp8", "harp", 0.11, 60]],
		"perc": [["sl8", 0.12], ["kick", 0.30], ["brush", 0.10]],
	}
	return {"bpm": 150, "ts": 4.0, "tr": 2, "sec": [
		_s(h1, cc, p1), _s(h2, c2, p1), _s(h1, cc, p1), _s(h4, c4, p1),
		_s(v1, "C | C | C | F", pv), _s(v2, "Dm | G | G7 | C", pv),
		_s(v3, "C | C | C | F", pv), _s(v4, "F | C | Dm:1 G7:3 | C:2 G7:2", pv),
		_s(h1, cc, p2), _s(h2, c2, p2), _s(h1, cc, p2), _s(h4, c4, p2),
	]}


# ------------------------------------------------------------ g01 눈싸움 대작전
## God Rest Ye Merry, Gentlemen (영국 전래) — 마단조, 빠른 행진
func _godrest() -> Dictionary:
	var g1 := "E4 B4 B4 A4 | G4 F#4 E4 D4 | E4 F#4 G4 A4 | B4:3 E4"
	var g2 := "E4 B4 B4 A4 | G4 F#4 E4 D4 | E4 F#4 G4 A4 | B4:3 B4"
	var g3 := "C5 A4 B4 C5 | D5 E5 B4 A4 | G4 E4 F#4 G4 | A4:2 G4 A4"
	var g4 := "B4:2 C5 B4 | A4:2 G4 F#4 | E4:2 G4 F#4 | E4:2 A4:2"
	var g5 := "G4 A4 B4 C5 | D5 E5 B4 A4 | G4 F#4 E4:2 | r:3 E4"
	var c1 := "Em | Em:3 D:1 | C | B7"
	var c1e := "Em | Em:3 D:1 | C | B7:3 Em:1"   # 끝 박의 못갖춘마디(미)가 B7 의 레#과 부딪히지 않게
	var c3 := "Am | G | Em | D"
	var c4 := "G | D | Em | Em:2 Am:2"
	var c5 := "G:3 Am:1 | D:2 B7:2 | Em | B7:2 Em:2"
	var p1 := {
		"lead": ["cel", 12, 0.95], "bass": ["march", "bass", 0.50],
		"comp": [["off", "pizz", 0.20]], "perc": [["kick", 0.34], ["brush", 0.10]],
	}
	var p2 := {
		"lead": ["glock", 12, 0.80], "dbl": ["bell", 0, 0.26], "harm": ["cel", 12, 0.32],
		"bass": ["drive8", "bass", 0.42], "comp": [["off8", "pizz", 0.16], ["pad", "pad", 0.07, 55]],
		"perc": [["kick4", 0.34], ["brush", 0.12], ["sl8", 0.07]],
	}
	return {"bpm": 128, "ts": 4.0, "sec": [
		_s(g1, c1e, p1), _s(g2, c1, p1), _s(g3, c3, p1), _s(g4, c4, p1), _s(g5, c5, p1),
		_s(g1, c1e, p2), _s(g2, c1, p2), _s(g3, c3, p2), _s(g4, c4, p2), _s(g5, c5, p2),
	]}


# ------------------------------------------------------------ g10 선물 분류 공장
## Good King Wenceslas (가락은 13세기 "Tempus adest floridum") — 사장조, 태엽 행진
func _wenceslas() -> Dictionary:
	var w1 := "G4 G4 G4 A4 | G4 G4 D4:2 | E4 D4 E4 F#4 | G4:2 G4:2"
	var w3 := "D5 C5 B4 A4 | B4 A4 G4:2 | E4 D4 E4 F#4 | G4:2 G4:2"
	var w4 := "D4 D4 E4 F#4 | G4 G4 A4:2 | D5 C5 B4 A4 | G4:2 C5:2 | G4:4 | r:4"
	var c1 := "G | G:2 D:2 | C:2 Am:1 D:1 | G:2 C:1 G:1"
	var c3 := "G:2 Em:2 | G:1 D:1 Em:2 | C:2 Am:1 D:1 | G:2 C:1 G:1"
	var c4 := "G:2 C:1 D:1 | G:2 D:2 | G:2 Em:2 | G:2 C:2 | G | G:2 D7:2"
	var p1 := {
		"lead": ["xylo", 12, 1.0], "dbl": ["glock", 12, 0.46], "gate": 0.7,
		"bass": ["march", "bass", 0.44], "comp": [["off", "pizz", 0.20]], "perc": [["tick8", 0.13]],
	}
	var p2 := {
		"lead": ["glock", 12, 0.82], "dbl": ["xylo", 24, 0.36], "harm": ["cel", 12, 0.32], "gate": 0.8,
		"bass": ["march", "bass", 0.44], "comp": [["off", "pizz", 0.19], ["arp8", "mbox", 0.12, 67]],
		"perc": [["tick8", 0.13], ["kick", 0.30], ["brush", 0.09]],
	}
	return {"bpm": 124, "ts": 4.0, "sec": [
		_s(w1, c1, p1), _s(w1, c1, p1), _s(w3, c3, p1), _s(w4, c4, p1),
		_s(w1, c1, p2), _s(w1, c1, p2), _s(w3, c3, p2), _s(w4, c4, p2),
	]}


# ------------------------------------------------------------ g04 선물 탑 쌓기
## Angels We Have Heard on High (프랑스 전래 "Les anges dans nos campagnes") — 바장조(5반음 올림), 차분하게
func _angels() -> Dictionary:
	var a1 := "E4 E4 E4 G4 | G4:1.5 F4:.5 E4:2 | E4 D4 E4 G4 | E4:1.5 D4:.5 C4:2"
	var gl := "G4:2 A4:.5 G4:.5 F4:.5 E4:.5 | F4:2 G4:.5 F4:.5 E4:.5 D4:.5 | E4:2 F4:.5 E4:.5 D4:.5 C4:.5 | D4:1.5 G3:.5 G3:2"
	var e1 := "C4 D4 E4 F4 | E4:2 D4:2"
	var e2 := "C4 D4 E4 F4 | E4:2 D4:2 | C4:4 | r:4"
	var ca := "C | G:2 C:2 | C:2 Em:2 | C"
	var cg := "C:2 Am:2 | Dm:2 G:2 | C:2 F:2 | G"
	var p1 := {
		"lead": ["cel", 12, 0.95], "bass": ["hold", "bass", 0.46], "comp": [["pad", "pad", 0.075, 53]],
	}
	var p2 := {
		"lead": ["cel", 12, 0.95], "dbl": ["mbox", 24, 0.16], "bass": ["two", "bass", 0.48],
		"comp": [["pad", "pad", 0.075, 53], ["arp8", "harp", 0.11, 55]],
	}
	var p3 := {
		"lead": ["cel", 12, 0.95], "bass": ["two", "bass", 0.50],
		"comp": [["pad", "pad", 0.08, 53], ["arp8", "harp", 0.12, 55]], "perc": [["tri", 0.06]],
	}
	var p4 := {
		"lead": ["cel", 12, 0.92], "dbl": ["glock", 12, 0.28], "harm": ["cel", 12, 0.30],
		"bass": ["walk", "bass", 0.50], "comp": [["pad", "pad", 0.08, 53], ["arp8", "harp", 0.12, 55]],
		"perc": [["tri", 0.06], ["sl24", 0.06]],
	}
	return {"bpm": 100, "ts": 4.0, "tr": 5, "ring": 1.25, "sec": [
		_s(a1, ca, p1), _s(a1, ca, p2), _s(gl, cg, p3), _s(e1, "C:3 F:1 | C:2 G:2", p3),
		_s(gl, cg, p4), _s(e2, "C:3 F:1 | C:2 G7:2 | C | C:2 G7:2", p4),
	]}


# ------------------------------------------------------------ g05 선물 징검다리
## Jolly Old Saint Nicholas (미국 전래, 19세기) — 사장조, 폴짝거리는 스타카토
func _jolly() -> Dictionary:
	var j1 := "B4 B4 B4 B4 | A4 A4 A4:2 | G4 G4 G4 G4 | B4:4"
	var j2 := "E4 E4 E4 E4 | D4 D4 G4:2 | A4 G4 A4 B4 | A4:4"
	var j4 := "E4 E4 E4 E4 | D4 D4 G4:2 | A4 G4 A4 B4 | G4:4"
	var c1 := "G | D | Em | Bm"
	var c2 := "C | G | Am:2 D7:2 | D"
	var c4 := "C | G | Am:2 D7:2 | G"
	var p1 := {
		"lead": ["pizz", 12, 1.0], "dbl": ["glock", 12, 0.32], "bass": ["two", "bass", 0.56],
		"comp": [["off", "pizz", 0.19]], "perc": [["tick", 0.12]],
	}
	var p2 := {
		"lead": ["cel", 12, 0.95], "dbl": ["pizz", 12, 0.50], "harm": ["cel", 12, 0.30],
		"bass": ["two", "bass", 0.56], "comp": [["off8", "pizz", 0.15], ["arp4", "mbox", 0.13, 67]],
		"perc": [["tick", 0.12], ["sl24", 0.08]],
	}
	return {"bpm": 116, "ts": 4.0, "sec": [
		_s(j1, c1, p1), _s(j2, c2, p1), _s(j1, c1, p1), _s(j4, c4, p1),
		_s(j1, c1, p2), _s(j2, c2, p2), _s(j1, c1, p2), _s(j4, c4, p2),
	]}


# ------------------------------------------------------------ g06 눈사람 잡기
## We Wish You a Merry Christmas (영국 전래) — 사장조, 빠른 3박
func _wewish() -> Dictionary:
	var v := "G4 G4:.5 A4:.5 G4:.5 F#4:.5 | E4 E4 E4 | A4 A4:.5 B4:.5 A4:.5 G4:.5 | F#4 D4 D4 | B4 B4:.5 C5:.5 B4:.5 A4:.5 | G4 E4 D4:.5 D4:.5 | E4 A4 F#4 | G4:2 D4"
	var c := "G4 G4 G4 | F#4:2 F#4 | G4 F#4 E4 | D4:2 A4 | B4 A4 G4 | D5 D4 D4:.5 D4:.5 | E4 A4 F#4 | G4:2 D4"
	var cv := "G | C | A7 | D | B7 | Em | C:1 D7:2 | G:2 D7:1"
	var cc := "G | D | Em:2 A7:1 | D | G | G | C:1 D7:2 | G:2 D7:1"
	var p1 := {
		"lead": ["xylo", 12, 1.0], "dbl": ["cel", 12, 0.40], "bass": ["waltz", "bass", 0.56],
		"comp": [["off", "pizz", 0.18]],
	}
	var p2 := {
		"lead": ["glock", 12, 0.84], "dbl": ["xylo", 24, 0.30], "bass": ["waltz", "bass", 0.56],
		"comp": [["off", "pizz", 0.18]], "perc": [["sl4", 0.08]],
	}
	var p3 := {
		"lead": ["xylo", 12, 1.0], "dbl": ["glock", 12, 0.45], "harm": ["cel", 12, 0.30],
		"bass": ["waltz", "bass", 0.56], "comp": [["off", "pizz", 0.18], ["arp8", "harp", 0.10, 60]],
		"perc": [["sl4", 0.09], ["kick", 0.28], ["brush", 0.07]],
	}
	return {"bpm": 168, "ts": 3.0, "sec": [
		_s(v, cv, p1), _s(c, cc, p1), _s(v, cv, p2), _s(c, cc, p2), _s(v, cv, p3), _s(c, cc, p3),
	]}


# ------------------------------------------------------------ g07 선물 벽돌깨기
## Ding Dong Merrily on High (가락은 16세기 프랑스 춤곡 "Branle de l'Official") — 사장조, 종소리
func _dingdong() -> Dictionary:
	var d1 := "G4 G4 A4:.5 G4:.5 F#4:.5 E4:.5 | D4:3 D4 | E4 G4 G4 F#4 | G4:2 G4:2"
	var dg := "D5:1.5 C5:.5 B4:.5 C5:.5 D5:.5 B4:.5 | C5:1.5 B4:.5 A4:.5 B4:.5 C5:.5 A4:.5 | B4:1.5 A4:.5 G4:.5 A4:.5 B4:.5 G4:.5 | A4:1.5 G4:.5 F#4:.5 G4:.5 A4:.5 F#4:.5 | G4:1.5 F#4:.5 E4:.5 F#4:.5 G4:.5 E4:.5 | F#4:1.5 E4:.5 D4 D4 | E4 G4 G4 F#4 | G4:2 G4:2"
	var c1 := "G:2 D:2 | G | C:2 G:1 D:1 | G"
	var cg := "G | Am | Em | D | C | D | C:2 G:1 D:1 | G"
	var toll := "D4:4 | C4:4 | B3:4 | A3:4 | G3:4 | F#3:4 | r:4 | G3:4"
	var p1 := {
		"lead": ["bell", 12, 0.78], "bass": ["two", "bass", 0.52],
		"comp": [["roll", "harp", 0.13, 55]], "perc": [["tri", 0.06]],
	}
	var p2 := {
		"lead": ["bell", 12, 0.78], "dbl": ["glock", 24, 0.16], "harm": ["cel", 12, 0.30],
		"bass": ["two", "bass", 0.54], "comp": [["off", "pizz", 0.16], ["roll", "harp", 0.12, 55]],
		"perc": [["sl4", 0.07]],
	}
	var p3 := {
		"lead": ["glock", 12, 0.86], "x": [["bell", toll, 0, 0.30]],
		"bass": ["two", "bass", 0.54], "comp": [["off", "pizz", 0.16], ["arp8", "harp", 0.10, 55]],
		"perc": [["sl4", 0.08]],
	}
	var p4 := {
		"lead": ["glock", 12, 0.86], "dbl": ["cel", 24, 0.20], "harm": ["cel", 12, 0.28],
		"x": [["bell", toll, 0, 0.32]],
		"bass": ["walk", "bass", 0.52], "comp": [["off", "pizz", 0.16], ["arp8", "harp", 0.11, 55]],
		"perc": [["sl8", 0.08], ["kick", 0.28]],
	}
	return {"bpm": 120, "ts": 4.0, "sec": [
		_s(d1, c1, p1), _s(d1, c1, p2), _s(dg, cg, p3), _s(dg, cg, p4),
	]}


# ------------------------------------------------------------ g08 얼음 호수 퍼즐
## Silent Night (F. Gruber, 1818) — 다장조, 느린 오르골
func _silent() -> Dictionary:
	var s1 := "G4:1.5 A4:.5 G4 | E4:3 | G4:1.5 A4:.5 G4 | E4:3"
	var s2 := "D5:2 D5 | B4:3 | C5:2 C5 | G4:3"
	var s3 := "A4:2 A4 | C5:1.5 B4:.5 A4 | G4:1.5 A4:.5 G4 | E4:3"
	var s5 := "D5:2 D5 | F5:1.5 D5:.5 B4 | C5:3 | E5:3"
	var s6 := "C5 G4 E4 | G4:1.5 F4:.5 D4 | C4:3 | r:3"
	var pa := {
		"lead": ["mbox", 12, 0.95], "bass": ["hold", "bass", 0.40], "comp": [["pad", "pad", 0.075, 60]],
	}
	var pb := {
		"lead": ["mbox", 12, 0.95], "bass": ["hold", "bass", 0.40],
		"comp": [["pad", "pad", 0.075, 60], ["arp8", "harp", 0.09, 55]],
	}
	var pc := {
		"lead": ["mbox", 12, 0.95], "dbl": ["cel", 24, 0.14], "bass": ["hold", "bass", 0.42],
		"comp": [["pad", "pad", 0.08, 60], ["arp8", "harp", 0.10, 55]], "perc": [["tri", 0.04]],
	}
	return {"bpm": 80, "ts": 3.0, "ring": 1.7, "sec": [
		_s(s1, "C | C | C | C", pa), _s(s2, "G | G7 | C | C", pa),
		_s(s3, "F | F | C | C", pb), _s(s3, "F | F | C | C", pb),
		_s(s5, "G | G7 | C | C", pc), _s(s6, "C | G7 | C | C", pc),
	]}


# ------------------------------------------------------------ g09 카드 짝 맞추기
## O Christmas Tree (독일 전래 "O Tannenbaum") — 바장조, 포근한 왈츠
func _tannenbaum() -> Dictionary:
	var a := "F4:.75 F4:.25 F4:1.5 G4:.5 | A4:.75 A4:.25 A4:1.5 A4:.5 | G4:.5 A4:.5 Bb4:1.5 E4:.5 | G4 F4 r:.5 "
	var m := "C5:.5 A4:.5 D5:1.5 C5:.5 | C5:.5 Bb4:.5 Bb4:1.5 Bb4:.5 | Bb4:.5 G4:.5 C5:1.5 Bb4:.5 | Bb4:.5 A4:.5 A4 r:.5 C4:.5"
	var ca := "F | F | C7 | C7:1 F:2"
	var cm := "F:1 Bb:2 | C7 | Gm:1 C7:2 | C7:1 F:2"
	var p1 := {
		"lead": ["cel", 12, 0.95], "bass": ["waltz", "bass", 0.50],
		"comp": [["off", "harp", 0.15], ["pad", "pad", 0.06, 53]],
	}
	var p2 := {
		"lead": ["mbox", 12, 0.92], "harm": ["cel", 12, 0.30], "bass": ["waltz", "bass", 0.50],
		"comp": [["arp8", "harp", 0.11, 53], ["pad", "pad", 0.06, 53]], "perc": [["tri", 0.05]],
	}
	return {"bpm": 100, "ts": 3.0, "ring": 1.2, "sec": [
		_s(a + "C4:.5", ca, p1), _s(a + "C5:.5", ca, p1), _s(m, cm, p1), _s(a + "C4:.5", ca, p1),
		_s(a + "C4:.5", ca, p2), _s(a + "C5:.5", ca, p2), _s(m, cm, p2), _s(a + "C4:.5", ca, p2),
	]}


# ------------------------------------------------------------ g12 산타의 선물 공방
## Carol of the Bells (M. Leontovych "Shchedryk", 1916) — 사단조, 네 음 오스티나토를 층층이 쌓는다.
## 원곡에서 확실한 것(오스티나토, 3도 위 겹침, 솔-파-미♭-레 하행 선율)만 썼다.
func _bells() -> Dictionary:
	var ost := "Bb4 A4:.5 Bb4:.5 G4"
	var up3 := "D5 C5:.5 D5:.5 Bb4"
	var d4 := "G4:3 | F4:3 | Eb4:3 | D4:3"
	var b4 := "G2:3 | F2:3 | Eb2:3 | D2:3"
	var bq := "G2 G2 G2 | F2 F2 F2 | Eb2 Eb2 Eb2 | D2 D2 D2"
	var t4 := "G3:3 | F3:3 | Eb3:3 | D3:3"
	var two := func(s: String) -> String: return s + " | " + s
	return {"bpm": 162, "ts": 3.0, "sec": [
		_s(_rep(ost, 8), _rep("Gm", 8), {
			"lead": ["mbox", 12, 0.80], "x": [["cel", _rep("r:3", 4) + " | " + d4, 0, 0.50]],
		}),
		_s(_rep(ost, 8), _rep("Gm", 8), {
			"lead": ["mbox", 12, 0.85],
			"x": [["glock", _rep(up3, 8), 12, 0.40], ["bass", two.call(b4), 0, 0.60], ["cel", two.call(d4), 0, 0.40]],
			"perc": [["sl4", 0.06]],
		}),
		_s(_rep(ost, 8), _rep("Gm", 8), {
			"lead": ["mbox", 12, 0.85], "dbl": ["glock", 24, 0.18],
			"x": [["cel", _rep(up3, 8), 12, 0.50], ["bass", two.call(bq), 0, 0.55, 0.7], ["bell", two.call(t4), 0, 0.28]],
			"perc": [["sl4", 0.09], ["kick", 0.30]],
		}),
		# 이 구간만 깔리는 화음(패드)이 있어서, 내려가는 선율(솔-파-미♭-레)에 맞춰 화음도 따라 내려간다
		_s(_rep(ost, 8), two.call("Gm | Bb/F | Eb | Gm/D"), {
			"lead": ["cel", 0, 0.95],
			"x": [["flute", two.call("G5:3 | F5:3 | Eb5:3 | D5:3"), 0, 0.34], ["bass", _rep("G2:3", 8), 0, 0.50]],
			"comp": [["pad", "pad", 0.06, 55]], "perc": [["tri", 0.06]],
		}),
		_s(_rep(ost, 8), _rep("Gm", 8), {
			"lead": ["mbox", 12, 0.85], "dbl": ["glock", 24, 0.22],
			"x": [["glock", _rep(up3, 8), 12, 0.42], ["bass", two.call(bq), 0, 0.55, 0.7], ["bell", two.call(t4), 0, 0.30], ["cel", two.call(d4), 12, 0.30]],
			"perc": [["sl8", 0.08], ["kick", 0.32]],
		}),
		_s(_rep(ost, 4), _rep("Gm", 4), {
			"lead": ["mbox", 12, 0.85],
			"x": [["cel", _rep(up3, 4), 12, 0.40], ["bass", b4, 0, 0.55]], "perc": [["sl4", 0.06]],
		}),
		_s(_rep(ost, 4), _rep("Gm", 4), {
			"lead": ["mbox", 12, 0.80], "x": [["cel", d4, 0, 0.45]],
		}),
	]}
