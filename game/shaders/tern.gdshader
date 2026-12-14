shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float flight_time=0.;
varying vec3 coat;
void vertex(){
	float t=flight_time*(.94+.11*INSTANCE_CUSTOM.g)+INSTANCE_CUSTOM.r*17.;
	float span=abs(VERTEX.x);
	float outer=smoothstep(.33,.84,span);
	float flap=smoothstep(.14,.92,sin(t*1.39));
	float phase=t*16.7-1.3*span;
	float angle=.1+flap*(sin(phase)*.48+.17*sin(phase-1.)*outer)+.054*sin(3.25*t);
	VERTEX.y+=span*sin(angle);
	VERTEX.x*=cos(angle);
	VERTEX.z+=flap*.09*outer*cos(phase);
	VERTEX.y-=outer*.073;
	coat=COLOR.rgb;
}
void fragment(){
	vec3 warmth=vec3(1.,.8,.61);
	vec3 sunset=vec3(-.464,.092,-.881);
	vec3 dir=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	float silhouette=clamp(dot(dir,-sunset),0.,1.);
	float light=mix(.45,.049,silhouette*silhouette);
	ALBEDO=coat*warmth*light;
}
