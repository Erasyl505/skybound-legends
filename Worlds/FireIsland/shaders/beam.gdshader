// Столб света над порталом — ориентир, видимый со всего острова. UV.y: 0 внизу, 1 вверху.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float intensity = 0.9;

void fragment() {
	float fade = pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.04, UV.y);
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float n = texture(noise_tex, vec2(UV.x * 2.0, UV.y * 3.0 - TIME * 0.15)).r;
	ALBEDO = color.rgb * intensity * fade * side * (0.5 + n);
}
