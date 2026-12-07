
shader_type spatial;

render_mode unshaded, cull_back, shadows_disabled;


// ==========================================
// ECLAIRAGE DU JOUEUR
// ==========================================

uniform vec4 base_color : source_color =
    vec4(0.65, 0.65, 0.65, 1.0);

uniform vec4 light_color : source_color =
    vec4(1.0, 0.95, 0.85, 1.0);

uniform float opacity = 0.30;
uniform float brightness = 1.0;

uniform float face_minimum = 0.05;

uniform vec3 light_position;


// ==========================================
// ECLAIRAGE DES PROPS
// ==========================================

uniform int prop_light_count = 0;

uniform vec4 prop_light_positions[8];

uniform vec4 prop_light_colors[8];


// ==========================================
// DONNEES GEOMETRIQUES
// ==========================================

varying vec3 world_normal;

varying vec3 world_position;


// ==========================================
// VERTEX
// ==========================================

void vertex() {

    world_normal = normalize(
        MODEL_NORMAL_MATRIX * NORMAL
    );

    world_position = (
        MODEL_MATRIX * vec4(VERTEX, 1.0)
    ).xyz;
}


// ==========================================
// FRAGMENT
// ==========================================

void fragment() {

    vec3 surface_normal = normalize(world_normal);


    // --------------------------------------
    // LUMIERE DU JOUEUR
    // --------------------------------------

    vec3 player_dir = light_position - world_position;

    float player_dist = max(length(player_dir), 0.0001);

    player_dir = player_dir / player_dist;

    float player_incidence = max(
        dot(surface_normal, player_dir),
        0.0
    );

    float player_face_light = mix(
        face_minimum,
        1.0,
        player_incidence
    );

    vec3 illumination = light_color.rgb
        * brightness
        * player_face_light;


    // --------------------------------------
    // LUMIERES ARCHITECTURALES
    // --------------------------------------

    for (int i = 0; i < 8; i++) {

        if (i < prop_light_count) {

            vec4 lamp_position = prop_light_positions[i];

            vec4 lamp_data = prop_light_colors[i];

            vec3 lamp_offset = lamp_position.xyz
                - world_position;

            float hidden_dist = lamp_position.w;

            float dist_4d = sqrt(
                dot(lamp_offset, lamp_offset)
                + hidden_dist * hidden_dist
            );

            float lamp_radius = max(
                lamp_data.w,
                0.0001
            );

            if (dist_4d < lamp_radius) {

                float lamp_attenuation = pow(
                    max(1.0 - dist_4d / lamp_radius, 0.0),
                    1.5
                );

                vec3 lamp_dir = lamp_offset / max(
                    length(lamp_offset),
                    0.0001
                );

                float lamp_incidence = max(
                    dot(surface_normal, lamp_dir),
                    0.0
                );

                float lamp_face_light = mix(
                    0.05,
                    1.0,
                    lamp_incidence
                );

                illumination += lamp_data.rgb
                    * lamp_attenuation
                    * lamp_face_light;
            }
        }
    }


    // --------------------------------------
    // COULEUR FINALE
    // --------------------------------------

    ALBEDO = clamp(
        base_color.rgb * illumination,
        vec3(0.0),
        vec3(1.0)
    );
    ALPHA = opacity;
}
