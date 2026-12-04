# 산타의 겨울 오락실

크리스마스 게임 열두 가지를 한 프로그램에 모은 모음집입니다. Godot 4(4.7.2에서 확인)로 만들었고,
화면에 보이는 것은 모두 코드로 조립합니다(장면 파일은 `main.tscn` 하나).

1~10번은 이 오락실용으로 만든 미니게임이고, 11번(산타의 선물 배달)과 12번(산타의 선물 공방)은
따로 만들어 둔 게임을 오락실 안으로 옮겨 온 것입니다. 원본(이 저장소 최상위의 배달 게임 `C:\santa`,
별도 프로젝트인 블록 퍼즐 `C:\테트리스`)은 그대로 두었습니다.

![게임 화면 모음](docs/preview.png)

## 실행

- 바탕화면의 **산타의 겨울 오락실** 바로가기, 또는 이 폴더의 `오락실 실행.bat`
- 직접 실행: `Godot_v4.7.2-stable_win64.exe --path C:\santa\arcade`
- 게임 하나만 바로 띄우기: 위 명령 뒤에 `-- --game=g03_runner` 처럼 게임 id 를 붙입니다.

## 공통 조작

| 키 | 하는 일 |
| --- | --- |
| 방향키 / 마우스 | 메뉴에서 게임 고르기 |
| Enter · Space · 클릭 | 시작 / 다시 하기 |
| 숫자 줄 1~9, 0, -, = | 메뉴에서 그 번호 게임 바로 시작(0은 10번, -는 11번, =는 12번) |
| P 또는 Esc | 게임 중 일시정지 (정지 중 R 처음부터, Q 메뉴로) |
| M | 소리 켜고 끄기(저장됨) |
| F11 | 전체 화면 |

최고 기록과 게임별 설정은 한 파일에 저장됩니다(`%APPDATA%\Godot\app_userdata\Santa Winter Arcade\arcade.cfg`).
11·12번의 기록도 여기에 따로 쌓이며, 원본 게임의 기록과는 섞이지 않습니다.

## 게임 목록

| 번호 | 이름 | 내용 | 조작 | 배경음악 |
| --- | --- | --- | --- | --- |
| 1 | 눈싸움 대작전 | 몰려오는 눈사람 군단을 눈덩이로 막기 | A/D 이동, Space 던지기 | God Rest Ye Merry, Gentlemen |
| 2 | 선물 받기 | 하늘에서 떨어지는 선물 받기 | A/D 이동, Space 대시 | Deck the Halls |
| 3 | 루돌프 달리기 | 장애물을 피해 끝없이 달리기 | A/D 줄 바꾸기, Space 점프, S 빨리 내려오기 | Jingle Bells |
| 4 | 선물 탑 쌓기 | 딱 맞춰 떨어뜨려 높이 쌓기 | Space 또는 클릭 | Angels We Have Heard on High |
| 5 | 선물 징검다리 | 힘을 모아 다음 상자로 점프 | Space(또는 클릭) 꾹 눌렀다 떼기 | Jolly Old Saint Nicholas |
| 6 | 눈사람 잡기 | 튀어나오는 눈사람 두드리기 | QWE·ASD·ZXC 또는 클릭 | We Wish You a Merry Christmas |
| 7 | 선물 벽돌깨기 | 눈덩이를 튕겨 선물 벽 깨기 | A/D 또는 마우스, Space(또는 클릭) 발사 | Ding Dong Merrily on High |
| 8 | 얼음 호수 퍼즐 | 미끄러지며 썰매까지 가는 길 찾기 | 방향키, Z 되돌리기, R 이 단계 다시, H 힌트 | Silent Night |
| 9 | 카드 짝 맞추기 | 같은 그림 두 장 찾기 | 방향키 + Space 또는 클릭 | O Christmas Tree |
| 10 | 선물 분류 공장 | 밀려오는 선물을 색깔별로 분류 | ← ↓ → 같은 색 자루, ↑ 석탄은 난로 (A S D W, 클릭도 됨) | Good King Wenceslas |
| 11 | 산타의 선물 배달 | 썰매를 몰아 굴뚝에 선물 떨어뜨리기 | A/D 좌우, W/S 고도, Space 선물, C 시점, V 꾸밈 | 녹음된 세 곡 중 고르기(N) |
| 12 | 산타의 선물 공방 | 떨어지는 블록을 맞춰 줄 지우기 | ← → 이동, ↑ 회전, ↓ 내리기, Space 떨어뜨리기, C 보관, F 산타 타임 | Carol of the Bells |

메뉴에서는 `music_title.mp3` 가 흐릅니다. 1~10번과 12번의 곡은 저작권이 끝난 캐럴을 직접 편곡해
`tools/make_music.gd` 로 합성한 것이고(`assets/audio/bgm_*.wav`, 모노 32kHz, 끊김 없이 반복), 어느 게임에 어느 곡을 쓸지는
`main.gd` 의 `GAMES` 표에 있는 `music` 값으로 정합니다. 합성한 곡은 울림 없이 구워 두고 틀 때 울림을 얹습니다 —
곡마다 얼마나 얹을지는 `main.gd` 의 `ROOM`, 크기는 `SYNTH_MUSIC_DB` 에서 바꿉니다.

## 폴더 구성

- `main.gd` — 껍데기: 메뉴 띄우기, 게임 바꾸기, 최고 기록·게임별 설정, 소리(효과음 일부는 실행할 때 합성)
- `common/game.gd` — 1~10번 게임의 바탕: 제목·결과·일시정지 화면, HUD, 하늘·눈밭·눈 내림,
  모델·선물 상자·집·나무 만들기, 터지는 효과와 점수 글자
- `common/menu.gd`, `common/backdrop.gd` — 게임 고르는 화면과 그 뒤의 마을 배경
- `common/sky.gdshader` — 별·오로라·구름·산줄기를 그리는 하늘
- `games/gNN_이름/game.gd` — 게임 하나가 파일 하나
  - `games/g11_delivery/game.gd` — `C:\santa\main.gd` 를 옮겨 온 것(3D, 자체 화면 구성)
  - `games/g12_workshop/` — `C:\테트리스\scripts\` 의 세 파일을 옮겨 온 것(2D, `_draw()` 로 직접 그림)
- `assets/` — 모델·소리·눈 질감(출처는 `CREDITS.md`)
- `tools/` — 소리 없이 자동으로 돌려 보는 검증 스크립트와 배경음악 합성기(아래 "도구")

## 게임 추가하기

`common/game.gd` 를 바탕으로 새로 만들 때:

1. `games/g13_이름/game.gd` 를 만들고 `extends "res://common/game.gd"` 로 시작합니다.
2. `_setup()`(세계 만들기) · `_begin()`(판 초기화) · `_tick(delta)`(진행) · `_input_game(event)`(입력)를 채우고,
   자동 검증용 봇은 `_auto_play(delta)` 에 둡니다(`auto` 가 켜졌을 때만 불립니다).
   끝날 때 `finish([...])` 를 부릅니다.
3. `main.gd` 의 `GAMES` 목록에 한 줄을 더합니다(`music` 에 배경음악 파일 이름).

이미 만들어 둔 게임을 끼울 때(11·12번이 이렇게 들어왔습니다) — `game.gd` 는 어떤 `Node` 든 되고, 아래만 지키면 됩니다:

- 껍데기가 넣어 주는 값을 받을 변수: `shell`, `id`, `info`, `quick`(제목 화면을 건너뛰고 바로 시작)
- 끝내기는 `get_tree().quit()` 대신 `shell.show_menu()`, 장면 다시 불러오기 대신 `shell.restart_game()`
- 최고 기록은 `shell.best(id)` 로 읽고 `shell.submit_score(id, 점수)` 로 넘기기,
  그 밖의 설정은 `shell.opt(id, 키, 기본값)` / `shell.set_opt(id, 키, 값)`
- 배경음악은 `shell.play_music(파일)` 이나 `shell.play_game_music(id)`, 일시정지 때 `shell.pause_music(true)`
- M(소리)과 F11(전체 화면)은 껍데기가 처리하므로 게임에서는 빼기
- 검증 도구용: `auto`, `phase`(0 제목 · 1 진행 · 2 결과), `score`, `t`, `paused`, `start()`

## 도구

`tools/` 에는 사람 없이 게임을 돌려 보는 스크립트가 있습니다(게임에는 포함되지 않습니다).
공통 옵션은 `--windowed --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --disable-vsync` 이고,
소리 없이 실제보다 빠르게 돕니다.

- `tools/at.gd` — 봇이 한 판을 끝까지 하고 제목·진행·결과 화면을 PNG 로 저장, 마지막에 `RESULT` 줄 출력
  (`-- <게임 id|menu> <출력 폴더> [최대 프레임] [촬영 프레임들]`)
- `tools/fuzz.gd` — 봇 없이 키·마우스를 무작위로 넣어 실제 입력 경로와 "다시 하기"에 오류가 없는지 확인
- `tools/flow.gd` — 메뉴 → 게임 → 일시정지 → 다시 시작 → 메뉴를 키 입력으로 따라가 보기(11·12번 포함)
- `tools/perf.gd` — 실제 프레임 시간 재기(`--fixed-fps` 없이 실행)
- `tools/make_music.gd` — 배경음악 합성기, `tools/music_scores.gd` — 그 악보(가락·화음·악기 편성).
  악보를 고친 뒤 `godot --headless --path C:\santa\arcade --script tools/make_music.gd -- [곡 이름...] --install`
  을 돌리면 `assets/audio/bgm_<곡>.wav` 를 새로 굽습니다(전곡 약 1분 반). `--install` 을 빼면 `tools/music_out/` 에만
  만들고 길이·크기·이음매 같은 숫자를 보여 주며, `--dump` 는 마디별 음이름을 찍습니다.
  곡을 새로 추가했다면 `--import` 를 한 번 돌린 뒤 그 곡 `.import` 의 `compress/mode` 를 0(무손실)으로 맞춥니다.

예: `godot --path C:\santa\arcade (공통 옵션) --script tools/at.gd -- g03_runner C:\temp\shots 9000 "200,1200"`
