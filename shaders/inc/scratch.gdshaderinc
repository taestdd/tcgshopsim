// 스크래치. 모양은 scratch_tex(ScratchTexture가 seed로 생성, R=본체 G=테두리).
// 보이는 정도는 기울기만으로 정한다 (요청서 "스크래치 셰이더 규칙").

const vec2 SCRATCH_BOX = vec2(104.0, 40.0);

// 상자 좌표 (0~1). 기준점 (x, y)는 상자의 왼쪽 가운데, angle만큼 시계 방향 회전.
vec2 scratch_box_uv(vec2 p, vec4 s) {
	vec2 d = p - s.xy;
	float c = cos(s.z);
	float sn = sin(s.z);
	vec2 q = vec2(c * d.x + sn * d.y, -sn * d.x + c * d.y);
	return vec2(q.x / SCRATCH_BOX.x, (q.y + SCRATCH_BOX.y * 0.5) / SCRATCH_BOX.y);
}

// 양끝으로 갈수록 투명해지는 가로 마스크: 0, .4(18%), 1(42~58%), .4(82%), 0
float scratch_fade(float u) {
	if (u < 0.18) return mix(0.0, 0.4, u / 0.18);
	if (u < 0.42) return mix(0.4, 1.0, (u - 0.18) / 0.24);
	if (u < 0.58) return 1.0;
	if (u < 0.82) return mix(1.0, 0.4, (u - 0.58) / 0.24);
	return mix(0.4, 0.0, clamp((u - 0.82) / 0.18, 0.0, 1.0));
}

// x = 어두운 스크래치 불투명도, y = 밝은 스크래치 불투명도
// theta: 카드가 기울어진 방향(면 좌표, 라디안), t: 기울기 세기 0~1, phi: 어둡게 보이는 방향
// k = (scratch_start, scratch_range, scratch_power, scratch_light_gain) — rules.json inspection
vec2 scratch_visibility(float theta, float t, float phi, vec4 k) {
	float s = clamp((t - k.x) / k.y, 0.0, 1.0);
	float m = cos(theta - phi);
	return vec2(s * pow(max(0.0, m), k.z), k.w * s * pow(max(0.0, -m), k.z));
}

vec3 apply_scratch(vec3 col, vec2 mask, float fade, vec2 vis) {
	float body = mask.x * fade;
	float edge = mask.y * fade * (1.0 - mask.x);
	// 어둡게: 본체 #2b2622, 테두리 흰색 40%
	col = mix(col, vec3(1.0), edge * 0.4 * vis.x);
	col = mix(col, vec3(0.17, 0.15, 0.13), body * vis.x);
	// 밝게: 본체 흰색, 테두리 검정 20%
	col = mix(col, vec3(0.0), edge * 0.2 * vis.y);
	col = mix(col, vec3(1.0, 1.0, 1.0), body * vis.y);
	return col;
}
