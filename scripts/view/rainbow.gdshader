shader_type canvas_item;
// Shared rainbow effect plus hit flash for CreatureView (ART.md: the only "gradient").
// Hue-shifts every coloured pixel; the dark outline and white eyes have no saturation, so they stay.

uniform bool rainbow_on = false;
uniform float hue_speed = 0.25;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float rainbow_boost : hint_range(0.0, 1.0) = 0.35;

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
	vec4 col = texture(TEXTURE, UV) * COLOR;
	if (rainbow_on) {
		vec3 hsv = rgb2hsv(col.rgb);
		// Colours are mapped by position too, so the body shows a band of hues.
		float shift = TIME * hue_speed + UV.x * 0.5;
		hsv.x = fract(hsv.x + shift);
		hsv.y = clamp(hsv.y + rainbow_boost * step(0.2, hsv.y), 0.0, 1.0);
		col.rgb = hsv2rgb(hsv);
	}
	col.rgb = mix(col.rgb, vec3(1.0), flash * col.a);
	COLOR = col;
}
