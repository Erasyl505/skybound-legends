// Текущая лава: две прокручивающиеся текстуры шума, тёмная корка и яркая светящаяся магма.
// UV.y — вдоль течения (в метрах * uv_scale), UV.x — поперёк.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 hot_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.32, 0.04, 1.0);
uniform vec4 crust_color : source_color = vec4(0.07, 0.03, 0.02, 1.0);
uniform float flow_speed = 0.05;
uniform float emission_strength = 4.0;
uniform float crust_amount = 0.62;
uniform vec2 uv_scale = vec2(0.08, 0.08);

void fragment() {
	vec2 uv = UV * uv_scale;
	float n1 = texture(noise_tex, uv + vec2(0.0, -TIME * flow_speed)).r;
	float n2 = texture(noise_tex, uv * 2.3 + vec2(TIME * flow_speed * 0.4, -TIME * flow_speed * 1.6)).r;
	float n3 = texture(noise_tex, uv * 0.45 + vec2(-TIME * flow_speed * 0.2, -TIME * flow_speed * 0.5)).r;
	float n = n1 * 0.5 + n2 * 0.3 + n3 * 0.2;
	float crust = smoothstep(crust_amount - 0.06, crust_amount + 0.08, n);
	vec3 lava = mix(mid_color.rgb, hot_color.rgb, smoothstep(0.55, 0.25, n));
	ALBEDO = mix(lava * 0.35, crust_color.rgb, crust);
	EMISSION = lava * emission_strength * (1.0 - crust) + mid_color.rgb * 0.15 * crust;
	ROUGHNESS = mix(0.35, 0.95, crust);
	METALLIC = 0.0;
}
