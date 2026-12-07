// 구김. 앞면 좌표 기준으로 정의하고, 뒷면은 좌우 반전된 좌표로 같은 구김을 본다.
// crease = (angle 라디안, offset). 띠 폭 130, 가운데에 가는 접힌 선.

const float CREASE_HALF = 65.0;

// x = 선을 따라간 거리, y = 선에서 수직 거리(부호 있음)
vec2 crease_coords(vec2 pf, vec2 crease) {
	float a = crease.x;
	vec2 dir_perp = vec2(-sin(a), cos(a));
	vec2 c = vec2(100.0, 140.0) + dir_perp * crease.y;
	vec2 d = pf - c;
	return vec2(cos(a) * d.x + sin(a) * d.y, dot(d, dir_perp));
}

// 앞면 기준 표면 기울기 (면 좌표 x 오른쪽, y 아래). 접힌 선에서 멀어지는 쪽으로 법선이 눕는다.
vec2 crease_tilt(vec2 pf, vec2 crease, float slope) {
	vec2 cc = crease_coords(pf, crease);
	float fall = 1.0 - smoothstep(0.0, CREASE_HALF, abs(cc.y));
	vec2 dir_perp = vec2(-sin(crease.x), cos(crease.x));
	return dir_perp * sign(cc.y) * slope * fall;
}

// 맨눈에도 은은하게 보이는 명암 띠와 선 (프로토타입 그라데이션 근사)
vec3 crease_tint(vec3 col, vec2 pf, vec2 crease) {
	vec2 cc = crease_coords(pf, crease);
	float u = cc.y / CREASE_HALF;
	if (abs(u) < 1.0) {
		float f = pow(1.0 - abs(u), 1.5);
		if (u < 0.0) { col = mix(col, vec3(0.0), 0.07 * f); }
		else { col = mix(col, vec3(1.0), 0.16 * f); }
	}
	float line = 1.0 - smoothstep(0.25, 0.9, abs(cc.y));
	col = mix(col, vec3(0.0), 0.10 * line);
	return col;
}
