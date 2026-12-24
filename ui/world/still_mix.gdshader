shader_type canvas_item;
// Mixes the still light layers of a 3D scene. Each layer is a picture of the room in one
// light, with linear values. The sum gets one tone curve, as a camera gives it.

uniform sampler2D layer_a : filter_linear;
uniform sampler2D layer_b : filter_linear;
uniform sampler2D layer_c : filter_linear;
uniform sampler2D layer_d : filter_linear;
uniform vec3 weight_a = vec3(0.0);
uniform vec3 weight_b = vec3(0.0);
uniform vec3 weight_c = vec3(0.0);
uniform vec3 weight_d = vec3(0.0);
uniform float exposure = 1.0;
// 1.0 if the layers are the packed stores of `still_pack`, and 0.0 if they hold light values.
uniform float packed = 0.0;
// The largest light value of a packed store. `still_pack` has the same value.
const float RANGE = 6.0;
// A picture above another one fades with this value.
uniform float alpha = 1.0;
// 1.0 if the first layer has a clear background, as the picture of the workbench. Then its colors
// are weaker at the edge of a thing, and the shader makes them full before the curve.
uniform float cut = 0.0;

vec3 tone(vec3 x) {
	// A filmic curve: dark values keep their contrast, and bright values do not clip hard.
	x *= 0.6;
	return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

vec3 layer(sampler2D store, vec2 uv) {
	vec3 value = texture(store, uv).rgb;
	return packed > 0.5 ? value * value * value * RANGE : value;
}

void fragment() {
	vec3 light = layer(layer_a, UV) * weight_a + layer(layer_b, UV) * weight_b
			+ layer(layer_c, UV) * weight_c + layer(layer_d, UV) * weight_d;
	float solid = 1.0;
	if (cut > 0.5) {
		solid = clamp(texture(layer_a, UV).a, 0.0, 1.0);
		light /= max(solid, 0.001);
	}
	vec3 color = pow(tone(light * exposure), vec3(1.0 / 2.2));
	// A little noise hides the steps of the dark tones.
	color += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
	COLOR = vec4(color, alpha * solid);
}
