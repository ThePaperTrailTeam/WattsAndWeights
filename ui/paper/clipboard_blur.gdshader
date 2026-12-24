shader_type canvas_item;
// The room behind the clipboard, out of focus: the eye looks at the page in the hand.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// 0 is a sharp room, and 1 is the full blur.
uniform float amount = 1.0;
// How much darker the room is behind the page.
uniform float shade = 0.22;

void fragment() {
	float level = 3.4 * amount;
	vec2 step = SCREEN_PIXEL_SIZE * exp2(level) * 0.7;
	vec3 sum = textureLod(screen, SCREEN_UV, level).rgb * 0.2;
	sum += textureLod(screen, SCREEN_UV + step * vec2(1.0, 0.4), level).rgb * 0.2;
	sum += textureLod(screen, SCREEN_UV + step * vec2(-0.4, 1.0), level).rgb * 0.2;
	sum += textureLod(screen, SCREEN_UV + step * vec2(-1.0, -0.4), level).rgb * 0.2;
	sum += textureLod(screen, SCREEN_UV + step * vec2(0.4, -1.0), level).rgb * 0.2;
	COLOR = vec4(sum * (1.0 - shade * amount), 1.0);
}
