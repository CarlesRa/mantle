shader_type canvas_item;

// 0 = no blood, 1 = the screen is fully covered.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// Size in screen pixels of each blood block, to match the pixel art.
uniform float pixel_size = 4.0;
// How uneven the drips are. 0 makes a straight curtain.
uniform float drip_variation : hint_range(0.0, 1.0) = 0.6;
uniform vec4 blood_color : source_color = vec4(0.55, 0.02, 0.04, 1.0);
uniform vec4 dark_color : source_color = vec4(0.2, 0.0, 0.01, 1.0);

float hash(float n) {
	return fract(sin(n * 127.1 + 11.7) * 43758.5453);
}

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	float column = floor(UV.x * screen_size.x / pixel_size);
	float rows = screen_size.y / pixel_size;
	float y = floor(UV.y * rows) / rows;

	// Big drips shared by groups of columns, plus a little noise per column.
	float big_drip = hash(floor(column / 3.0));
	float small_drip = hash(column) * 0.15;
	float delay = (big_drip * 0.85 + small_drip) * drip_variation;
	float drip_length = progress * (1.0 + drip_variation) - delay;

	float covered = step(y, drip_length);
	vec3 color = mix(dark_color.rgb, blood_color.rgb, clamp(y / max(drip_length, 0.001), 0.0, 1.0));
	COLOR = vec4(color, covered);
}