shader_type spatial;
render_mode cull_disabled,depth_draw_opaque, diffuse_lambert, specular_disabled;
uniform sampler2D leaves : source_color,filter_linear_mipmap,repeat_disable;
uniform float scale = 1.0;
uniform vec3 tint=vec3(1.);
uniform float flexibility=.022;
uniform float threshold=.34;
uniform float far_limit=1100.;
varying vec3 center;
varying float rnd;
varying float dist;
void vertex(){
	center=MODEL_MATRIX[3].xyz;
	rnd=fract(dot(vec2(.121,.271),center.xz));
	float t=TIME;
	float sway=sin(t*1.52+rnd*6.28)+.37*sin(t*3.1+center.z*.15);
	VERTEX.x+=sway*flexibility*(1.-UV.y)*(1.-UV.y);
	dist=distance(center,CAMERA_POSITION_WORLD);
	float fade=smoothstep(far_limit*.71,far_limit*(.92+.08*rnd),dist);
	VERTEX.y*=1.-fade;
}
void fragment(){
	vec4 tex=texture(leaves,UV);
	float t=threshold*(1.-.41*smoothstep(70.,480.,dist));
	ALPHA=tex.a;
	ALPHA_SCISSOR_THRESHOLD=t;
	vec3 N=normalize(vec3((UV.x-.5)*1.5,.62-UV.y*.62,.67));
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(mat3(MODEL_MATRIX)*N),0.)).xyz);
	vec3 c=tex.rgb*tint*scale*mix(.69,1.23,rnd)*mix(1.1,.38,UV.y*UV.y);
	ALBEDO=c;
	BACKLIGHT=c*1.53;
	EMISSION=c*.087;
	ROUGHNESS=1.;
}
