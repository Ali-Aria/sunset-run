shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D display : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float energy=.76;
uniform bool rear=false;
uniform bool wing=false;
uniform bool passenger=false;
void fragment(){
	vec2 st=UV;
	if(rear){
		st.x=1.-st.x;
		if(wing){
			st.x=st.x*.5+(passenger?.5:0.);
			st.y=(st.y-.5)*.93+.5;
		}else{
			st.y=(st.y-.5)*.66+.49;
		}
	}
	vec3 c=texture(display,st).rgb;
	if(rear){
		c=mix(c*vec3(.69,.82,.89),vec3(.038,.039,.04),.32);
		c*=1.-.42*pow(length(UV-.5)*1.42,3.);
		c+=.005;
	}else{
		c+=vec3(.004,.006,.007)*smoothstep(.75,.15,st.y);
	}
	ALBEDO=c*energy;
}
