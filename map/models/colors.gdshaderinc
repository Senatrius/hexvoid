// Colours of models and instances are sRGB. Most renderers work in linear light and
// need them converted; Compatibility doesn't. StandardMaterial3D does the same.
vec3 to_output(vec3 color, bool is_output_srgb) {
	if (is_output_srgb) {
		return color;
	}
	return mix(pow((color + 0.055) / 1.055, vec3(2.4)), color / 12.92,
			lessThan(color, vec3(0.04045)));
}
