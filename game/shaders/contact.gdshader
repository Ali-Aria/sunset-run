shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 v=abs(UV-.5)*2.;
	ALBEDO=vec3(.006,.009,.012);
	ALPHA=.64*(1.-smoothstep(.48,1.,length(pow(v,vec2(2.5)))));
}
