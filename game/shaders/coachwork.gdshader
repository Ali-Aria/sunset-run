shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, diffuse_burley;

uniform sampler2D surroundings : source_color, filter_linear, repeat_disable;
uniform mat3 world_to_capture;
uniform bool use_capture = true;
uniform vec2 projection_scale = vec2(.384, .64);
uniform vec3 tint = vec3(.207,.011,.005);

void fragment(){
	// The lacquer samples the scenery above the bonnet, with parallax from the wing profile.
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	NORMAL=n;
	float grazing=pow(1.-max(.001,dot(n,VIEW)),3.0);
	vec3 ray=world_to_capture*mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	vec2 st=.5+ray.xy*vec2(1.,-1.)*projection_scale/max(.001,-ray.z);
	float border=max(abs(st.x-.5),abs(st.y-.5));
	float weight=(1.-smoothstep(.392,.492,border))*smoothstep(.04,.24,-ray.z);
	vec3 base=tint*(.82+.18*grazing);
	ALBEDO=base;
	METALLIC=.39;
	ROUGHNESS=.202;
	CLEARCOAT=.81;
	CLEARCOAT_ROUGHNESS=.17;
	if(use_capture){
		vec2 blur=vec2(.00165,.0034);
		vec3 c=texture(surroundings,st).rgb*.5;
		c+=.125*(texture(surroundings,st+blur).rgb+texture(surroundings,st-blur).rgb);
		c+=.125*(texture(surroundings,st+vec2(blur.x,-blur.y)).rgb+texture(surroundings,st+vec2(-blur.x,blur.y)).rgb);
		// The auxiliary viewport has already been tone mapped.
		vec3 restored=c*(.83+.74*c*c);
		RADIANCE=vec4(restored, weight*.86);
		EMISSION=restored*weight*vec3(.088,.057,.049)*(.32+grazing);
	}
}
