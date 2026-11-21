shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

uniform float scanline_count : hint_range(100.0, 1200.0) = 540.0;
uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.22;
uniform float curvature : hint_range(0.0, 0.15) = 0.025;
uniform float vignette_intensity : hint_range(0.0, 2.0) = 0.45;
uniform float aberration_amount : hint_range(0.0, 0.02) = 0.0025;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float cast_fx_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float rainbow_cycle_speed : hint_range(0.0, 20.0) = 4.5;
uniform float flicker_speed : hint_range(0.0, 60.0) = 15.0;
uniform float brightness_boost : hint_range(1.0, 2.0) = 1.15;

vec2 curve_uv(vec2 uv) {
	vec2 delta = uv - 0.5;
	float delta2 = dot(delta, delta);
	return uv + delta * delta2 * curvature * 4.0;
}

float random(vec2 st) {
	return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

void fragment() {
	vec2 curved_uv = curve_uv(SCREEN_UV);
	
	// Boundary check for curved glass edges
	if (curved_uv.x < 0.0 || curved_uv.x > 1.0 || curved_uv.y < 0.0 || curved_uv.y > 1.0) {
		COLOR = vec4(0.02, 0.02, 0.025, 1.0);
	} else {
		// Glitch displacement when glitch_intensity > 0
		if (glitch_intensity > 0.001) {
			float slice_y = floor(curved_uv.y * 32.0);
			float slice_noise = random(vec2(slice_y, floor(TIME * 24.0)));
			if (slice_noise > (1.0 - glitch_intensity * 0.4)) {
				curved_uv.x += (random(vec2(slice_y, TIME)) - 0.5) * glitch_intensity * 0.06;
			}
		}
		
		// Chromatic Aberration (expanded during cast pulse)
		float ca = aberration_amount + (glitch_intensity * 0.008) + (cast_fx_intensity * 0.016);
		vec2 ca_offset = vec2(ca, ca * 0.45);
		float r = texture(screen_texture, curved_uv + ca_offset).r;
		float g = texture(screen_texture, curved_uv).g;
		float b = texture(screen_texture, curved_uv - ca_offset).b;
		vec3 color = vec3(r, g, b);
		
		// Psychedelic Outrun Rainbow Gradient Wash
		if (cast_fx_intensity > 0.001) {
			// Diagonal travelling Outrun rainbow wave
			float hue = fract((curved_uv.x * 0.75 + curved_uv.y * 0.5) + TIME * rainbow_cycle_speed * 0.3);
			vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (hue + vec3(0.0, 0.33, 0.67)));
			// Color tint towards neon magenta/cyan/yellow
			vec3 outrun_tint = mix(color, color * rainbow * 1.9 + rainbow * 0.22, cast_fx_intensity * 0.8);
			color = mix(color, outrun_tint, cast_fx_intensity);
			
			// VHS horizontal tracking pulse
			float vhs_line = sin(curved_uv.y * 36.0 - TIME * 14.0);
			color += vec3(0.09, 0.02, 0.12) * vhs_line * cast_fx_intensity;
		}
		
		// Scanlines
		float scanline = sin(curved_uv.y * scanline_count * 3.14159265);
		scanline = (scanline * 0.5) + 0.5;
		color *= 1.0 - (scanline * scanline_intensity);
		
		// Subtle CRT refresh flicker
		float flicker = sin(TIME * flicker_speed) * 0.0025;
		color += flicker;
		
		// Vignette / tube falloff
		float vig = 16.0 * curved_uv.x * curved_uv.y * (1.0 - curved_uv.x) * (1.0 - curved_uv.y);
		vig = clamp(pow(vig, vignette_intensity * 0.5), 0.0, 1.0);
		color *= vig;
		
		// Phosphor brightness boost
		color *= brightness_boost;
		
		COLOR = vec4(color, 1.0);
	}
}
