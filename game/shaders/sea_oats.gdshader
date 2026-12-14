shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec2 world_offset;
varying vec3 straw;
varying float id;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	vec2 p=root.xz+world_offset;
	float seed=fract(p.x*.1181+p.y*.3215);
	float dist=distance(root,CAMERA_POSITION_WORLD);
	float fade=1.-smoothstep(48.+14.*seed,73.+seed*13.,dist);
	float seasonal=.5+.5*sin(.21*p.x+.142*p.y);
	float gust=sin(.979*TIME+p.y*.64+p.x*.2)+.55*sin(1.83*TIME+p.x*1.4+seed*.3);
	float height=clamp(UV.y,0.,1.);
	VERTEX.y*=fade;
	VERTEX.xz*=fade;
	VERTEX.x+=height*height*fade*(.051*gust+.095);
	vec3 green=vec3(.056,.073,.023);
	vec3 yellow=vec3(.249,.155,.052);
	vec3 blade=mix(green,yellow,.61*seasonal+.26*seed+.13*COLOR.r);
	straw=mix(blade, vec3(.343,.237,.081),COLOR.g*.86)*(.52+.63*COLOR.r);
	straw*=mix(.18,1.21,height);
	NORMAL=normalize(vec3(.53*sin(COLOR.b*TAU),.74,.56*cos(COLOR.b*TAU)));
}
void fragment(){
	ALBEDO=straw;
	BACKLIGHT=straw*1.56;
	EMISSION=straw*.046;
	ROUGHNESS=1.;
}
