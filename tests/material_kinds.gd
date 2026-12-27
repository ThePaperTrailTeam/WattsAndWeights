class_name MaterialKinds
extends RefCounted
## The kinds of material of a 3D room. Two materials are of one kind if they use the same program.

## The settings of a material that make a new program for the graphics card.
const KIND: Array[String] = [
	"transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "shading_mode", "diffuse_mode", "specular_mode", "vertex_color_use_as_albedo",
	"normal_enabled", "emission_enabled", "emission_operator", "ao_enabled", "rim_enabled", "clearcoat_enabled", "anisotropy_enabled", "heightmap_enabled",
	"subsurf_scatter_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled", "uv1_triplanar", "uv1_world_triplanar", "texture_filter", "texture_repeat",
	"metallic_texture_channel", "roughness_texture_channel", "ao_texture_channel", "billboard_mode", "grow", "proximity_fade_enabled", "distance_fade_mode",
	"disable_ambient_light", "disable_receive_shadows", "disable_fog",
]


## Each kind of material that a world shows, with the color of one of its materials.
static func of(world: Node3D) -> Dictionary[String, Color]:
	var out: Dictionary[String, Color] = {}
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		for surface: int in mesh.mesh.get_surface_count():
			var made: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			if made != null:
				var parts: PackedStringArray = PackedStringArray()
				for setting: String in KIND:
					parts.append("%s=%s" % [setting, made.get(setting)])
				out[" ".join(parts)] = made.albedo_color
	return out
