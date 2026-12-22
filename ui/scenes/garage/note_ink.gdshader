shader_type canvas_item;
render_mode blend_mul;
// The ink of a pen on the paper of the sticky note. The ink makes the picture below it
// darker, so the fibers and the light of the paper show through the text.

// The size of one point of a window of 1280 x 720, in points of this window.
uniform float grain = 1.0;

varying vec4 pen;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void vertex() {
	pen = COLOR;
}

void fragment() {
	float cover = texture(TEXTURE, UV).a * pen.a;
	// The pen does not press with the same force at each place.
	cover *= 0.93 + 0.07 * cloud(FRAGCOORD.xy / (7.0 * grain));
	// A fiber of the paper takes less ink at some points.
	cover *= 1.0 - 0.22 * step(0.94, hash(floor(FRAGCOORD.xy / grain)));
	COLOR = vec4(mix(vec3(1.0), pen.rgb, cover), 1.0);
}
