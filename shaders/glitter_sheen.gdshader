shader_type canvas_item;

uniform float glitter_density : hint_range(10.0, 400.0) = 120.0;
uniform float glitter_size : hint_range(0.05, 1.0) = 0.3;
uniform float sparkle_speed : hint_range(0.1, 5.0) = 1.5;
uniform float ripple_intensity : hint_range(0.0, 0.05) = 0.01;
uniform float ripple_speed : hint_range(0.1, 5.0) = 1.0;
uniform float ripple_width : hint_range(0.5, 8.0) = 2.0; // Controls the physical width/frequency of the wave band
uniform float ripple_softness : hint_range(0.01, 0.8) = 0.3; // Controls gradient edge smoothness
uniform vec4 glitter_color : source_color = vec4(1.0, 0.9, 1.0, 1.0);
uniform float layer_opacity : hint_range(0.0, 1.0) = 0.4;

float random(vec2 st) {
    return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

void vertex() {
    float wave = sin(VERTEX.x * 0.02 + TIME * ripple_speed) * cos(VERTEX.y * 0.02 + TIME * ripple_speed);
    VERTEX += vec2(wave, wave) * ripple_intensity * 100.0;
}

void fragment() {
    vec2 uv = UV * glitter_density;
    vec2 grid_index = floor(uv);
    vec2 grid_uv = fract(uv);

    // Twinkling logic per cell
    float rand = random(grid_index);
    float sparkle_time = sin(TIME * sparkle_speed + rand * 6.2831);
    float is_sparkling = step(0.85, sparkle_time); 
    is_sparkling *= random(grid_index + vec2(1.0, 1.0));

    // Speck size calculation
    vec2 centered_uv = grid_uv - 0.5;
    float dist = length(centered_uv);
    float speck = 1.0 - smoothstep(0.0, glitter_size, dist);
    speck *= is_sparkling;

    // Moving sheen / ripple band using adjustable width and softness
    float sheen = sin((UV.x + UV.y) * ripple_width - TIME * ripple_speed * 1.2);
    
    float edge0 = clamp(0.5 - ripple_softness, 0.0, 0.49);
    float edge1 = clamp(0.5 + ripple_softness, 0.51, 1.0);
    sheen = smoothstep(edge0, edge1, sheen);

    // Apply sheen ONLY to active glitter specks
    float highlighted_speck = speck * (1.0 + sheen * 3.0);

    float final_alpha = highlighted_speck * layer_opacity;
    vec3 final_color = glitter_color.rgb;

    COLOR = vec4(final_color, clamp(final_alpha, 0.0, 1.0));
}