shader_type canvas_item;
// The rainbow effect of rainbow.gdshader for premultiplied-alpha textures (P5-6): creature
// drawings baked by DrawingBake. Undoes the premultiplication, shifts the hue exactly as
// rainbow.gdshader does (same uniforms and defaults: keep the two in step), then premultiplies again.
render_mode blend_premul_alpha;

uniform bool rainbow_on = true;
uniform float hue_speed = 0.25;
uniform float rainbow_boost : hint_range(0.0, 1.0) = 0.15;
// Pixels darker than this (the outline) keep their colour.
uniform float outline_value = 0.3;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 col = COLOR;
	if (rainbow_on && col.a > 0.0) {
		vec3 hsv = rgb2hsv(col.rgb / col.a);
		float body = step(outline_value, hsv.z);
		hsv.x = fract(hsv.x + TIME * hue_speed * body);
		hsv.y = clamp(hsv.y + rainbow_boost * step(0.2, hsv.y) * body, 0.0, 1.0);
		col.rgb = hsv2rgb(hsv) * col.a;
	}
	COLOR = col;
}
