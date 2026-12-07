shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://ecosystem/cut.gdshaderinc"
varying vec3 wp;
varying vec3 n;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; n = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment(){ vec3 d = normalize(n); if(cut_discard(wp,FRAGCOORD.xy,d)){discard;} float l = 0.38 + 0.62 * max(dot(d,normalize(vec3(-0.5,1.0,0.7))),0.0); ALBEDO = vec3(0.78,0.82,0.86)*l; }
