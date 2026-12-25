shader_type canvas_item;
// P5 章节调色 / 暗角 / 颗粒 / 熔岩热浪：只作用于 WorldView 女世界层（HUD 在其上）。
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 shadow_tint = vec3(0.88, 0.84, 0.78);
uniform vec3 mid_tint = vec3(1.04, 0.98, 0.88);
uniform vec3 high_tint = vec3(1.08, 1.02, 0.86);
uniform float contrast = 1.05;
uniform float saturation = 1.04;
uniform float vignette = 0.34;
uniform float grain = 0.028;
uniform float bloom_lift = 0.08;
uniform float heat = 0.0;
uniform float flash_red = 0.0;
uniform float fade_black = 0.0;
uniform float time_offset = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (heat > 0.001) {
		float w = sin(uv.y * 82.0 + TIME * 2.6) + sin(uv.x * 47.0 - TIME * 1.9);
		uv.x += w * 0.0013 * heat * (0.35 + 0.65 * uv.y);
	}
	vec3 c = texture(screen_tex, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// 饱和度
	c = mix(vec3(l), c, saturation);
	// 对比度
	c = (c - 0.5) * contrast + 0.5;
	// 章节三级染色（暗部/中调/高光）
	vec3 low = c * shadow_tint;
	vec3 mid = c * mid_tint;
	vec3 high = c * high_tint + high_tint * bloom_lift;
	vec3 graded = mix(low, mid, smoothstep(0.0, 0.48, l));
	graded = mix(graded, high, smoothstep(0.62, 1.0, l));
	c = mix(c, graded, 0.78);
	// 高光柔和提升（无额外 pass 的轻量 bloom 近似）
	c += pow(smoothstep(0.72, 1.0, l), 2.0) * high_tint * bloom_lift * 0.9;
	// 暗角
	vec2 q = uv - 0.5;
	float v = smoothstep(0.30, 0.86, length(q * vec2(1.0, 0.84)));
	c *= 1.0 - v * vignette;
	// 轻微抖动颗粒（用时间量化避免逐帧闪噪）
	float g = hash(floor(uv * vec2(960.0, 540.0)) + floor(TIME * 12.0));
	c += (g - 0.5) * grain;
	// 受击红/白闪与转场黑
	c = mix(c, vec3(0.75, 0.06, 0.08), flash_red * 0.35);
	c *= 1.0 - fade_black;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
