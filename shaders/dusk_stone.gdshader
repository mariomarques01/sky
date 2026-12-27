shader_type spatial;
uniform vec4 tint : source_color = vec4(.46,.36,.56,1.);
uniform float courses = 1.0;
varying vec3 local_p;
varying vec3 local_n;
void vertex(){local_p=VERTEX;local_n=NORMAL;}
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float noise3(vec3 p){
	vec3 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1)),f.x),f.y),f.z);
}
void fragment(){
	float grain=noise3(local_p*2.7)+.4*noise3(local_p*8.);
	vec2 face=abs(local_n.z)>.5?local_p.xy:(abs(local_n.y)>.5?local_p.xz:local_p.zy);
	vec2 brick=face/vec2(.92,.46);
	brick.x+=.5*mod(floor(brick.y),2.);
	vec2 cell=fract(brick);
	float mortar=min(min(cell.x,1.-cell.x)*2.,min(cell.y,1.-cell.y));
	float block=mix(1.,smoothstep(.02,.09,mortar)*.42+.58,courses);
	float shade=mix(1.,.84+.3*hash(vec3(floor(brick),1.)),courses);
	ALBEDO=tint.rgb*(.55+.5*grain)*block*shade;
	ROUGHNESS=.92;
}
