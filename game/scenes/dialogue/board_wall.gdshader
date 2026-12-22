shader_type canvas_item;
// 창 전체를 한 번에 칠한다: 어두운 방 벽, 나무 틀, 그 안의 코르크.

uniform vec4 inner = vec4(16.0, 64.0, 928.0, 448.0); // 코르크의 왼쪽 위와 넓이
uniform float band = 14.0;
uniform vec2 pan; // 자료를 옮긴 만큼 코르크 결도 함께 옮긴다

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x),
		f.y
	);
}

// 크기가 다른 알갱이가 서로 맞물린 결. 가장 가까운 알갱이의 밝기를 돌려준다.
float granule(vec2 p) {
	vec2 cell = floor(p);
	float best = 9.0, tone = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = cell + vec2(float(x), float(y));
			vec2 gap = p - id - vec2(hash(id), hash(id + 17.3));
			float far = dot(gap, gap) * (0.6 + hash(id + 5.1));
			if (far < best) {
				best = far;
				tone = hash(id + 41.7);
			}
		}
	}
	return tone;
}

void fragment() {
	vec2 out_by = max(inner.xy - at, at - inner.xy - inner.zw);
	float d = max(out_by.x, out_by.y);
	vec2 p = at - pan;
	float bumps = granule(p * 0.24 + noise(p * 0.5) * 0.7) * 0.55 + granule(p * 0.55) * 0.45;
	vec3 cork = mix(vec3(0.135, 0.108, 0.086), vec3(0.282, 0.236, 0.188), bumps);
	cork *= 0.96 + 0.08 * hash(floor(p * 2.0));
	vec2 light = (at - inner.xy) / inner.zw - vec2(0.46, 0.31);
	cork *= mix(1.16, 0.62, smoothstep(0.1, 0.95, length(light)));
	cork *= mix(0.4, 1.0, smoothstep(0.0, 34.0, -d));

	bool upright = out_by.x > out_by.y;
	vec2 along = upright ? at.yx : at;
	float grain = noise(along * vec2(0.012, 1.1)) * 0.6 + noise(along * vec2(0.05, 3.1)) * 0.4;
	float t = d / band;
	vec3 wood = mix(vec3(0.3, 0.2, 0.115), vec3(0.4, 0.27, 0.155), grain);
	wood *= mix(1.1, 0.8, smoothstep(0.2, 1.0, t));
	wood = mix(wood, vec3(0.6, 0.42, 0.24), 0.5 * smoothstep(0.09, 0.0, abs(t - 0.13)));
	wood *= mix(1.0, 0.5, smoothstep(0.06, 0.0, abs(t - 0.24)));
	wood = mix(wood, vec3(0.6, 0.44, 0.27), 0.42 * smoothstep(0.05, 0.0, abs(t - 0.84)));
	wood *= mix(1.0, 0.4, smoothstep(0.88, 0.94, t));

	float stripe = noise(vec2(at.x * 0.8, at.y * 0.01));
	vec3 room = mix(vec3(0.055, 0.042, 0.034), vec3(0.085, 0.064, 0.05), stripe);
	room *= mix(0.55, 1.0, smoothstep(band, band + 12.0, d));
	COLOR = vec4(d < 0.0 ? cork : d < band ? wood : room, 1.0);
}
