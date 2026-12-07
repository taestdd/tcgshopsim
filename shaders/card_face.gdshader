shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 카드 앞면/뒷면 공용 셰이더. 결함은 텍스처에 굽지 않고 여기서 그린다.
// 면 좌표 p: 카드 단위(200 x 280), 그 면을 바라볼 때 왼쪽 위가 원점.

#include "res://shaders/inc/wear.gdshaderinc"
#include "res://shaders/inc/scratch.gdshaderinc"
#include "res://shaders/inc/crease.gdshaderinc"
#include "res://shaders/inc/holo.gdshaderinc"

uniform sampler2D face_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D seal_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D scratch_tex : filter_linear_mipmap, repeat_disable;

uniform bool is_back = false;
uniform bool uv_on = false;
uniform bool debug_on = false;   // 결함 위치 표시 (시뮬레이터)
uniform bool holo_on = false;
uniform vec4 art_rect = vec4(20.0, 44.0, 180.0, 225.0);   // x0, y0, x1, y1

uniform int wear_count = 0;
uniform vec4 wear[4];
uniform bool scratch_on = false;
uniform vec4 scratch = vec4(60.0, 120.0, 0.0, 0.0);      // x, y, angle(rad), phi(rad)
uniform bool crease_on = false;
uniform vec2 crease = vec2(0.0, 0.0);                     // angle(rad), offset (앞면 기준)
uniform float crease_slope = 0.045;
uniform float tilt_full_deg = 35.0;                      // rules.json inspection 값으로 덮어씀
uniform vec4 scratch_rule = vec4(0.55, 0.35, 8.0, 0.9);  // start, range, power, light_gain

// 루페 카메라만 켜 둔 레이어 비트. 이 비트가 켜진 카메라에서만 까짐이 보인다.
const uint LOUPE_LAYER_BIT = 2u;

varying vec3 v_cam;

void vertex() {
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * vec2(200.0, 280.0);
	vec2 pf = is_back ? vec2(200.0 - p.x, p.y) : p;   // 앞면 기준 좌표 (구김용)

	// 카메라 방향을 이 면의 좌표계로 (x 오른쪽, y 아래, z 면 바깥)
	vec3 v = normalize(v_cam);
	vec3 vf = is_back ? vec3(-v.x, -v.y, -v.z) : vec3(v.x, -v.y, v.z);
	float tilt_a = acos(clamp(vf.z, -1.0, 1.0));
	float t = clamp(tilt_a / radians(tilt_full_deg), 0.0, 1.0);
	float theta = atan(-vf.y, -vf.x);   // 카드 가장자리가 멀어지는 쪽

	vec3 col = texture(face_tex, UV).rgb;
	vec3 emit = vec3(0.0);

	// 홀로 (앞면 아트 영역)
	if (holo_on && !is_back && p.x > art_rect.x && p.x < art_rect.z && p.y > art_rect.y && p.y < art_rect.w) {
		vec3 h = holo_color(p, vf, TIME);
		col = mix(col, col + h * 0.35, 0.8);
		emit += h * 0.10;
	}

	// 구김
	if (crease_on) {
		col = crease_tint(col, pf, crease);
		vec2 tl = crease_tilt(pf, crease, crease_slope);
		vec3 n_model = is_back ? vec3(-tl.x, tl.y, -1.0) : vec3(tl.x, -tl.y, 1.0);
		NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(n_model), 0.0))).xyz);
		if (debug_on) {
			vec2 cc = crease_coords(pf, crease);
			col = mix(col, vec3(1.0, 0.18, 0.33), (1.0 - smoothstep(0.4, 1.2, abs(cc.y))) * 0.9);
		}
	}

	// 스크래치
	if (scratch_on) {
		vec2 bu = scratch_box_uv(p, scratch);
		if (bu.x >= 0.0 && bu.x <= 1.0 && bu.y >= 0.0 && bu.y <= 1.0) {
			vec2 m = texture(scratch_tex, bu).rg;
			vec2 vis = scratch_visibility(theta, t, scratch.w, scratch_rule);
			if (debug_on) { vis.x = 1.0; }
			col = apply_scratch(col, m, scratch_fade(bu.x), vis);
			if (debug_on) {
				bool border = bu.x < 0.01 || bu.x > 0.99 || bu.y < 0.025 || bu.y > 0.975;
				if (border) { col = vec3(1.0, 0.18, 0.33); }
			}
		}
	}

	// 가장자리 까짐: 루페 카메라(또는 디버그)에서만
	bool loupe = (CAMERA_VISIBLE_LAYERS & LOUPE_LAYER_BIT) != 0u;
	if (loupe || debug_on) {
		float wa = 0.0;
		for (int i = 0; i < wear_count && i < 4; i++) {
			wa = max(wa, wear_amount(p, wear[i]));
		}
		col = mix(col, vec3(1.0), wa);
		if (debug_on) { col = mix(col, vec3(1.0, 0.18, 0.33), smoothstep(0.02, 0.1, wa) * (1.0 - smoothstep(0.1, 0.3, wa)) * 0.9); }
	}

	// UV 라이트
	if (uv_on) {
		if (is_back) {
			col = col * 0.22 + vec3(0.02, 0.01, 0.07);
			vec4 seal = texture(seal_tex, UV);
			col = mix(col, seal.rgb, seal.a);
			emit += seal.rgb * seal.a * 2.2;
		} else {
			float lum = dot(col, vec3(0.3, 0.59, 0.11));
			col = mix(vec3(lum), col, 0.4) * 0.45 * vec3(0.62, 0.55, 1.0);
		}
	}

	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = uv_on ? 0.8 : 0.55;
	SPECULAR = 0.25;
}
