
shader_type spatial;

render_mode unshaded, cull_back, shadows_disabled;


// ==========================================
// ECLAIRAGE DU JOUEUR
// ==========================================

uniform vec4 base_color : source_color =
    vec4(0.65, 0.65, 0.65, 1.0);

uniform vec4 light_color : source_color =
    vec4(1.0, 0.95, 0.85, 1.0);

uniform vec4 light_position4d;
uniform float light_range = 14.0;
uniform float light_power = 2.2;
uniform float light_attenuation = 1.4;
uniform float light_levels = 19.0;
uniform bool beam_enabled = false;
uniform bool beam_hidden = false;
uniform vec3 beam_target;
uniform vec3 beam_axis;
uniform float beam_length;
varying float tile_brightness;
varying flat float tile_dither;
uniform vec3 positive_face_density = vec3(9.0, 14.0, 3.0);
uniform vec3 negative_face_density = vec3(4.0, 2.0, 12.0);
uniform float dither_pixel_size = 3.0;

float face_density(vec3 n) {
    vec3 weights = abs(n);
    vec3 counts = mix(negative_face_density, positive_face_density, step(vec3(0.0), n));
    return floor(dot(weights, counts) / max(dot(weights, vec3(1.0)), 0.0001) + 0.5);
}

float bayer2(vec2 p) {
    return 2.0 * p.x + 3.0 * p.y - 4.0 * p.x * p.y;
}
float bayer8(vec2 p) {
    return 16.0 * bayer2(mod(p, 2.0))
        + 4.0 * bayer2(mod(floor(p / 2.0), 2.0))
        + bayer2(floor(p / 4.0));
}
float beam_opacity(vec3 point, float top_y) {
    if (!beam_enabled) { return 1.0; }
    vec3 offset = point - beam_target;
    // Preserve the floor below the capsule, and nearby supporting ramps.
    if (beam_axis.y >= 0.0 && top_y <= beam_target.y - 0.65) { return 1.0; }
    if (offset.y < -0.35 && dot(offset.xz, offset.xz) < 1.0) { return 1.0; }
    float depth = dot(offset, beam_axis);
    float front = 0.30 + 0.50 * abs(beam_axis.y);
    if (depth <= front || depth > beam_length) { return 1.0; }
    float radius = mix(0.30, 8.0, clamp((depth-front)/8.0, 0.0, 1.0));
    float radial = length(offset - beam_axis * depth);
    if (radial >= radius) { return 1.0; }
    return 0.0;
}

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

uniform vec2 pivot_xw;
uniform vec2 direction_xw = vec2(1.0,0.0);
uniform vec2 clip_x;
uniform float anchor_x;
varying flat float section_valid;
varying flat float internal_face;
// Determine the cell immediately beyond an X endpoint. At a corner,
// the diagonal neighbour, not either cardinal neighbour, is relevant.
float endpoint_internal(vec2 cell, float t, float side, vec4 cardinal, vec4 diagonal) {
    vec2 p = direction_xw * t - cell;
    vec2 travel = direction_xw * side;
    bool cross_x = abs(travel.x) >= 0.000001 && abs(p.x - sign(travel.x)*0.5) <= 0.000001;
    bool cross_w = abs(travel.y) >= 0.000001 && abs(p.y - sign(travel.y)*0.5) <= 0.000001;
    if (cross_x && cross_w) {
        int idx = (travel.x > 0.0 ? 2 : 0) + (travel.y > 0.0 ? 1 : 0);
        return diagonal[idx];
    }
    if (cross_x) { return cardinal[travel.x > 0.0 ? 1 : 0]; }
    if (cross_w) { return cardinal[travel.y > 0.0 ? 3 : 2]; }
    return 0.0;
}
void vertex() {
    vec2 cell = UV - pivot_xw;
    float lo = clip_x.x;
    float hi = clip_x.y;
    for (int i=0; i<2; i++) {
        float d = direction_xw[i];
        if (abs(d)<0.000001) {
            if (cell[i]<=-0.5 || cell[i]>0.5) { hi=lo; }
        } else {
            float a=(cell[i]-0.5)/d;
            float b=(cell[i]+0.5)/d;
            lo=max(lo,min(a,b));
            hi=min(hi,max(a,b));
        }
    }
    section_valid = hi-lo>0.000001 ? 1.0 : 0.0;
    internal_face = 0.0;
    if (NORMAL.x > 0.5 && hi < clip_x.y - 0.000001) {
        internal_face = endpoint_internal(cell, hi, 1.0, CUSTOM1, CUSTOM2);
    } else if (NORMAL.x < -0.5 && lo > clip_x.x + 0.000001) {
        internal_face = endpoint_internal(cell, lo, -1.0, CUSTOM1, CUSTOM2);
    }
    VERTEX.x = anchor_x + mix(lo,max(lo,hi),VERTEX.x+0.5);

    vec3 tile_center = (MODEL_MATRIX * vec4(anchor_x+(lo+hi)*0.5,CUSTOM0.y,CUSTOM0.z,1.0)).xyz;
    float top_y = (MODEL_MATRIX * vec4(CUSTOM0.x, CUSTOM0.w, CUSTOM0.z, 1.0)).y;

    vec4 center4d = vec4(UV.x, UV2.x, UV2.y, UV.y);
    float distance4d = length(center4d - light_position4d);
    tile_brightness = round(clamp(pow(max(1.0-distance4d/light_range, 0.0), light_attenuation)*light_power, 0.0, 1.0)*light_levels)/light_levels;

    world_normal = normalize(
        MODEL_NORMAL_MATRIX * NORMAL
    );

    tile_dither = beam_opacity(tile_center, top_y) < 0.99 ? face_density(world_normal) : 64.0;

    world_position = (
        MODEL_MATRIX * vec4(VERTEX, 1.0)
    ).xyz;
}


// ==========================================
// FRAGMENT
// ==========================================

// Nested screen-space Bayer masks, one opaque pass.
void fragment() {
    if (section_valid < 0.5 || internal_face > 0.5) { discard; }
    if (tile_dither < 64.0) {
        vec2 pixel = mod(floor(FRAGCOORD.xy / max(dither_pixel_size, 1.0)), 8.0);
        if (beam_hidden || bayer8(pixel) >= tile_dither) { discard; }
    }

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
        * tile_brightness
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

}
