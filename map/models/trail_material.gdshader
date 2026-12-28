shader_type spatial;
render_mode unshaded, shadows_disabled;
// For marks on the ground that should show through crops and trees on the same hex,
// but not through a house or a mountain further to the front.

#include "res://map/models/colors.gdshaderinc"

// How far everything is moved towards the camera. It stays in the same spot on screen.
uniform float lift = 0.9;

void vertex() {
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= max(1.0 - lift / length(seen), 0.1);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	ALBEDO = to_output(COLOR.rgb, OUTPUT_IS_SRGB);
}
