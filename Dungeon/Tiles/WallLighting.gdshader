shader_type canvas_item;

// Each texel describes one authored wall tile: signed face direction in RG,
// the face's base offset in B, and a valid face flag in A.
uniform sampler2D faces : filter_nearest, repeat_disable;
uniform vec2 grid_origin;
uniform bool prop_face = false;

varying vec2 world_position;
varying vec2 canvas_x;
varying vec2 canvas_y;
varying vec2 face_normal;
varying float face_height;

const float TILE_SIZE = 16.0;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	canvas_x = CANVAS_MATRIX[0].xy;
	canvas_y = CANVAS_MATRIX[1].xy;
}

void fragment() {
	face_normal = vec2(0.0);
	face_height = 0.0;
	if (prop_face) {
		// The stone and wooden pillars are drawn as a single tall atlas
		// region. Anchor the face at its base even above the occupied cell.
		// Both pillar sprites have eight transparent pixels below the base.
		float sprite_height = abs(REGION_RECT.w) / TEXTURE_PIXEL_SIZE.y;
		float bottom_padding = sprite_height > TILE_SIZE + 1.0 ? 8.0 : 0.0;
		float sprite_bottom = (REGION_RECT.y + REGION_RECT.w) / TEXTURE_PIXEL_SIZE.y - bottom_padding;
		float height = max(0.0, sprite_bottom - UV.y / TEXTURE_PIXEL_SIZE.y);
		face_normal = normalize(canvas_y);
		face_height = clamp(height / 64.0, 0.0, 1.0);
		LIGHT_VERTEX.xy = VERTEX + canvas_y * height;
		SHADOW_VERTEX = LIGHT_VERTEX.xy + canvas_y * 0.75;
	} else {
		vec2 tile_position = (world_position - grid_origin) / TILE_SIZE;
		ivec2 cell = ivec2(floor(tile_position));
		ivec2 last_cell = textureSize(faces, 0) - ivec2(1);
		vec4 face = texelFetch(faces, clamp(cell, ivec2(0), last_cell), 0);
		if (face.a > 0.5) {
			vec2 normal = round(face.rg * 255.0) - vec2(1.0);
			vec2 within_tile = fract(tile_position) * TILE_SIZE - vec2(8.0);
			float edge = round(face.b * 255.0) - 32.0;
			float inset = edge - dot(within_tile, normal);
			vec2 screen_normal = canvas_x * normal.x + canvas_y * normal.y;
			face_normal = normalize(screen_normal);
			face_height = clamp(inset / 32.0, 0.0, 1.0);
			// A point just outside the footprint avoids sampling this wall's own
			// shadow. Other walls still use the engine's normal shadow test.
			LIGHT_VERTEX.xy = VERTEX + screen_normal * inset;
			SHADOW_VERTEX = LIGHT_VERTEX.xy + screen_normal * 0.75;
		}
	}
}

void light() {
	float incidence = 1.0;
	if (dot(face_normal, face_normal) > 0.5) {
		vec2 to_light = LIGHT_IS_DIRECTIONAL ? LIGHT_DIRECTION.xy : LIGHT_POSITION.xy - LIGHT_VERTEX.xy;
		float facing = dot(face_normal, to_light) / max(length(to_light), 0.001);
		incidence = smoothstep(0.0, 0.85, facing) * mix(1.0, 0.78, face_height);
	}
	LIGHT = vec4(COLOR.rgb * LIGHT_COLOR.rgb * LIGHT_ENERGY * incidence, LIGHT_COLOR.a);
}
