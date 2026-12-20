shader_type spatial;
// North-star arena sand: bone dust lane with chalk markings, colours from
// palette tokens (Sunrise Crimson) passed as uniforms by arena.field().
// Wide Vaadivaasal lane: chalk edges at z = +/-6.2, centre dashes down the
// run, distance lines across, kolam ring at the centre.
uniform vec4 bone : source_color = vec4(0.96, 0.94, 0.88, 1.0);
uniform vec4 warm : source_color = vec4(0.82, 0.41, 0.12, 1.0);
uniform vec4 gold : source_color = vec4(0.83, 0.69, 0.22, 1.0);
uniform vec4 crimson : source_color = vec4(0.55, 0.0, 0.0, 1.0);
varying vec2 p;
float hash(vec2 v){return fract(sin(dot(v,vec2(34.72,81.63)))*4375.54);}
float noise(vec2 v){
 vec2 a=floor(v),b=smoothstep(vec2(0.),vec2(1.),fract(v));
 return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);
}
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 float grit=noise(p*58.);
 float n=noise(p*1.7)*.31+noise(p*6.)*.18+grit*.33+.08;
 vec3 lane=mix(bone.rgb*.88,gold.rgb*.52,n);
 vec3 outer=mix(warm.rgb*.72,gold.rgb*.55,n);
 float in_lane=1.-smoothstep(6.0,6.6,abs(p.y));
 vec3 clay=mix(outer,lane,in_lane);
 float edge=abs(abs(p.y)-6.2);
 float dash=abs(p.y)+step(.55,fract(p.x*.5))*.4;
 float cross=abs(fract(p.x*.25+.5)-.5)*4.;
 float r=length(p-vec2(1.,0.));
 float a=atan(p.y,p.x-1.);
 float kolam=min(abs(r-1.54),abs(r-.89-.46*cos(10.*a)));
 float chalk=min(min(edge,dash),min(cross,kolam));
 float chalk_mask=(.85-.3*grit)*(1.-smoothstep(.02,.06,chalk))*step(-10.,p.x)*step(p.x,13.2);
 ALBEDO=mix(clay,bone.rgb,chalk_mask);
 float gate_glow=(1.-smoothstep(-10.5,-6.5,p.x))*(1.-smoothstep(1.8,3.2,abs(p.y)));
 ALBEDO=mix(ALBEDO,crimson.rgb,gate_glow*.18);
 ROUGHNESS=1.;
}
