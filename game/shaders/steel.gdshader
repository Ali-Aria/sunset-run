shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic,repeat_enable;
void fragment(){
	vec2 uv=UV;
	vec3 dust=texture(noise_tex,vec2(uv.x*.24,uv.y*.053)).rgb;
	vec3 grime=texture(noise_tex,vec2(uv.y*.012,uv.x*.63)).rgb;
	float pit=abs(fract(uv.y*.25)-.5);
	float stripe=smoothstep(.419,.5,pit);
	vec3 c=mix(vec3(.186,.22,.237),vec3(.421,.438,.466),dust.r);
	c*=.73+.42*grime.g;
	c*=.83+sin(uv.x*15.)*.106;
	c*=1.-stripe*.17;
	c*=1.-.25*smoothstep(.64,.92,grime.b);
	ALBEDO=c;
	ROUGHNESS=.41+.14*dust.r;
	METALLIC=.65;
}
