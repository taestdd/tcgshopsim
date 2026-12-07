// 가장자리 하얀 까짐. 프로토타입 spotH()와 같은 위치·모양.
// w = (side, t, len, depth). side 0 위, 1 오른쪽, 2 아래, 3 왼쪽. 좌표는 면 좌표(카드 단위).

float wear_blob(vec2 q, vec2 c, vec2 r, float inner, float outer, float a) {
	float d = length((q - c) / r);
	return a * (1.0 - smoothstep(inner, outer, d));
}

float wear_amount(vec2 p, vec4 w) {
	int side = int(w.x + 0.5);
	float t = w.y;
	float len = w.z;
	float dep = w.w;
	bool vert = (side == 1 || side == 3);
	vec2 sz = vert ? vec2(dep * 2.0, len) : vec2(len, dep * 2.0);
	vec2 pos;
	if (side == 0) { pos = vec2(t * (200.0 - sz.x), -dep); }
	else if (side == 2) { pos = vec2(t * (200.0 - sz.x), 280.0 - dep); }
	else if (side == 1) { pos = vec2(200.0 - dep, t * (280.0 - sz.y)); }
	else { pos = vec2(-dep, t * (280.0 - sz.y)); }
	vec2 q = (p - pos) / sz;
	if (q.x < -0.2 || q.x > 1.2 || q.y < -0.2 || q.y > 1.2) { return 0.0; }
	float a = wear_blob(q, vec2(0.32, 0.50), vec2(0.62, 0.52), 0.45, 0.78, 1.0);
	a = max(a, wear_blob(q, vec2(0.70, 0.46), vec2(0.55, 0.46), 0.42, 0.76, 1.0));
	a = max(a, wear_blob(q, vec2(0.52, 0.62), vec2(0.30, 0.40), 0.40, 0.80, 0.8));
	return a;
}
