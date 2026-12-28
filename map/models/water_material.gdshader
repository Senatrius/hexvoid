shader_type spatial;
render_mode specular_disabled;
// Rivers, lakes and the sea: lighter near land, foam that washes along the shore and
// small ripples. Flat like everything else, and it takes light and shadows.
//
// COLOR.rgb is the colour of the water. COLOR.a says which of the six sides have
// land behind them, see get_shore_mask in map_layer.gd.

#include "res://map/models/colors.gdshaderinc"

group_uniforms shore;
uniform vec4 foam_color : source_color = vec4(0.93, 0.97, 0.98, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.6, 0.83, 0.85, 1.0);
/** How far shallow water reaches. A hex is 0.87 from its middle to a side. */
uniform float shallow_width : hint_range(0.0, 0.87) = 0.42;
uniform float shallow_strength : hint_range(0.0, 1.0) = 0.55;
uniform float foam_width : hint_range(0.0, 0.3) = 0.05;
/** The second line of foam that runs up to the shore. */
uniform float wave_strength : hint_range(0.0, 1.0) = 0.45;

group_uniforms surface;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.3;
uniform float speed : hint_range(0.0, 3.0) = 1.0;
/** The faint lines between hexes, as on land. */
uniform float line_strength : hint_range(0.0, 1.0) = 0.12;

const float HEX_EDGE = 0.8660254;

varying vec2 in_hex;
varying vec2 on_map;
varying flat int shores;

float random(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Soft blotches between 0.0 and 1.0.
float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 along = smoothstep(0.0, 1.0, fract(point));
	return mix(mix(random(cell), random(cell + vec2(1.0, 0.0)), along.x),
			mix(random(cell + vec2(0.0, 1.0)), random(cell + vec2(1.0, 1.0)), along.x), along.y);
}

void vertex() {
	in_hex = VERTEX.xz;
	on_map = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	shores = int(round(COLOR.a * 63.0));
}

void fragment() {
	float time = TIME * speed;
	float to_shore = 10.0;
	float to_water = 10.0;
	// In the same order as HexMath.NEIGHBOR_OFFSETS.
	for (int i = 0; i < 6; i++) {
		float angle = radians(60.0) * float(i);
		float to_side = HEX_EDGE - dot(in_hex, vec2(cos(angle), -sin(angle)));
		if ((shores >> i) % 2 == 1) {
			to_shore = min(to_shore, to_side);
		} else {
			to_water = min(to_water, to_side);
		}
	}
	float wobble = noise(on_map * 3.0 + vec2(time * 0.15, 0.0)) - 0.5;
	float blur = fwidth(in_hex.x) + 0.002;

	vec3 color = to_output(COLOR.rgb, OUTPUT_IS_SRGB);
	color *= 0.94 + 0.12 * noise(on_map * 0.6 - vec2(time * 0.05));
	color = mix(color, foam_color.rgb, line_strength * (1.0 - smoothstep(0.0, 0.012 + blur, to_water)));
	color = mix(color, shallow_color.rgb, shallow_strength
			* (1.0 - smoothstep(0.0, shallow_width, to_shore + wobble * 0.12)));

	// Short dashes that drift, stretched from side to side.
	vec2 drift = on_map * vec2(1.6, 6.5) + vec2(time * 0.12, sin(time * 0.4 + on_map.x) * 0.25);
	float ripple = smoothstep(0.8, 0.86, noise(drift)) * smoothstep(0.45, 0.6, noise(on_map * 0.9 + time * 0.08));
	color = mix(color, foam_color.rgb, ripple * ripple_strength * step(shallow_width * 0.5, to_shore));

	// One line runs up to the shore and fades in and out, one always lies there.
	float phase = fract(time * 0.12 + noise(on_map * 0.7) * 1.5);
	float wave_at = mix(shallow_width * 0.85, foam_width, phase) + wobble * 0.06;
	float wave = 1.0 - smoothstep(0.008, 0.012 + blur, abs(to_shore - wave_at));
	color = mix(color, foam_color.rgb, wave * wave_strength * sin(phase * PI));
	float foam = 1.0 - smoothstep(0.0, blur + 0.005,
			to_shore - foam_width * (1.0 + wobble * 1.2 + 0.25 * sin(time * 0.9 + on_map.x * 2.0)));
	ALBEDO = mix(color, foam_color.rgb, foam * 0.85);
	ROUGHNESS = 1.0;
}
