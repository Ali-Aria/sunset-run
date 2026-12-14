shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform vec2 sun_uv = vec2(.28,.33);
uniform float exposure_gate=1.;
uniform float speed=0.;
uniform float turn=0.;
uniform float power=1.;
uniform float dash=1.;
uniform float horizon=.42;
uniform float scope=0.;
uniform float aspect=1.7777778;
uniform float time_s=0.;
uniform float impact=0.;
uniform float hit_side=0.;

float grain(vec2 q){
	return fract(52.982*(fract(dot(q,vec2(.06711056,.00583715))+time_s*7.231)));
}
float oval(vec2 p,float r,float softness){
	float d=length(p*vec2(1.37,.909));
	return 1.-smoothstep(r*(1.-softness),r,d);
}
float visibility(vec2 q) {
	vec3 c=textureLod(frame_tex,clamp(q,vec2(.002),vec2(.998)),0.).rgb;
	return smoothstep(.83,.966,c.r)*smoothstep(.68,.89,c.g)*smoothstep(.295,.818,c.b);
}
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 center=uv-.5;
	float radius=dot(center,center);
	vec2 p=uv+center*(radius*.012-.005)*power;
	vec2 axis=p-sun_uv;
	vec2 arc=axis*vec2(aspect,1.);
	float r=length(arc);
	float shade=1.-smoothstep(.44,.64,abs(sun_uv.x-.5));
	float active=shade*exposure_gate*(.42*visibility(sun_uv)+.145*(
		visibility(sun_uv+vec2(.004,0.))+visibility(sun_uv-vec2(.004,0.))+
		visibility(sun_uv+vec2(0.,.007))+visibility(sun_uv-vec2(0.,.007))));
	float fringe=power*(.00017+radius*.00169);
	vec3 col = texture(frame_tex,p).rgb;
	col.r=texture(frame_tex,p+center*fringe).r;
	col.b=texture(frame_tex,p-center*fringe).b;
	float glass=1.-smoothstep(horizon+.116,horizon+.238,p.y);
	float bonnet=1.-smoothstep(horizon+.073,horizon+.191,p.y);
	if(speed>.28 && p.y<horizon+.18){
		vec2 flow=(p-vec2(.5,horizon))*(.00115+.0074*speed*speed)*radius + vec2(turn*.0021,0.);
		float blur=(smoothstep(.29,.55,radius+.29)*.75+.21)*bonnet*speed;
		vec3 streaks=texture(frame_tex,p+flow).rgb+texture(frame_tex,p+flow*2.).rgb;
		col=mix(col,streaks*.5,blur*.59);
	}
	// Mild print contrast and a cooler toe, leaving skin of the amber highlights intact.
	vec3 printc=col*col*(3.-2.*col);
	float y=dot(col,vec3(.27,.61,.12));
	col=mix(col,printc,power*.19);
	col+=vec3(.003,.013,.023)*power*(1.-y);
	col=mix(vec3(y),col,1.+power*.061);
	vec3 dirt=texture(grime,uv*vec2(1.37,.909)).rgb;
	vec3 warm=vec3(1.,.585,.27);
	vec3 cobalt=vec3(.18,.54,1.);
	vec3 caustic=vec3(0.);
	if(active>.005){
		// A stopped-down cylindrical lens spreads light primarily in the horizontal direction.
		float edge=abs(arc.x);
		float z=abs(arc.y);
		float streak=exp(-edge*2.55)*(exp(-z*680.)*.294+exp(-z*143.)*.05);
		streak+=exp(-edge*1.95)*exp(-abs(arc.y-.005)*1460.)*.056;
		streak+=exp(-edge*4.3)*exp(-z*59.)*.052;
		caustic+=mix(warm,vec3(.31,.60,1.),smoothstep(.035,.37,edge))*streak;
		caustic+=warm*(.185*exp(-r*5.27)+.076*exp(-r*2.1));
		caustic+=vec3(.96,.34,.09)*exp(-r*14.)*.21;
		vec2 flare_axis=(sun_uv-vec2(.5,.48))*vec2(aspect,1.);
		vec2 f=(uv-vec2(.5,.48))*vec2(aspect,1.);
		vec2 g=f+flare_axis*1.59;
		float ring=oval(g,.098,.77)-oval(g,.084,.87);
		caustic+=vec3(.17,.62,.54)*(.26*ring+oval(g,.103,.84)*.021);
		caustic+=vec3(.986,.383,.128)*oval(f+flare_axis*.776,.044,.68)*.097;
		caustic+=vec3(.56,.186,.053)*oval(f+flare_axis*.46,.087,.99)*.15;
		caustic+=cobalt*oval(f+flare_axis*.28,.023,.35)*.069;
		caustic+=vec3(.79,.32,.11)*oval(f-flare_axis*.56,.081,.93)*.123;
		caustic+=vec3(.388,.63,.59)*oval(f+flare_axis*1.32,.008,.59)*.108;
		float grime_light=exp(-3.2*r)*(.158*dirt.r+.071*dirt.b+.052*(dirt.g-.4));
		caustic+=vec3(1.,.83,.57)*grime_light*glass;
		col+=caustic*power*active*(1.-col*.73);
	}
	// Ghost reflection of the instruments in the laminated windscreen, below the sight line.
	vec2 ghost=vec2(.5+(p.x-.5)*.91,1.286-p.y*.98+.088*center.x*center.x);
	float glint=glass*dash*smoothstep(.21,.43,p.y);
	vec3 dash_color=texture(frame_tex,ghost).rgb*.5;
	dash_color+=texture(frame_tex,ghost+vec2(.002,.003)).rgb*.25;
	dash_color+=texture(frame_tex,ghost-vec2(.002,.003)).rgb*.25;
	col+=dash_color*glint*(.044+.034*active)*(1.-col);
	float vignette=mix(1.,.726,smoothstep(.076,.51,radius));
	col*=mix(1.,vignette,power);
	if(impact>.015){
		float jolt=impact*impact;
		vec2 ray=(center-vec2(hit_side*.21,-.04))*.036*jolt;
		vec3 trail=(texture(frame_tex,p+ray).rgb+texture(frame_tex,p+ray*.42).rgb)*.5;
		col=mix(col,trail,.67*impact*smoothstep(.014,.31,radius));
		col*=1.-.56*impact*smoothstep(.055,.41,radius);
		col+=warm*.28*jolt*smoothstep(.12,.49,center.x*hit_side)*(1.-col);
	}
	col+=(grain(FRAGCOORD.xy)-.5)*.0175*power;
	if(abs(uv.y-.5)>.5-scope)col=vec3(.002,.003,.005);
	COLOR=vec4(col,1.);
}
