shader_type sky;
// 겨울 하늘: 색 띠, 깜빡이는 별, 오로라, 구름, 해무리, 겹겹이 이어지는 설산.
// 값은 common/game.gd 의 SKIES 프리셋이 넣어 준다.

uniform vec3 top_color = vec3(0.006, 0.012, 0.06);
uniform vec3 horizon_color = vec3(0.13, 0.2, 0.46);
uniform vec3 below_color = vec3(0.04, 0.06, 0.15);
uniform float star_amount = 1.0;
uniform float aurora_amount = 1.0;
uniform float cloud_amount = 0.0;
uniform vec3 cloud_color = vec3(1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color = vec3(0.0);
uniform float mountain_amount = 1.0;
uniform vec3 rock_far = vec3(0.13, 0.19, 0.42);
uniform vec3 snow_far = vec3(0.42, 0.52, 0.82);
uniform vec3 rock_mid = vec3(0.08, 0.12, 0.3);
uniform vec3 snow_mid = vec3(0.6, 0.7, 0.95);
uniform vec3 rock_near = vec3(0.06, 0.1, 0.24);
uniform vec3 snow_near = vec3(0.3, 0.4, 0.68);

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

// 먼 설산 한 겹: 능선 아래를 바위·눈·빛 받는 비탈로 칠한다
vec3 mountain(vec3 col, float a, float e, float freq, float seed, float base, float amp,
		vec3 rock, vec3 snow, vec3 mist, float snow_line) {
	float x = a * freq;
	float h = base + amp * ridge(x, seed);
	float rel = clamp(e / max(h, 0.001), 0.0, 1.0);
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
	vec3 col = mix(horizon_color, top_color, pow(clamp(d.y, 0.0, 1.0), 0.42));
	if (d.y < 0.0) {
		col = mix(horizon_color, below_color, clamp(-d.y * 2.0 - 0.15, 0.0, 1.0));
	}
	float a = atan(d.x, -d.z);
	// 별: 칸마다 하나씩, 크기와 깜빡임이 제각각
	if (star_amount > 0.0) {
		vec2 g = vec2(a, asin(clamp(d.y, -1.0, 1.0))) * 70.0;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float r = hash(id);
		vec2 off = (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.7;
		float size = 0.04 + 0.09 * hash(id + 1.3);
		float tw = 0.65 + 0.35 * sin(TIME * (1.0 + r * 3.0) + r * 40.0);
		float star = step(0.8, r) * smoothstep(size, 0.0, length(f - off)) * tw;
		col += vec3(1.0, 0.97, 0.88) * star * smoothstep(0.03, 0.3, d.y) * 1.6 * star_amount;
	}
	// 오로라: 일렁이는 초록·보라 커튼
	if (aurora_amount > 0.0) {
		float wave = sin(a * 3.0 + noise(vec2(a * 2.0, TIME * 0.05)) * 4.0 + TIME * 0.08);
		float hc = 0.33 + 0.07 * wave;
		float curtain = exp(-pow((d.y - hc) / 0.11, 2.0));
		float rays = 0.35 + 0.65 * noise(vec2(a * 30.0, TIME * 0.15));
		float front = smoothstep(1.7, 0.5, abs(a));
		vec3 aur = mix(vec3(0.1, 0.95, 0.5), vec3(0.5, 0.25, 0.9), smoothstep(-0.05, 0.14, d.y - hc));
		col += aur * curtain * rays * front * 0.38 * aurora_amount;
	}
	// 해(또는 노을빛): 작은 원반과 넓은 빛무리
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color * (pow(sd, 900.0) * 4.0 + pow(sd, 14.0) * 0.4);
	// 구름
	if (cloud_amount > 0.0 && d.y > 0.0) {
		vec2 p = d.xz / (d.y + 0.3) * 1.2 + vec2(TIME * 0.006, 0.0);
		float c = 0.0;
		float amp = 0.5;
		for (int i = 0; i < 4; i++) {
			c += amp * noise(p);
			p *= 2.1;
			amp *= 0.5;
		}
		c = smoothstep(0.45, 0.78, c) * smoothstep(0.0, 0.22, d.y) * cloud_amount;
		col = mix(col, cloud_color, c);
	}
	// 지평선의 설산: 먼 겹일수록 옅게, 가까운 겹은 짙은 숲 언덕
	float e = d.y / max(length(d.xz), 0.001);
	if (mountain_amount > 0.0 && e > -0.03 && e < 0.4) {
		col = mountain(col, a, e, 2.2, 11.0, 0.035, 0.13 * mountain_amount, rock_far, snow_far, horizon_color, 0.5);
		col = mountain(col, a, e, 3.6, 47.0, 0.02, 0.09 * mountain_amount, rock_mid, snow_mid, horizon_color * 0.9, 0.58);
		col = mountain(col, a, e, 6.0, 83.0, 0.008, 0.04 * mountain_amount, rock_near, snow_near, horizon_color * 0.85, 0.62);
	}
	COLOR = col;
}
