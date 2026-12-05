// Вихрь портала: вращающаяся огненно-золотая энергия в круге (UV 0..1 — квадрат вокруг круга).
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 outer_color : source_color = vec4(1.0, 0.3, 0.04, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float intensity = 2.2;
uniform float spin = 0.06;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x) / 6.2831853;
	float s1 = texture(noise_tex, vec2(a * 2.0 + TIME * spin + r * 0.6, r * 0.9 - TIME * 0.25)).r;
	float s2 = texture(noise_tex, vec2(a * 3.0 - TIME * spin * 1.7 - r * 0.4, r * 1.7 - TIME * 0.4)).r;
	float swirl = s1 * 0.6 + s2 * 0.4;
	float edge = smoothstep(1.0, 0.9, r);
	float rim = smoothstep(0.75, 0.95, r) * edge;
	vec3 col = mix(outer_color.rgb, inner_color.rgb, smoothstep(0.35, 0.75, swirl) * (1.0 - r * 0.5));
	col += inner_color.rgb * pow(max(0.0, 1.0 - r), 2.5) * 1.5;
	col += outer_color.rgb * rim * 1.5;
	ALBEDO = col * intensity * edge * (0.45 + 0.75 * swirl);
}
