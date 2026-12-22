shader_type canvas_item;
// Packs a picture with linear light values into 8 bits for each color, for a store of
// `StillView`. A cube root keeps the dark values exact. `still_mix` unpacks the values.

// The largest light value that a store keeps. `still_mix` has the same value.
const float RANGE = 6.0;
// Each layer has its own noise, so that the noise of four layers does not add up.
uniform float seed = 0.0;

void fragment() {
	vec3 light = clamp(texture(TEXTURE, UV).rgb / RANGE, 0.0, 1.0);
	vec3 packed = pow(light, vec3(1.0 / 3.0));
	// A little noise hides the steps of the 8 bits.
	packed += (fract(sin(dot(FRAGCOORD.xy + vec2(seed * 17.0, seed * 5.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
	COLOR = vec4(packed, 1.0);
}
