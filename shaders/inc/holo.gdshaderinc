// 홀로 반사. 아트 영역 안에서 보는 각도에 따라 흐르는 무지개.

vec3 holo_color(vec2 p, vec3 vf, float time) {
	float phase = dot(p, vec2(0.42, 0.91)) / 140.0 + vf.x * 1.8 - vf.y * 1.3 + time * 0.06;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (phase + vec3(0.0, 0.33, 0.67)));
	float band = smoothstep(0.35, 1.0, 0.5 + 0.5 * sin(phase * 6.2831 * 1.5));
	return rainbow * band;
}
