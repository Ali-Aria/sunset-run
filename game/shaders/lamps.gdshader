shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
void fragment(){
	vec4 c=texture(tex,UV);
	if(c.a<.42)discard;
	if(FRONT_FACING){
		ALBEDO=c.rgb*.82;
		EMISSION=c.rgb*.21;
	}else{
		ALBEDO=vec3(.29,.31,.34);
	}
	ROUGHNESS=.43;
	SPECULAR=.35;
}
