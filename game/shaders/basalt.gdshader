shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cliff : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D detail : hint_normal, filter_linear_mipmap,repeat_enable;
uniform sampler2D moor : source_color, filter_linear_mipmap,repeat_enable;
uniform sampler2D meadow : source_color, filter_linear_mipmap,repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap,repeat_enable;
uniform bool island = false;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=VERTEX;
	n=NORMAL;
}
void fragment(){
	vec3 N=normalize(n);
	vec3 bf=pow(abs(N),vec3(4.0));
	bf=bf/max(.001,dot(bf,vec3(1.0)));
	float dist=length(VERTEX);
	float road=abs(UV.x);
	vec3 fields=texture(noise_tex,p.xz*.0014+p.y*.00084).rgb;
	vec3 grain=texture(noise_tex,p.zy*.016+p.x*.0091).rgb;
	vec2 warp=.057*(fields.xy-.5)+.014*(grain.xy-.5);
	vec2 s1=vec2(p.z*.057,-p.y*.072+p.z*.0069)+warp;
	vec2 s2=vec2(p.x*.054,-p.y*.067+p.x*.009)+warp;
	vec3 faceA=texture(cliff,s1).rgb;
	vec3 faceB=texture(cliff,s2).rgb;
	vec3 faceC=texture(rock,p.xz*.091+warp).rgb;
	vec3 surface=bf.x*faceA+bf.z*faceB+bf.y*faceC;
	vec3 ridge=texture(rock,vec2(.54*p.x+.73*p.z,-p.y)*.019+warp*.37).rgb;
	surface=mix(surface,ridge,.25+.43*fields.b);
	surface*=mix(vec3(.38,.45,.53),vec3(.73,.711,.66),fields.g);
	vec3 grass=texture(moor,p.xz*.099+warp*.12).rgb;
	vec3 fern=texture(meadow,p.xz*.032+warp*.35).rgb;
	grass=mix(grass,fern,.4+.22*grain.x);
	float f=UV.y;
	float ochre=smoothstep(7490.,8500.,f)*(1.-smoothstep(9900.,10550.,f));
	grass*=mix(vec3(.64,.74,.61),vec3(1.02,.88,.56),max(ochre,fields.r*.66));
	float cover=smoothstep(.40,.82,N.y+.4*(fields.r-.5)+.24*(grain.r-.5))*smoothstep(3.,14.,p.y);
	if(!island){cover*=smoothstep(5.8,7.3,road);}
	vec3 col=mix(surface,grass,cover);
	col=mix(col,vec3(dot(col,vec3(.24,.60,.16))),.218);
	col*=mix(.54,1.18,smoothstep(.05,.93,fields.b*.57+grain.g*.60));
	col*=mix(.4,1.,smoothstep(.0,3.2,p.y+.52*grain.b));
	if(!island){
		col*=.66+.34*smoothstep(4.87,6.56,road);
	}
	if(!island){
		float ao=clamp(UV2.x,.27,1.);
		AO=ao;
		AO_LIGHT_AFFECT=.67;
		col*=mix(.71,1.07,ao);
		col*=mix(1.,.83,UV2.y*UV2.y);
	}
	vec2 bump=texture(detail,mix(s1,s2,bf.z)*1.45).rg*2.-1.;
	vec3 local=vec3(bump.x,bump.y,bump.x*-.69);
	N=normalize(N+local*(.60-.31*cover)*(1.-smoothstep(115.,520.,dist)));
	NORMAL=normalize((VIEW_MATRIX*vec4(N,0.)).xyz);
	ALBEDO=col;
	ROUGHNESS=.92;
	SPECULAR=.16;
}
