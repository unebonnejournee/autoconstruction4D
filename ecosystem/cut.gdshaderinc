uniform int cut_mode = 0;
uniform vec3 cut_target = vec3(0.0);
uniform vec3 cut_axis = vec3(0.0, 0.0, 1.0);
uniform float cut_radius = 4.0;
float bayer2(vec2 p) { return 2.0*p.x+3.0*p.y-4.0*p.x*p.y; }
float bayer8(vec2 p) { return 16.0*bayer2(mod(p,2.0))+4.0*bayer2(mod(floor(p/2.0),2.0))+bayer2(floor(p/4.0)); }
bool cut_region(vec3 p) {
    vec3 d=p-cut_target;
    float t=dot(d,cut_axis);
    return cut_mode!=0 && t>0.75 && length(d-cut_axis*t)<cut_radius && p.y>cut_target.y-0.8;
}
bool cut_discard(vec3 p, vec2 screen, vec3 n) {
    if (!cut_region(p)) { return false; }
    if (cut_mode==2) { return true; }
    float density=0.046875+0.171875*max(n.y,0.0)+0.09375*max(n.x,0.0);
    return (bayer8(mod(floor(screen/3.0),8.0))+0.5)/64.0>density;
}
