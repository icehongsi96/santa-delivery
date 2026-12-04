extends "res://common/game.gd"
## 메뉴 뒤에 보이는 배경: 큰 트리를 둘러싼 눈 내리는 마을을 카메라가 천천히 돈다.

var star: MeshInstance3D


func _setup() -> void:
	make_world("night", {"fog_d": 0.011, "shadow_dist": 90.0})
	make_ground()
	make_snow(1500, Vector3(45.0, 1.0, 45.0), Vector3(0.0, 22.0, 0.0))
	make_cam(Vector3(0.0, 10.0, 34.0), Vector3(0.0, 5.5, 0.0), 55.0)

	# 광장 한가운데의 큰 트리와 꼭대기 별
	model(self, "tree-decorated-snow", Vector3.ZERO, 0.0, 7.0)
	star = glow(self, Vector3(0.0, 16.2, 0.0), 5.0, Color(1.0, 0.9, 0.45, 0.9))
	omni(self, Vector3(0.0, 9.0, 0.0), Color(1.0, 0.8, 0.5), 5.0, 26.0)
	for i in 9:
		var ang := i * TAU / 9.0
		var p := Vector3(cos(ang) * 4.6, 0.0, sin(ang) * 4.6)
		model(self, str(PRESENTS[i % PRESENTS.size()]), p, randf() * 360.0, 2.2)

	# 트리를 바라보고 둥글게 선 오두막들
	for i in 7:
		var ang := i * TAU / 7.0 + 0.25
		var h := house(self, Vector3(cos(ang) * 22.0, 0.0, sin(ang) * 22.0))
		h.rotation.y = atan2(-cos(ang), -sin(ang))
	model(self, "snowman-hat", Vector3(7.5, 0.0, 6.0), -40.0, 2.2)
	model(self, "snowman", Vector3(-8.0, 0.0, 5.0), 30.0, 2.0)
	model(self, "reindeer", Vector3(-6.0, 0.0, 9.5), 150.0, 2.0)
	model(self, "reindeer", Vector3(-8.2, 0.0, 10.5), 120.0, 2.0)
	santa(self, Vector3(6.0, 0.0, 9.5), 200.0, 1.3)
	model(self, "bench", Vector3(10.0, 0.0, -3.0), -70.0, 2.4)
	model(self, "candy-cane-red", Vector3(4.0, 0.0, 11.5), 0.0, 5.0)
	model(self, "candy-cane-red", Vector3(-4.0, 0.0, 11.5), 180.0, 5.0)
	forest(self, Vector3.ZERO, 50.0, 120.0, 150)


func _idle(_delta: float) -> void:
	var a := clock * 0.06
	cam.position = Vector3(sin(a) * 42.0, 14.0 + sin(clock * 0.17) * 1.5, cos(a) * 42.0)
	cam.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)
	var s := 1.0 + 0.15 * sin(clock * 3.0)
	star.scale = Vector3(s, s, s)
