shader_type spatial;
render_mode cull_disabled;
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment(){
	vec2 p=vec2(abs(UV.x),UV.y);
	vec3 grain=texture(noise_tex,p*.205).rgb;
	vec3 c=texture(aggregate,p*.384+.058*grain.rg).rgb;
	float curb=step(p.x,5.4);
	vec2 s=p*vec2(1.028,.397);
	s.y+=.5*mod(floor(s.x),2.);
	if(curb>.5) s=p*vec2(.86,.94);
	vec2 dist=abs(fract(s)-.5);
	vec2 seam=smoothstep(vec2(.461),vec2(.50),dist);
	float joint=max(seam.x,seam.y);
	float fade=1.-smoothstep(11.,67.,length(VERTEX));
	c*=mix(.72,1.14,grain.b)*mix(.71,1.2,curb);
	ALBEDO=c*(1.-.58*joint*fade);
	SPECULAR=.21;
	ROUGHNESS=.87;
}
