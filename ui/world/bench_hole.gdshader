shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
// A hole in the picture of the bench. The room behind the picture shows through it. A thing of the room that
// is nearer to the camera than the case has this shader, so the case does not cover it.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
