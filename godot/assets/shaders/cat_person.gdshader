shader_type canvas_item;

uniform vec4 fur_base : source_color = vec4(0.788, 0.522, 0.302, 1.0);
uniform vec4 fur_light : source_color = vec4(0.878, 0.639, 0.416, 1.0);
uniform vec4 fur_shadow : source_color = vec4(0.580, 0.353, 0.220, 1.0);
uniform vec4 cloth_base : source_color = vec4(0.184, 0.467, 0.455, 1.0);
uniform vec4 cloth_light : source_color = vec4(0.333, 0.627, 0.604, 1.0);
uniform vec4 cloth_shadow : source_color = vec4(0.141, 0.357, 0.349, 1.0);
uniform vec4 eye_tint : source_color = vec4(0.847, 0.639, 0.302, 1.0);
uniform float pattern_id = 1.0;
uniform float feature_id = 0.0;

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	vec3 source = texel.rgb;
	vec3 color = source;
	bool fur_pixel = false;

	if (distance(source, vec3(0.788, 0.522, 0.302)) < 0.025) {
		color = fur_base.rgb;
		fur_pixel = true;
	} else if (distance(source, vec3(0.878, 0.639, 0.416)) < 0.025) {
		color = fur_light.rgb;
		fur_pixel = true;
	} else if (distance(source, vec3(0.580, 0.353, 0.220)) < 0.025) {
		color = fur_shadow.rgb;
		fur_pixel = true;
	}

	if (distance(source, vec3(0.184, 0.467, 0.455)) < 0.025) {
		color = cloth_base.rgb;
	} else if (distance(source, vec3(0.333, 0.627, 0.604)) < 0.025) {
		color = cloth_light.rgb;
	} else if (distance(source, vec3(0.141, 0.357, 0.349)) < 0.025) {
		color = cloth_shadow.rgb;
	}

	// The source sprite reserves a warm iris pixel separate from the dark outline.
	if (distance(source, vec3(0.847, 0.639, 0.302)) < 0.025) {
		color = eye_tint.rgb;
	}

	vec2 pixel = floor(UV * vec2(32.0, 48.0));
	if (fur_pixel && pattern_id > 0.5 && pattern_id < 1.5) {
		float stripe = step(0.72, fract((pixel.y + floor(pixel.x * 0.18)) / 5.0));
		color = mix(color, fur_shadow.rgb, stripe * 0.42);
	} else if (fur_pixel && pattern_id > 1.5 && pattern_id < 2.5) {
		if (pixel.y > 19.0 && pixel.y < 30.0 && pixel.x > 12.0 && pixel.x < 20.0) {
			color = vec3(0.90, 0.87, 0.78);
		}
	} else if (fur_pixel && pattern_id > 2.5 && pattern_id < 3.5) {
		float patch = mod(floor(pixel.x / 7.0) + floor(pixel.y / 8.0), 3.0);
		if (patch < 1.0) {
			color = mix(color, fur_light.rgb, 0.8);
		} else if (patch > 1.8) {
			color = mix(color, fur_shadow.rgb, 0.65);
		}
	} else if (fur_pixel && pattern_id > 3.5 && pattern_id < 4.5) {
		vec2 spot_cell = mod(pixel, vec2(7.0, 7.0)) - vec2(3.0);
		float spot = 1.0 - step(2.2, length(spot_cell));
		color = mix(color, fur_shadow.rgb, spot * 0.55);
	} else if (fur_pixel && pattern_id > 4.5) {
		if (pixel.y < 17.0 || pixel.x < 8.0 || pixel.x > 24.0) {
			color = mix(color, fur_shadow.rgb, 0.55);
		}
	}

	// Feature presets add small ear/tail contrast variations without changing frame pivots.
	if (feature_id > 0.5 && feature_id < 1.5 && fur_pixel && pixel.y < 7.0) {
		color = mix(color, fur_light.rgb, 0.25);
	} else if (feature_id > 1.5 && feature_id < 2.5 && fur_pixel && pixel.y > 30.0) {
		color = mix(color, fur_base.rgb, 0.25);
	} else if (feature_id > 2.5 && fur_pixel && pixel.y > 27.0 && mod(pixel.x, 4.0) < 1.0) {
		color = mix(color, fur_shadow.rgb, 0.45);
	}

	COLOR = vec4(color, texel.a) * COLOR;
}
