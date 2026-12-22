shader_type canvas_item;
// 종이 한 장과 그 그림자. 넓이는 논리 px이고 사각형은 종이보다 MARGIN만큼 크다.

const float MARGIN = 14.0;

uniform vec2 extent = vec2(240.0, 280.0);
uniform vec4 stock : source_color = vec4(0.88, 0.8, 0.64, 1.0);
uniform float seed = 0.0;
uniform float corner = 0.6;
uniform float torn = 0.0;
uniform float fold = 1.0;
uniform float stain = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX - MARGIN;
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

float lip(float x, float row) {
	return torn * (noise(vec2(x * 0.055, row)) * 8.0 + noise(vec2(x * 0.3, row + 7.0)) * 1.3);
}

float edge(vec2 p) {
	vec2 q = abs(p - extent * 0.5) - extent * 0.5 + corner;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	return max(d, max(lip(p.x, seed) - p.y, p.y - extent.y + lip(p.x, seed + 3.0)));
}

void fragment() {
	float px = length(vec2(dFdx(at.x), dFdy(at.x)));
	float d = edge(at);
	// 접힌 선은 살짝 기울고, 왼쪽은 눌려 어둡고 오른쪽은 들려 밝다.
	float bend = (at.x + at.y * 0.09) / extent.x - 0.5;
	float crease = smoothstep(-0.055, -0.006, bend) * (1.0 - smoothstep(-0.006, 0.002, bend));
	float ridge = smoothstep(-0.002, 0.008, bend) * (1.0 - smoothstep(0.008, 0.2, bend));
	vec3 c = stock.rgb;
	c = mix(c, vec3(1.0, 0.97, 0.86), fold * ridge * 0.17);
	c = mix(c, vec3(0.28, 0.15, 0.05), fold * crease * 0.12);
	c = mix(c, vec3(0.48, 0.27, 0.12), 0.15 * stain * smoothstep(-13.0, 0.0, d));
	c = mix(c, vec3(0.5, 0.33, 0.15), 0.1 * stain * smoothstep(0.0, 1.0, (at.x / extent.x - 0.5) * 1.6));
	float fiber = noise(mat2(vec2(0.2, 0.5), vec2(-0.12, 0.9)) * at + seed) + noise(mat2(vec2(0.75, -0.3), vec2(0.4, 0.16)) * at) - 1.0;
	c *= 1.0 + fiber * 0.03 + (hash(floor(at * 2.0) + seed) - 0.5) * 0.07;
	float shade = 0.62 * (1.0 - smoothstep(-5.0, 9.0, edge(at - vec2(1.0, 5.0))));
	shade = max(shade, 0.55 * (1.0 - smoothstep(0.0, 1.8, edge(at - vec2(0.5, 1.2)))));
	float cover = clamp(0.5 - d / px, 0.0, 1.0);
	float alpha = mix(shade, 1.0, cover);
	COLOR = vec4(mix(vec3(0.035, 0.02, 0.01), c, cover / max(alpha, 0.001)), alpha) * COLOR;
}
