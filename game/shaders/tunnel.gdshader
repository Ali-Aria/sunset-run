shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap,repeat_enable;
void fragment(){
	vec3 concrete=texture(wall,UV*.31).rgb;
	vec3 stain=texture(noise_tex,UV*vec2(.048,.017)).rgb;
	float x=abs(UV.x-12.35);
	float repeat=cos(UV.y*.69813);
	float band=smoothstep(.028,.035,abs(fract(UV.y*.25+.5)-.5));
	float inset=1.-smoothstep(.006,.012,abs(fract(UV.x*.42+.5)-.5));
	float lit=exp(-abs(x-4.76)*.45);
	vec3 c=concrete*(.33+.66*band)*(.78+.54*stain.r)*(1.-.73*inset);
	ALBEDO=c*.126;
	EMISSION=vec3(1.,.56,.23)*(.20+.8*lit)*c*(.37+.23*repeat);
	ROUGHNESS=.56;
}
