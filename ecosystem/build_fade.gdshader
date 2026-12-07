shader_type spatial;
render_mode cull_back;
#include "res://ecosystem/cut.gdshaderinc"
uniform vec4 tint : source_color=vec4(1.0);
uniform float build_opacity=0.0;
uniform bool editor_mode=false;
uniform bool glowing=false;
uniform bool window_enabled=false;
uniform vec3 window_center=vec3(0.0);
uniform float window_half_size=15.5;
uniform float beam_length=0.0;

varying vec3 wp;
varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize(MODEL_NORMAL_MATRIX*NORMAL); }
void fragment(){
    vec3 n=normalize(wn);
    if(window_enabled && any(greaterThan(abs(wp-window_center),vec3(window_half_size)))) { discard; }
    if(window_enabled){
        vec3 d=wp-cut_target;
        float depth=dot(d,cut_axis);
        float front=0.30+0.50*abs(cut_axis.y);
        float reach=mix(0.30,8.0,clamp((depth-front)/8.0,0.0,1.0));
        bool support=(cut_axis.y>=0.0 && wp.y<=cut_target.y-0.65)||(d.y< -0.35 && dot(d.xz,d.xz)<1.0);
        if(cut_mode!=0 && !support && depth>front && depth<=beam_length && length(d-cut_axis*depth)<reach){
            vec3 weights=abs(n);
            vec3 counts=mix(vec3(4.0,2.0,12.0),vec3(9.0,14.0,3.0),step(vec3(0.0),n));
            float density=floor(dot(weights,counts)/max(dot(weights,vec3(1.0)),0.0001)+0.5);
            if(cut_mode==2 || bayer8(mod(floor(FRAGCOORD.xy/3.0),8.0))>=density){discard;}
        }
    } else if(cut_discard(wp,FRAGCOORD.xy,n)){discard;}
    ALPHA=build_opacity;
    ALBEDO=tint.rgb;
    ROUGHNESS=0.85;
    EMISSION=tint.rgb*0.10;
    if(editor_mode){ALBEDO=vec3(0.0); EMISSION=tint.rgb*(0.38+0.62*max(dot(n,normalize(vec3(-0.5,1.0,0.7))),0.0));}
    if(glowing){EMISSION=tint.rgb;}
}
