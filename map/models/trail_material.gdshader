shader_type spatial;
render_mode unshaded, shadows_disabled;
// For marks on the ground that should show through crops and trees on the same hex,
// but not through a house or a mountain further to the front.

// How far everything is moved towards the camera. It stays in the same spot on screen.
uniform float lift = 0.9;

vec3 to_linear(vec3 color) {
	return mix(pow((color + 0.055) / 1.055, vec3(2.4)), color / 12.92,
			lessThan(color, vec3(0.04045)));
}

void vertex() {
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= max(1.0 - lift / length(seen), 0.1);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	ALBEDO = to_linear(COLOR.rgb);
}
