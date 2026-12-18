shader_type spatial;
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
 vec2 q=abs(p)+.035*(grit-.5);
 float d=length(max(q-vec2(7.,3.),vec2(0.)))-2.;
 float chalk=min(abs(d),abs(d+.12));
 float a=atan(p.y,p.x);
 float r=length(p);
 chalk=min(chalk,min(abs(r-1.54),abs(r-1.46)));
 chalk=min(chalk,abs(r-.89-.46*cos(10.*a)));
 chalk=min(chalk,abs(r-.89+.46*cos(10.*a)));
 chalk=min(chalk,abs(r-.32));
 vec3 clay=mix(vec3(.51,.29,.14),vec3(.84,.54,.29),n);
 ALBEDO=mix(clay,vec3(.99,.84,.57),(.84-.3*grit)*(1.-smoothstep(.013,.047,chalk)))*mix(1.,.67,smoothstep(-.4,.7,d));
 ROUGHNESS=1.;
}
