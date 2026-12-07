shader_type canvas_item;
// 루페 확대창: 원형으로 자르고 테두리를 그린다.

uniform float ring_px = 6.0;
uniform float size_px = 240.0;
uniform vec4 bg : source_color = vec4(0.75, 0.54, 0.35, 1.0);   // 루페 안 배경 (책상)

void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * size_px;
	float R = size_px * 0.5;
	float aa = 1.0;
	vec4 img = texture(TEXTURE, UV);
	vec4 col = vec4(mix(bg.rgb, img.rgb, img.a), 1.0);
	// 안쪽 하이라이트 링
	col.rgb = mix(col.rgb, vec3(1.0), 0.35 * (1.0 - smoothstep(0.0, 2.0, abs(r - (R - ring_px - 1.5)))));
	// 바깥 테두리
	float ring = smoothstep(R - ring_px - aa, R - ring_px, r);
	col.rgb = mix(col.rgb, vec3(0.17), ring);
	col.a = 1.0 - smoothstep(R - aa, R, r);
	COLOR = col;
}
