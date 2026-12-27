shader_type canvas_item;
// A photo in a newspaper: gray, printed as round dots of ink on the paper.

uniform vec4 ink : source_color = vec4(0.13, 0.12, 0.12, 1.0);
uniform vec4 paper : source_color = vec4(0.87, 0.84, 0.76, 1.0);
// The size of one dot, in units of the screen.
uniform float dot_size = 2.6;
// The flash of the photographer.
uniform float gain = 1.0;
uniform vec2 place = vec2(400.0, 225.0);

void fragment() {
	vec2 at = UV * place / dot_size;
	at = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * at;
	vec2 middle = (transpose(mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071))) * (floor(at) + 0.5)) * dot_size / place;
	float level = dot(textureLod(TEXTURE, clamp(middle, vec2(0.0), vec2(1.0)), 0.0).rgb, vec3(0.3, 0.59, 0.11));
	float soft = dot(texture(TEXTURE, UV).rgb, vec3(0.3, 0.59, 0.11));
	level = clamp(pow(min(mix(level, soft, 0.45) * gain, 1.0), 0.6), 0.03, 0.97);
	float far = length(fract(at) - 0.5) * 1.414;
	float dark = smoothstep(far - 0.16, far + 0.16, sqrt(1.0 - level) * 1.06);
	COLOR = vec4(mix(paper.rgb, ink.rgb, dark), 1.0);
}
