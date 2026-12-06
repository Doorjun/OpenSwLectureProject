shader_type canvas_item;

uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform bool shadow_from_feet = false;
uniform vec2 feet_offset;
uniform bool feet_in_world_space = false;

varying vec2 shadow_anchor;

void vertex() {
	vec4 world_feet = vec4(feet_offset, 0.0, 1.0);
	if (!feet_in_world_space) {
		world_feet = MODEL_MATRIX * world_feet;
	}
	shadow_anchor = (CANVAS_MATRIX * world_feet).xy;
}

void fragment() {
	if (shadow_from_feet) {
		SHADOW_VERTEX = shadow_anchor;
	}
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash_amount);
}
