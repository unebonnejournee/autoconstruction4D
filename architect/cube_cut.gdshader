shader_type spatial;

render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 base_color : source_color =
    vec4(0.65, 0.68, 0.71, 1.0);

#include "res://ecosystem/cut.gdshaderinc"
varying vec3 wp;
varying vec3 world_normal;

void vertex() {

    wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    world_normal = normalize(
        MODEL_NORMAL_MATRIX * NORMAL
    );
}

void fragment() {

    vec3 n = normalize(world_normal);
    if(cut_discard(wp,FRAGCOORD.xy,n)){discard;}

    float light = 0.65;

    if (n.y > 0.5) {

        light = 1.0;

    } else if (n.y < -0.5) {

        light = 0.35;

    } else if (n.x > 0.5) {

        light = 0.62;

    } else if (n.x < -0.5) {

        light = 0.78;

    } else if (n.z > 0.5) {

        light = 0.84;

    } else {

        light = 0.52;
    }

    ALBEDO = base_color.rgb * light;
}
